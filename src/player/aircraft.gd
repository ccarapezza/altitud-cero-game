class_name Aircraft
extends Node3D
## Avión del jugador. Dos modelos de vuelo (toggle tuning.physical_lift):
##  - FÍSICO (B): actitud directa con el stick + VECTOR VELOCIDAD con inercia.
##    La física (empuje, sustentación, resistencia, gravedad) decide hacia dónde te
##    movés de verdad. El AoA = ángulo entre el morro y la trayectoria → sustentación
##    y PÉRDIDA (stall) reales, con alarma. Gestión de energía: trepar bleed velocidad.
##  - VIEJO ("sobre rieles"): siempre avanza exactamente hacia donde apunta el morro.

@export var tuning: FlightTuning

var orient := Basis()                  ## actitud: col X = adelante, Y = arriba, Z = derecha
var velocity := Vector3.ZERO           ## trayectoria real por el mundo (modelo físico)
var throttle := 0.6                    ## acelerador 0..1 (modelo físico)
var speed := 0.0                       ## magnitud de velocidad (la lee la cámara/HUD)
var aoa := 0.0                         ## ángulo de ataque firmado (rad), plano de cabeceo
var _g_load := 1.0                     ## factor de carga actual (G)
var _veil := 0.0                       ## oscurecimiento por G+ (greyout→blackout) 0..1
var _redout := 0.0                     ## tinte rojo por G negativas 0..1
var _g_stress := 0.0                   ## "reserva" acumulada hacia el G-LOC
var _gloc_time := 0.0                  ## segundos restantes de desmayo (sin control)
var _buffet := 0.0                     ## vibración (sobrevelocidad / pre-pérdida) 0..1
var _bank := 0.0                       ## alabeo suavizado (visual/afterburner)
var _pitch_sm := 0.0                   ## input de cabeceo amortiguado (a baja cota)
var _roll_sm := 0.0                    ## input de alabeo amortiguado (a baja cota)
var fuel := 1.0                        ## combustible 0..1 (pata Fuel del triángulo); 0 = flameout
var emcon := false                     ## EMCON (silencio de emisiones): la firma se va a 0
var hp := 4                            ## salud del avión (combate)
var max_hp := 4                        ## salud máxima (la fija el CombatSystem)
var _hit_flash := 0.0                  ## flash de daño para el HUD (0..0.3)
var _last_sig := -1.0                  ## última firma emitida (para no spamear la señal)
var _model: Node3D
var _engine_mat: StandardMaterial3D
var _alarm: AudioStreamPlayer
var _warning := false


func _ready() -> void:
	if tuning == null:
		tuning = FlightTuning.new()
	speed = tuning.speed_start
	throttle = tuning.throttle_cruise
	fuel = tuning.fuel_start
	velocity = orient.x.normalized() * tuning.speed_start
	position.y = tuning.alt_start
	hp = max_hp
	EventBus.player_hit.connect(_on_player_hit)
	_build_model()
	_build_alarm()


func _process(delta: float) -> void:
	if Input.is_action_just_pressed("toggle_emcon"):
		emcon = not emcon
		EventBus.emcon_toggled.emit(emcon)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if tuning.physical_lift:
		_fly_physical(delta)
	else:
		_fly_railed(delta)
	# Firma de radar: avisar por el bus cuando cambia (para que otros sistemas reaccionen).
	var sig := signature()
	if absf(sig - _last_sig) > 0.02:
		_last_sig = sig
		EventBus.signature_changed.emit(sig)
	_model.transform.basis = orient
	_update_engine()


# ─────────────────────────────────────────────────────────────────────────────
# Modelo FÍSICO (B): vector velocidad + sustentación + pérdida
# ─────────────────────────────────────────────────────────────────────────────
func _fly_physical(delta: float) -> void:
	# Estado del piloto (G → greyout/blackout/G-LOC) usando la carga del frame anterior.
	_update_pilot_g(delta)
	# Autoridad de control: la compresibilidad (sobrevelocidad) endurece los mandos;
	# el G-LOC los anula por completo (el piloto está inconsciente).
	var overspd := overspeed_amount()
	var ctrl := lerpf(1.0, tuning.compress_auth_min, overspd)
	if _gloc_time > 0.0:
		ctrl = 0.0
	# Curva expo: centro blando, extremos sensibles (para el analógico del stick).
	var pitch_in := _expo(-Input.get_axis("pitch_down", "pitch_up"), tuning.pitch_expo) * ctrl
	var roll_in := _expo(-Input.get_axis("roll_left", "roll_right"), tuning.roll_expo) * ctrl

	# PATA AGUA — altura normalizada en la banda baja (0 arriba, 1 al ras). Se reusa más abajo.
	var alt_m := position.y * tuning.meters_per_unit
	var agua_t := clampf((tuning.agua_band_alt - alt_m) / maxf(tuning.agua_band_alt, 0.001), 0.0, 1.0)
	# Mandos a baja cota: poca autoridad + amortiguados → un golpe de stick mueve POCO el avión, para
	# poder sostenerlo a nivel al ras. Arriba (agua_t=0) responden normal/instantáneo.
	if agua_t > 0.0:
		var auth := lerpf(1.0, tuning.agua_ctrl_floor, agua_t)
		pitch_in *= auth
		roll_in *= auth
		var smooth := clampf(lerpf(60.0, tuning.agua_smooth, agua_t) * delta, 0.0, 1.0)  # alto=instantáneo, bajo=amortiguado
		_pitch_sm = lerpf(_pitch_sm, pitch_in, smooth)
		_roll_sm = lerpf(_roll_sm, roll_in, smooth)
		pitch_in = _pitch_sm
		roll_in = _roll_sm
	else:
		_pitch_sm = pitch_in
		_roll_sm = roll_in

	var thr := Input.get_axis("throttle_down", "throttle_up") * ctrl
	throttle = clampf(throttle + thr * tuning.throttle_change * delta, 0.0, 1.0)
	_bank = lerpf(_bank, roll_in, 6.0 * delta)

	# PATA FUEL del triángulo: el combustible se quema (∝ acelerador, ×1.5 al ras). Vacío → flameout.
	var burn := tuning.fuel_burn * (tuning.fuel_idle + (1.0 - tuning.fuel_idle) * throttle)
	burn *= lerpf(1.0, tuning.fuel_low_mult, agua_t)
	fuel = clampf(fuel - burn * delta, 0.0, 1.0)

	# AoA actual (morro vs trayectoria, en el plano de cabeceo) — antes de mover.
	aoa = _compute_aoa()
	var crit := deg_to_rad(tuning.aoa_crit_deg)
	# Limitador de AoA (fly-by-wire suave): cerca del crítico, reduzco la autoridad para
	# subir el AoA → no entrás en pérdida por tirar a fondo (podés igual si insistís a baja vel).
	if tuning.aoa_limit_margin > 0.0:
		var margin := deg_to_rad(tuning.aoa_limit_margin)
		if pitch_in > 0.0 and aoa > crit - margin:
			pitch_in *= clampf((crit - aoa) / margin, 0.05, 1.0)
		elif pitch_in < 0.0 and aoa < -(crit - margin):
			pitch_in *= clampf((crit + aoa) / margin, 0.05, 1.0)
	# En pérdida los controles se ablandan y el morro tiende a caer.
	var stall_t := clampf((absf(aoa) - crit) / deg_to_rad(tuning.stall_break_deg), 0.0, 1.0)
	var pitch_auth := lerpf(1.0, tuning.stall_pitch_auth, stall_t)
	_buffet = maxf(overspd, stall_t * 0.6)

	# Actitud: el jugador apunta el morro (alabeo + cabeceo).
	orient = orient.rotated(orient.x.normalized(), -roll_in * tuning.roll_rate * delta)
	orient = orient.rotated(orient.z.normalized(), pitch_in * tuning.pitch_rate * pitch_auth * delta)
	if stall_t > 0.0:
		var spd2 := velocity.length()
		var nose := orient.x.normalized()
		var low_spd := clampf(1.0 - spd2 / (tuning.speed_start * 0.45), 0.0, 1.0)
		if low_spd > 0.0 and nose.y > 0.25:
			# Ápice de trepada sin energía (whip stall): el morro cae HACIA ADELANTE (a su rumbo
			# horizontal), no da el rulo hacia atrás — que es el camino más corto a caer de trompa.
			var fl := Vector3(nose.x, 0.0, nose.z)
			if fl.length() > 0.01:
				fl = fl.normalized()
				var ax := nose.cross(fl)
				if ax.length() > 0.0001:
					orient = orient.rotated(ax.normalized(), nose.angle_to(fl) * clampf(tuning.stall_drop * (0.5 + low_spd) * delta, 0.0, 1.0)).orthonormalized()
		else:
			# Pérdida normal (con velocidad): el morro cae hacia la trayectoria.
			orient = orient.rotated(orient.z.normalized(), -signf(aoa) * tuning.stall_drop * stall_t * delta)
	if overspd > 0.0:
		# Mach tuck: la compresibilidad hunde el morro, dificultando salir de la picada.
		# Se desvanece si el morro YA apunta muy abajo → no lo voltea a invertido (no pasa la vertical).
		var tuck_gate := clampf(orient.x.y + 0.9, 0.0, 1.0)
		orient = orient.rotated(orient.z.normalized(), -tuning.compress_tuck * overspd * tuck_gate * delta)
	orient = orient.orthonormalized()

	# Fuerzas (masa = 1).
	speed = velocity.length()
	var v_hat := velocity.normalized() if speed > 0.001 else orient.x.normalized()
	var fwd := orient.x.normalized()
	var up := orient.y.normalized()
	var cl := _lift_coef(aoa)

	var lift_dir := up - v_hat * up.dot(v_hat)        # perpendicular a la trayectoria, hacia el "arriba" del ala
	lift_dir = lift_dir.normalized() if lift_dir.length() > 0.001 else Vector3.ZERO
	# Límite estructural de G: la sustentación no puede pasar de max_load · peso.
	var l_cap := tuning.max_load * tuning.gravity
	var l_mag := clampf(tuning.lift_k * cl * speed * speed, -l_cap, l_cap)
	_g_load = l_mag / maxf(tuning.gravity, 0.001)
	var lift := lift_dir * l_mag
	var thrust := fwd * ((throttle if fuel > 0.0 else 0.0) * tuning.thrust_max)  # flameout = sin empuje
	# Resistencia: parásita + inducida + EXTRA por pérdida (ala despegada = mucho drag).
	var drag := -v_hat * ((tuning.drag_k + tuning.induced_k * cl * cl + tuning.stall_drag * stall_t) * speed * speed)
	var grav := Vector3.DOWN * tuning.gravity

	# Mantenedor de trayectoria (trim + altitude/attitude-hold): con el cabeceo en reposo y el
	# avión DERECHO, cancelo la fuerza perpendicular a la trayectoria → mantiene el ángulo que
	# pusiste (nivel, subida o picada), sin subir/bajar ni curvar solo. Se desengancha al tocar
	# cabeceo (vos mandás) o si estás INVERTIDO (ahí cae, no planea al revés).
	var pitch_idle := 1.0 - clampf(absf(pitch_in) * 5.0, 0.0, 1.0)
	var upright := clampf(lift_dir.y * 3.0, 0.0, 1.0)   # 0 si invertido/cuchillo → cae
	# FLAMEOUT: un motor muerto NO sostiene altura. Al vaciarse el tanque se suelta la mantención
	# → la física te lleva a un PLANEO real (picás y sostenés velocidad), en vez de mantener el
	# nivel, desangrar velocidad y caer en pérdida. El planeo emerge del balance sustentación/peso.
	var powered := 1.0 if fuel > 0.0 else 0.0
	# PATA AGUA del triángulo: cerca del mar la mantención de trayectoria se DESVANECE (agua_t calculado
	# arriba) → volar bajo exige pilotear a pulso; la física sola te hunde si te despreocupás.
	var hold_scale := lerpf(1.0, tuning.agua_hold_floor, agua_t) * powered
	var net := lift + thrust + drag + grav
	var net_perp := net - v_hat * net.dot(v_hat)        # parte de la fuerza que CURVA la trayectoria
	var fp_hold := -net_perp * (tuning.bank_comp * hold_scale * pitch_idle * upright)

	velocity += (net + fp_hold) * delta
	if tuning.agua_sink > 0.0:
		velocity.y -= tuning.agua_sink * agua_t * delta   # opcional: el mar "tira" hacia abajo, ∝ cercanía
	# PICADA (dive boost): "peso" extra hacia abajo, activo SÓLO con el morro empinado Y a alta velocidad
	# (rampa de dive_boost_v0 a Vne). Deja que una picada —aún sin motor— cruce Vne (zona Mach). En nivel,
	# trepada o a velocidad de combate = 0 → no altera tope nivelado, punch, G, pérdida ni rasante.
	if tuning.dive_boost > 0.0:
		var vlen := velocity.length()
		if vlen > 0.001:
			var nose_down := maxf(0.0, -velocity.y / vlen)               # 0 nivel/trepada, 1 picada vertical (trayectoria)
			var dive_ramp := smoothstep(tuning.dive_boost_v0, tuning.vne, vlen)
			velocity.y -= tuning.dive_boost * nose_down * dive_ramp * delta
	if velocity.length() > tuning.speed_cap:
		velocity = velocity.normalized() * tuning.speed_cap

	# Viraje coordinado (arcade): roto la velocidad alrededor de la vertical, ∝ al banco.
	# Es una ROTACIÓN (no una fuerza) → vira crujiente sin desangrar velocidad.
	# Gate DURO por el morro: solo cerca de nivel. En picada/trepada se apaga (si no, la
	# rotación vertical induce alabeo/curva en vuelo cabeceado).
	var turn_gate := clampf(1.0 - absf(fwd.y) * 2.5, 0.0, 1.0)  # ~0 más allá de ~24° de cabeceo
	var lh := Vector3(lift_dir.x, 0.0, lift_dir.z)   # apunta al centro del viraje, magnitud ≈ sin(banco)
	var vh := Vector3(velocity.x, 0.0, velocity.z)
	if turn_gate > 0.0 and lh.length() > 0.01 and vh.length() > 0.5:
		var sense := signf(vh.cross(lh).y)
		var turn_ang := sense * tuning.turn_assist * lh.length() * turn_gate * delta
		velocity = velocity.rotated(Vector3.UP, turn_ang)
		orient = orient.rotated(Vector3.UP, turn_ang).orthonormalized()  # morro con la velocidad → sin resbale (sin bleed)

	# Estabilidad aerodinámica (veleta): el morro se alinea con la trayectoria, apuntando
	# a un AoA de equilibrio (como el CG adelante + cola). NO toca el alabeo (podés volar
	# invertido), pero evita que el avión tumbe/quede al revés solo. ∝ velocidad.
	if speed > 1.0:
		var pitch_axis := orient.z.normalized()
		# AoA objetivo = el que da sustentación ≈ peso a la velocidad ACTUAL → vuelo nivelado
		# a cualquier velocidad (acelerar va más rápido, NO trepa; como el trim del elevador).
		# El piloto lo override con el stick; al soltar, vuelve a nivel (veleta débil).
		var target_aoa := tuning.gravity / maxf(tuning.lift_k * tuning.cl_slope * speed * speed, 0.001)
		# En picadas/trepadas muy empinadas el "AoA de nivel" no tiene sentido (la sustentación
		# apuntaría de costado y curvaría la trayectoria). Lo desvanecemos según lo horizontal del vuelo.
		var horiz := maxf(1.0 - v_hat.y * v_hat.y, 0.0)  # cos²(ángulo de trayectoria): cae rápido en picadas empinadas
		target_aoa *= horiz
		target_aoa = clampf(target_aoa, 0.0, deg_to_rad(tuning.aoa_crit_deg - 1.0))
		var target_nose := v_hat.rotated(pitch_axis, target_aoa)
		var nose := orient.x.normalized()
		var axis := nose.cross(target_nose)
		if axis.length() > 0.00001:
			var ang := nose.angle_to(target_nose)
			var spd_f := clampf(speed / tuning.speed_start, 0.0, 1.5)
			var k := clampf(tuning.weathervane * spd_f * delta, 0.0, 1.0)
			orient = orient.rotated(axis.normalized(), ang * k).orthonormalized()

	position += velocity * delta
	speed = velocity.length()
	if position.y <= tuning.crash_y:
		_crash()

	_update_alarm(absf(aoa) > deg_to_rad(tuning.aoa_warn_deg))


## AoA firmado en el plano de cabeceo: + = morro por encima de la trayectoria.
func _compute_aoa() -> float:
	if velocity.length() < 1.0:
		return 0.0
	var fwd := orient.x.normalized()
	var up := orient.y.normalized()
	var vf := velocity.dot(fwd)
	var vu := velocity.dot(up)
	return clampf(atan2(-vu, maxf(vf, 0.001)), -PI * 0.5, PI * 0.5)


## Fisiología de las G: greyout → blackout → G-LOC (positivas), redout (negativas).
func _update_pilot_g(delta: float) -> void:
	var pos_g := maxf(_g_load, 0.0)
	var neg_g := maxf(-_g_load, 0.0)
	# Reserva: las G altas sostenidas acumulan estrés; pasado el límite, G-LOC.
	if pos_g > tuning.g_grey_start:
		_g_stress += (pos_g - tuning.g_grey_start) * delta
	else:
		_g_stress = maxf(_g_stress - delta * 1.5, 0.0)
	if _gloc_time > 0.0:
		_gloc_time -= delta
	elif _g_stress > tuning.gloc_stress_limit:
		_gloc_time = tuning.gloc_recover
		_g_stress = 0.0
	# Velo (greyout/blackout) con lag de aparición y recuperación.
	var tv := clampf((pos_g - tuning.g_grey_start) / maxf(tuning.g_black - tuning.g_grey_start, 0.1), 0.0, 1.0)
	if _gloc_time > 0.0:
		tv = 1.0
	_veil = move_toward(_veil, tv, delta * (0.9 if tv > _veil else 0.7))
	# Redout por G negativas.
	var tr := clampf((neg_g - tuning.g_neg_redout) / 1.5, 0.0, 1.0)
	_redout = move_toward(_redout, tr, delta * 1.0)


## Curva expo del stick: e=0 lineal, e=1 cúbica pura (centro blando, extremos sensibles). Conserva el signo.
func _expo(x: float, e: float) -> float:
	return e * x * x * x + (1.0 - e) * x


## Curva CL(AoA): lineal hasta el crítico; pasado el crítico la sustentación se desploma.
func _lift_coef(a: float) -> float:
	var crit := deg_to_rad(tuning.aoa_crit_deg)
	if absf(a) <= crit:
		return tuning.cl_slope * a
	var cl_max := tuning.cl_slope * crit
	# Caída abrupta apenas pasado el crítico (cliff de pérdida), no una rampa larga.
	var stall_end := crit + deg_to_rad(8.0)
	var t := clampf((absf(a) - crit) / (stall_end - crit), 0.0, 1.0)
	return signf(a) * lerpf(cl_max, cl_max * tuning.stall_cl_frac, t)


# ─────────────────────────────────────────────────────────────────────────────
# Modelo VIEJO "sobre rieles" (toggle OFF)
# ─────────────────────────────────────────────────────────────────────────────
func _fly_railed(delta: float) -> void:
	var pitch_in := -Input.get_axis("pitch_down", "pitch_up")
	var roll_in := -Input.get_axis("roll_left", "roll_right")
	var thr := Input.get_axis("throttle_down", "throttle_up")
	speed = clampf(speed + thr * tuning.throttle_rate * delta, tuning.speed_min, tuning.speed_max)
	_bank = lerpf(_bank, roll_in, 6.0 * delta)

	orient = orient.rotated(orient.x.normalized(), -roll_in * tuning.roll_rate * delta)
	orient = orient.rotated(orient.z.normalized(), pitch_in * tuning.pitch_rate * delta)
	var fwd := orient.x.normalized()
	var ref_up := Vector3.UP - fwd * Vector3.UP.dot(fwd)
	if ref_up.length() > 0.001:
		var bank_sin := ref_up.normalized().cross(orient.y.normalized()).dot(fwd)
		orient = orient.rotated(Vector3.UP, -bank_sin * tuning.turn_from_bank * delta)
	orient = orient.orthonormalized()
	fwd = orient.x.normalized()
	velocity = fwd * speed
	position += fwd * speed * delta
	aoa = 0.0
	if position.y <= tuning.crash_y:
		_crash()
	_update_alarm(false)


# ─────────────────────────────────────────────────────────────────────────────
# API que leen cámara / HUD
# ─────────────────────────────────────────────────────────────────────────────
func forward() -> Vector3:
	return orient.x.normalized()


func altitude_m() -> float:
	return maxf(0.0, position.y) * tuning.meters_per_unit


## Firma de radar 0..1: EMCON la lleva a 0; si no, sube con la ALTURA (alto = visible).
## Es la INVERSA de la banda Agua (que crece al ras). Pata Radar del triángulo.
func signature() -> float:
	if emcon:
		return 0.0
	return clampf(altitude_m() / maxf(tuning.radar_full_alt, 1.0), 0.0, 1.0)


func is_emcon() -> bool:
	return emcon


func hit_flash() -> float:
	return _hit_flash


## Daño recibido (llega por EventBus.player_hit desde los proyectiles enemigos).
func _on_player_hit(amount: float) -> void:
	hp = maxi(0, hp - int(ceilf(amount)))
	_hit_flash = 0.3
	if hp <= 0:
		_crash()   # derribado → respawn (reposiciona, refuela y restaura HP)


func pitch_deg() -> float:
	return rad_to_deg(asin(clampf(orient.x.y, -1.0, 1.0)))


func bank_amount() -> float:
	return _bank


## Ángulo de banco real (grados), independiente del cabeceo. + = bancado a la derecha.
func bank_deg() -> float:
	var f := orient.x.normalized()
	var lr := Vector3.UP.cross(f)         # "derecha" horizontal (si el avión estuviera nivelado)
	if lr.length() < 0.001:
		return 0.0
	lr = lr.normalized()
	var lu := f.cross(lr).normalized()    # "arriba" con las alas niveladas
	return rad_to_deg(atan2(orient.y.dot(lr), orient.y.dot(lu)))


func aoa_deg() -> float:
	return rad_to_deg(aoa)


func speed_kmh() -> float:
	return speed * tuning.meters_per_unit * 3.6


func speed_kn() -> float:
	return speed * tuning.meters_per_unit * 1.94384


func g_load() -> float:
	return _g_load


func at_g_limit() -> bool:
	return absf(_g_load) >= tuning.max_load - 0.3


func blackout_amount() -> float:
	return _veil


func redout_amount() -> float:
	return _redout


func is_gloc() -> bool:
	return _gloc_time > 0.0


func overspeed_amount() -> float:
	return clampf((speed - tuning.vne) / (tuning.vne * 0.25), 0.0, 1.0)


func is_overspeed() -> bool:
	return speed > tuning.vne


func buffet_amount() -> float:
	return _buffet


func throttle_pct() -> float:
	return throttle * 100.0


func fuel_pct() -> float:
	return fuel * 100.0


func is_fuel_low() -> bool:
	return fuel <= tuning.fuel_warn and fuel > 0.0


func is_flameout() -> bool:
	return fuel <= 0.0


func stall_warning() -> bool:
	return _warning


func is_stalled() -> bool:
	return absf(aoa) > deg_to_rad(tuning.aoa_crit_deg)


# ─────────────────────────────────────────────────────────────────────────────
func _crash() -> void:
	position.y = 14.0
	var f := Vector3(orient.x.x, 0.0, orient.x.z).normalized()
	if f.length() < 0.1:
		f = Vector3.RIGHT
	orient = Basis(f, Vector3.UP, f.cross(Vector3.UP)).orthonormalized()
	velocity = f * tuning.speed_start
	speed = tuning.speed_start
	fuel = tuning.fuel_start   # respawn
	hp = max_hp                # respawn con HP completo


func _update_engine() -> void:
	var sf := clampf(throttle, 0.0, 1.0) if tuning.physical_lift else \
		clampf((speed - tuning.speed_min) / (tuning.speed_max - tuning.speed_min), 0.0, 1.0)
	if fuel <= 0.0:
		sf = 0.0   # flameout: motor apagado
	if emcon:
		sf = minf(sf, 0.1)   # EMCON: motor atenuado (sigilo)
	_engine_mat.emission_energy_multiplier = 1.4 + sf * 2.8


# ─────────────────────────────────────────────────────────────────────────────
# Alarma de pérdida (bocina procedural)
# ─────────────────────────────────────────────────────────────────────────────
func _update_alarm(on: bool) -> void:
	if on == _warning:
		return
	_warning = on
	if on:
		_alarm.play()
	else:
		_alarm.stop()


func _build_alarm() -> void:
	_alarm = AudioStreamPlayer.new()
	_alarm.stream = _make_beep()
	_alarm.volume_db = -6.0
	add_child(_alarm)


## Genera un "beep-beep" (tono + silencio) que se reproduce en loop mientras hay alarma.
func _make_beep() -> AudioStreamWAV:
	var sr := 22050
	var freq := 760.0
	var tone := int(sr * 0.10)      # 100 ms de tono
	var gap := int(sr * 0.10)       # 100 ms de silencio
	var total := tone + gap
	var data := PackedByteArray()
	data.resize(total * 2)
	for i in total:
		var val := 0
		if i < tone:
			var env := minf(1.0, minf(float(i), float(tone - i)) / 200.0)  # fade in/out anti-click
			val = int(sin(TAU * freq * float(i) / float(sr)) * 0.7 * env * 32767.0)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = sr
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	wav.data = data
	return wav


func _build_model() -> void:
	_model = Node3D.new()
	add_child(_model)
	var body := Color(0.80, 0.86, 0.80)
	var wing := Color(0.6, 0.68, 0.63)
	_box(Vector3(3.6, 0.5, 0.64), Vector3(0, 0, 0), body)             # fuselaje
	_box(Vector3(1.0, 0.36, 0.4), Vector3(2.0, 0, 0), body)           # morro
	_box(Vector3(0.8, 0.32, 0.4), Vector3(0.5, 0.34, 0), Color(0.18, 0.28, 0.34))  # cabina
	_box(Vector3(1.2, 0.12, 4.2), Vector3(-0.1, -0.06, 0), wing)      # alas
	_box(Vector3(0.7, 0.1, 1.9), Vector3(-1.65, 0.06, 0), wing)       # estabilizador
	_box(Vector3(0.7, 0.9, 0.12), Vector3(-1.6, 0.48, 0), Color(0.55, 0.63, 0.58))  # deriva
	_engine_mat = StandardMaterial3D.new()
	_engine_mat.albedo_color = Color(0.05, 0.05, 0.05)
	_engine_mat.emission_enabled = true
	_engine_mat.emission = Color(1.0, 0.6, 0.25)
	_engine_mat.emission_energy_multiplier = 1.4
	_box(Vector3(0.4, 0.44, 0.5), Vector3(-1.9, 0, 0), Color.WHITE, _engine_mat)


func _box(size: Vector3, pos: Vector3, color: Color, mat: StandardMaterial3D = null) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_color = color
		mat.roughness = 0.85
	mi.material_override = mat
	_model.add_child(mi)
