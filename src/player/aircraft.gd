class_name Aircraft
extends Node3D
## Un avión. NO sabe quién lo maneja: cada tick le pide la intención a su `controller` (jugador, IA, guion)
## y la ejecuta. JetTuning usa JetDynamics. El laboratorio conserva dos modelos:
##  - FÍSICO (B): actitud directa con el stick + VECTOR VELOCIDAD con inercia.
##    La física (empuje, sustentación, resistencia, gravedad) decide hacia dónde te
##    movés de verdad. El AoA = ángulo entre el morro y la trayectoria → sustentación
##    y PÉRDIDA (stall) reales, con alarma. Gestión de energía: trepar bleed velocidad.
##  - VIEJO ("sobre rieles"): siempre avanza exactamente hacia donde apunta el morro.

@export var tuning: FlightTuning
@export var exterior: PackedScene  ## Opcional, en metros y con el morro hacia +X.
@export var store_visual: PackedScene  ## Opcional, carga de práctica en metros.

var jet: JetDynamics
## Integrador opcional de vuelo en formación cerrada. Conserva mandos, motor y consumo.
var precision_step: Callable
var controller: Controller             ## quién maneja: jugador, IA o guion. null = manos libres
var intent := PilotIntent.new()        ## lo que el piloto quiere en este tick (lo escribe el controller)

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
var _spin := 0.0                       ## autorrotación de tirabuzón (rad/s, con signo)
var _skim := 0.0                       ## carga del Wave Skimmer Overdrive 0..1 (sube al ras)
var _overdrive := false                ## overdrive enganchado (+empuje, +daño)
var _glide_aoa := 0.18                 ## AoA de trim en planeo (rad), derivado de glide_speed_kn
var _glide_drag_mult := 0.25           ## factor de drag en planeo, derivado de glide_ratio
var _bomb_mounts: Array[Node3D] = []   ## bombas visibles colgadas bajo el ala (pilones)
var _bombs := 0                        ## bombas restantes
var _bomb_load := 0                    ## carga completa (para reponer al respawnear)
var _model: Node3D
var jet_exterior: JetExterior
var water: OceanSurface
var water_impact := false
var contact_m := Vector3.ZERO
var _teleported := false               ## hubo un salto de posición en este tick → no interpolar a través de él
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
	if tuning is JetTuning:
		jet = JetDynamics.new(tuning)
		jet.reset(self)
	else:
		_compute_glide_params()
		tuning.changed.connect(_compute_glide_params)
	EventBus.player_hit.connect(_on_player_hit)
	_build_model()
	_build_alarm()
	process_physics_priority = -100   # el avión hace su tick ANTES que quien lo lee (combate, misión)
	_sync_node()


## Deriva el AoA de trim y el factor de drag del planeo dead-stick a partir de los STATS del avión
## (glide_speed_kn = velocidad de mejor planeo; glide_ratio = relación de planeo L/D). En _ready y cada vez
## que cambia el tuning.
func _compute_glide_params() -> void:
	var vg: float = tuning.glide_speed_kn / maxf(tuning.meters_per_unit * 1.94384, 0.001)  # kn → unidades/s
	var cl: float = tuning.gravity / maxf(tuning.lift_k * vg * vg, 0.001)                   # cl para lift=peso a esa velocidad
	_glide_aoa = clampf(cl / tuning.cl_slope, deg_to_rad(2.0), deg_to_rad(tuning.aoa_crit_deg - 2.0))
	var d_full: float = (tuning.drag_k + tuning.induced_k * cl * cl) * vg * vg              # drag "ladrillo" a esa velocidad
	var d_target: float = tuning.gravity / maxf(tuning.glide_ratio, 0.1)                    # drag para el L/D pedido
	_glide_drag_mult = clampf(d_target / maxf(d_full, 0.001), 0.05, 1.0)


## La simulación corre a TICK FIJO (project.godot → physics_ticks_per_second), no por frame: el vuelo da lo
## mismo a 60, 144 o 165 fps. Lo que se dibuja entre ticks lo interpola el motor (ver `view_transform`).
func _physics_process(delta: float) -> void:
	step(delta)


## UN TICK de simulación. Lo llama el motor; las trazas doradas (`tests/flight/`) lo llaman a mano.
func step(delta: float) -> void:
	if water_impact:
		return
	if controller != null:
		controller.write_intent(intent, delta)
	if intent.emcon != emcon:
		emcon = intent.emcon
		EventBus.emcon_toggled.emit(emcon)
	if _hit_flash > 0.0:
		_hit_flash = maxf(0.0, _hit_flash - delta)
	if jet:
		_update_pilot_g(delta)
		var low := clampf(1.0 - altitude_m() / maxf(.01, tuning.agua_band_alt), 0.0, 1.0)
		_update_power(delta, 0.0 if is_gloc() else 1.0, low)
		if precision_step.is_valid():
			precision_step.call(self, delta)
		else:
			jet.step(self, delta)
		if water and _touches_water():
			# Conservar actitud, posición y velocidad hasta cerrar el plano de impacto.
			water_impact = true
			_sync_node()
			_update_alarm(false)
			EventBus.player_down.emit(&"estrellado")
			return
		if not water and position.y <= tuning.crash_y:
			_crash(&"estrellado")
		_update_alarm(absf(aoa) > deg_to_rad(tuning.aoa_warn_deg))
	elif tuning.physical_lift:
		_fly_physical(delta)
	else:
		_fly_railed(delta)
	# Firma de radar: avisar por el bus cuando cambia (para que otros sistemas reaccionen).
	var sig := signature()
	if absf(sig - _last_sig) > 0.02:
		_last_sig = sig
		EventBus.signature_changed.emit(sig)
	_sync_node()
	_update_engine()


func _touches_water() -> bool:
	var center := position * tuning.meters_per_unit
	if center.y > 14.:
		return false
	var min_gap := INF
	for offset: Vector3 in JetExterior.CONTACTS_M:
		var point := center + orient * offset
		var surface := water.height_m(Vector2(point.x,point.z))
		if point.y - surface < min_gap:
			min_gap = point.y - surface
			contact_m = Vector3(point.x,surface,point.z)
	return min_gap <= 0.


## Vuelca la actitud al nodo. El nodo lleva posición + actitud para que el motor interpole las dos.
func _sync_node() -> void:
	transform.basis = orient
	if _teleported:
		_teleported = false
		if is_inside_tree():
			reset_physics_interpolation()


## Pose para PRESENTACIÓN (cámara, proyecciones del HUD): interpolada entre ticks → suave a cualquier refresco.
## La simulación usa `position` / `orient` (estado del último tick); lo que se dibuja usa esto.
func view_transform() -> Transform3D:
	return get_global_transform_interpolated()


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
	# La intención ya viene con la curva expo aplicada si la escribió un humano (PlayerController).
	# Signos internos del modelo: pitch_in + = morro arriba · roll_in + = alabeo a la IZQUIERDA.
	var pitch_in := intent.pitch * ctrl
	var roll_in := -intent.roll * ctrl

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

	_update_power(delta, ctrl, agua_t)
	_bank = lerpf(_bank, roll_in, 6.0 * delta)

	var pitch_cmd := pitch_in   # INTENCIÓN del piloto (antes de límites/topes) — la usa el tirabuzón
	# AoA actual (morro vs trayectoria, en el plano de cabeceo) — antes de mover.
	aoa = _compute_aoa()
	var crit := deg_to_rad(tuning.aoa_crit_deg)
	# Limitador de AoA (fly-by-wire suave): cerca del crítico reduzco la autoridad para subir el AoA.
	# GATEADO POR VELOCIDAD: a velocidad de combate protege del stall acelerado; a baja velocidad se
	# DESVANECE → podés entrar en pérdida (y de ahí, tirabuzón). Sin esto la pérdida es inalcanzable.
	if tuning.aoa_limit_margin > 0.0:
		var margin := deg_to_rad(tuning.aoa_limit_margin)
		var limit_gate := smoothstep(tuning.aoa_limit_v_lo, tuning.aoa_limit_v_hi, velocity.length())
		if pitch_in > 0.0 and aoa > crit - margin:
			pitch_in *= lerpf(1.0, clampf((crit - aoa) / margin, 0.05, 1.0), limit_gate)
		elif pitch_in < 0.0 and aoa < -(crit - margin):
			pitch_in *= lerpf(1.0, clampf((crit + aoa) / margin, 0.05, 1.0), limit_gate)
	# Tope de PÉRDIDA PROFUNDA: pasado crítico+stall_aoa_max, el ala está totalmente despegada y el
	# elevador ya no aumenta el AoA (evita que el avión "tumbe" a 90°). Vale siempre (no gateado).
	var deep_aoa := crit + deg_to_rad(tuning.stall_aoa_max_deg)
	if pitch_in > 0.0 and aoa >= deep_aoa:
		pitch_in = 0.0
	elif pitch_in < 0.0 and aoa <= -deep_aoa:
		pitch_in = 0.0
	# En pérdida los controles se ablandan y el morro tiende a caer.
	var stall_t := clampf((absf(aoa) - crit) / deg_to_rad(tuning.stall_break_deg), 0.0, 1.0)
	var pitch_auth := lerpf(1.0, tuning.stall_pitch_auth, stall_t)
	_buffet = maxf(overspd, stall_t * 0.6)

	# Actitud: el jugador apunta el morro (alabeo + cabeceo).
	orient = orient.rotated(orient.x.normalized(), -roll_in * tuning.roll_rate * delta)
	orient = orient.rotated(orient.z.normalized(), pitch_in * tuning.pitch_rate * pitch_auth * delta)

	# AUTO-NIVELADO (assist): al SOLTAR el stick, las alas vuelven a nivel y el morro al horizonte.
	# Gateado para NO pelear el juego: sólo actúa con el stick en reposo, dentro de `level_bank_limit`
	# (más allá te deja hacer toneles / volar invertido) y `level_pitch_limit` (fuera te deja trepar o
	# picar tranquilo). Se apaga en pérdida y en tirabuzón (ahí manda la física, no el assist).
	if tuning.auto_level and stall_t <= 0.0 and absf(_spin) < 0.05:
		var fwd_al := orient.x.normalized()
		# Alas a nivel: roto alrededor del eje de vuelo hasta que el "arriba" del avión mire al cielo.
		var roll_idle := 1.0 - clampf(absf(roll_in) * 5.0, 0.0, 1.0)
		if roll_idle > 0.0 and tuning.roll_center_rate > 0.0 and absf(bank_deg()) < tuning.level_bank_limit:
			var lvl_up := Vector3.UP - fwd_al * Vector3.UP.dot(fwd_al)   # "arriba" con las alas niveladas
			if lvl_up.length() > 0.01:
				var ang := orient.y.normalized().signed_angle_to(lvl_up.normalized(), fwd_al)
				var kr := clampf(tuning.roll_center_rate * roll_idle * delta, 0.0, 1.0)
				orient = orient.rotated(fwd_al, ang * kr).orthonormalized()
		# Morro al horizonte, sólo si ya está cerca (no te arruina una trepada o una picada).
		var pitch_idle_al := 1.0 - clampf(absf(pitch_in) * 5.0, 0.0, 1.0)
		var nose_deg := rad_to_deg(asin(clampf(orient.x.normalized().y, -1.0, 1.0)))
		if pitch_idle_al > 0.0 and tuning.pitch_center_rate > 0.0 and absf(nose_deg) < tuning.level_pitch_limit:
			var kp := clampf(tuning.pitch_center_rate * pitch_idle_al * delta, 0.0, 1.0)
			orient = orient.rotated(orient.z.normalized(), -deg_to_rad(nose_deg) * kp).orthonormalized()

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
	# TIRABUZÓN (spin): en pérdida con asimetría de alabeo, un ala se pierde más que la otra → AUTORROTA.
	# Se sostiene MIENTRAS mantengas la palanca ATRÁS en pérdida (pro-spin, el instinto): eso re-carga la
	# nariz (sube el AoA) y no salís. Apenas SOLTÁS o EMPUJÁS adelante → decae y el morro NO sube solo.
	# Recuperación contraintuitiva y difícil: soltar/empujar, no tirar (como en la realidad).
	var pulling := pitch_cmd > 0.1     # intención del piloto (no el pitch_in ya capado por el tope de stall)
	var pushing := pitch_cmd < -0.15
	if stall_t > tuning.spin_stall_min and pulling and speed > 1.0:
		var asym: float = _bank if absf(_bank) > 0.03 else roll_in * 0.5   # qué ala está más cargada
		if absf(asym) > 0.02:
			_spin = move_toward(_spin, signf(asym) * tuning.spin_rate_max, tuning.spin_build * delta)
	# Sostén: mientras mantenés atrás y (en pérdida o ya girando). Al soltar/empujar → decae (sin nariz-arriba).
	var holding := pulling and (stall_t > tuning.spin_stall_min or absf(_spin) > 0.05)
	if not holding:
		_spin = move_toward(_spin, 0.0, tuning.spin_recover * (2.0 if pushing else 1.0) * delta)
	if absf(_spin) > 0.05:
		# Autorrotación ALREDEDOR DE LA TRAYECTORIA (eje de velocidad): la nariz gira en helicoidal
		# manteniendo el AoA ~constante → tirabuzón estable (no se va a 90° ni invierte).
		var vdir := velocity.normalized() if velocity.length() > 0.001 else orient.x.normalized()
		orient = orient.rotated(vdir, _spin * delta).orthonormalized()
		if holding and aoa < crit + deg_to_rad(tuning.stall_aoa_max_deg):
			# Sostén: mantiene el AoA en el stall profundo (contra la veleta) mientras mantenés atrás.
			var sp := clampf(absf(_spin) / maxf(tuning.spin_rate_max, 0.01), 0.0, 1.0)
			orient = orient.rotated(orient.z.normalized(), tuning.spin_hold * sp * delta)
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
	var t_max := tuning.thrust_max * (tuning.skim_thrust_mult if _overdrive else 1.0)   # overdrive = +empuje
	var thrust := fwd * ((throttle if fuel > 0.0 else 0.0) * t_max)  # flameout = sin empuje
	# Resistencia: parásita + inducida + EXTRA por pérdida (ala despegada = mucho drag).
	var drag := -v_hat * ((tuning.drag_k + tuning.induced_k * cl * cl + tuning.stall_drag * stall_t) * speed * speed)
	# DEAD-STICK: bajá el drag al L/D del avión (glide_ratio). El modelo base es "ladrillo" (L/D~1.9); sin
	# motor eso frena de golpe y planea empinado. Con el drag reducido glidea plano y RETIENE velocidad
	# (perdés altura, no velocidad). Se desvanece a alta velocidad → la picada muerta conserva su terminal.
	if fuel <= 0.0:
		var glide_f := 1.0 - smoothstep(tuning.glide_drag_v0, tuning.glide_drag_v0 + 15.0, speed)
		drag *= lerpf(1.0, _glide_drag_mult, glide_f)
	var grav := Vector3.DOWN * tuning.gravity

	# Mantenedor de trayectoria (trim + altitude/attitude-hold): con el cabeceo en reposo y el
	# avión DERECHO, cancelo la fuerza perpendicular a la trayectoria → mantiene el ángulo que
	# pusiste (nivel, subida o picada), sin subir/bajar ni curvar solo. Se desengancha al tocar
	# cabeceo (vos mandás) o si estás INVERTIDO (ahí cae, no planea al revés).
	var pitch_idle := 1.0 - clampf(absf(pitch_in) * 5.0, 0.0, 1.0)
	var upright := clampf(lift_dir.y * 3.0, 0.0, 1.0)   # 0 si invertido/cuchillo → cae
	# FLAMEOUT: un motor muerto NO sostiene altura → se suelta la mantención de trayectoria y el avión
	# pasa a PLANEAR (pica y sostiene velocidad) en vez de mantener nivel y desangrarse en pérdida.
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
		var target_aoa: float
		if fuel <= 0.0:
			# DEAD-STICK: trim al AoA FIJO de MEJOR PLANEO (derivado de glide_speed_kn). Sin motor, apuntar
			# a "lift=peso" sube la nariz al frenar → mushing → pérdida. El best-glide está a un AoA fijo
			# (L/D máx): sosteniéndolo, converge (rápido→sube y frena, lento→pica y acelera; planeador trimado).
			target_aoa = _glide_aoa
		else:
			# CON MOTOR: AoA para lift=peso → vuelo nivelado a cualquier velocidad (acelerar no trepa).
			target_aoa = tuning.gravity / maxf(tuning.lift_k * tuning.cl_slope * speed * speed, 0.001)
			target_aoa *= maxf(1.0 - v_hat.y * v_hat.y, 0.0)  # se desvanece en picadas/trepadas empinadas
		target_aoa = clampf(target_aoa, 0.0, deg_to_rad(tuning.aoa_crit_deg - 1.0))
		var target_nose := v_hat.rotated(pitch_axis, target_aoa)
		var nose := orient.x.normalized()
		var axis := nose.cross(target_nose)
		if axis.length() > 0.00001:
			var ang := nose.angle_to(target_nose)
			var spd_f := clampf(speed / tuning.speed_start, 0.0, 1.5)
			var wv := tuning.weathervane * (tuning.glide_wv_boost if fuel <= 0.0 else 1.0)  # dead-stick: veleta firme para seguir la senda
			var k := clampf(wv * spd_f * delta, 0.0, 1.0)
			orient = orient.rotated(axis.normalized(), ang * k).orthonormalized()

	position += velocity * delta
	speed = velocity.length()
	if position.y <= tuning.crash_y:
		_crash(&"estrellado")

	_update_alarm(absf(aoa) > deg_to_rad(tuning.aoa_warn_deg))


func _update_power(delta: float, ctrl: float, agua_t: float) -> void:
	var thr := intent.throttle * ctrl
	throttle = clampf(throttle + thr * tuning.throttle_change * delta, 0.0, 1.0)

	# PATA FUEL del triángulo: el combustible se quema (∝ acelerador, ×1.5 al ras). Vacío → flameout.
	var burn := tuning.fuel_burn * (tuning.fuel_idle + (1.0 - tuning.fuel_idle) * throttle)
	burn *= lerpf(1.0, tuning.fuel_low_mult, agua_t)
	fuel = clampf(fuel - burn * delta, 0.0, 1.0)

	# WAVE SKIMMER OVERDRIVE — la RECOMPENSA del riesgo (cierra el triángulo).
	# Dentro de la banda Agua (rasante) la carga SUBE; afuera BAJA, pero despacio → al asomarte para
	# atacar te queda una ventana con el bonus activo. Engancha al llenarse y suelta al vaciarse.
	var in_band := agua_t > 0.0
	if in_band:
		_skim = clampf(_skim + delta / maxf(tuning.skim_arm_time, 0.01), 0.0, 1.0)
	else:
		_skim = clampf(_skim - delta / maxf(tuning.skim_hold_time, 0.01), 0.0, 1.0)
	var od := _overdrive
	if _skim >= 1.0:
		od = true          # cargado → engancha
	elif _skim <= 0.0:
		od = false         # se agotó la ventana → suelta
	if od != _overdrive:
		_overdrive = od
		EventBus.overdrive_changed.emit(_overdrive)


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


## Curva CL(AoA): lineal hasta el crítico; pasado el crítico la sustentación se desploma.
func _lift_coef(a: float, zero := 0.0) -> float:
	var crit := deg_to_rad(tuning.aoa_crit_deg)
	if absf(a) <= crit:
		return tuning.cl_slope * (a - zero)
	var cl_max := tuning.cl_slope * (crit - signf(a) * zero)
	# Caída abrupta apenas pasado el crítico (cliff de pérdida), no una rampa larga.
	var stall_end := crit + deg_to_rad(8.0)
	var t := clampf((absf(a) - crit) / (stall_end - crit), 0.0, 1.0)
	return signf(a) * lerpf(cl_max, cl_max * tuning.stall_cl_frac, t)


# ─────────────────────────────────────────────────────────────────────────────
# Modelo VIEJO "sobre rieles" (toggle OFF)
# ─────────────────────────────────────────────────────────────────────────────
func _fly_railed(delta: float) -> void:
	var pitch_in := intent.pitch
	var roll_in := -intent.roll
	var thr := intent.throttle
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
		_crash(&"estrellado")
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
	if water_impact:
		return
	hp = maxi(0, hp - int(ceilf(amount)))
	_hit_flash = 0.3
	if hp <= 0:
		_crash(&"derribado")   # derribado → respawn (reposiciona, refuela y restaura HP)


func pitch_deg() -> float:
	return rad_to_deg(asin(clampf(orient.x.y, -1.0, 1.0)))


func bank_amount() -> float:
	return _bank


## Ángulo del horizonte en cabina (grados), negativo al inclinar a la derecha.
func bank_deg() -> float:
	var f := orient.x.normalized()
	var lr := Vector3.UP.cross(f)         # izquierda horizontal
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


## Sobrevelocidad 0..1. En OVERDRIVE el Vne efectivo SUBE (`skim_vne_mult`): por ese rato el avión
## aguanta más, así el +empuje del premio no te mete en buffet / mandos duros / Mach tuck.
func overspeed_amount() -> float:
	var vne_eff := tuning.vne * (tuning.skim_vne_mult if _overdrive else 1.0)
	return clampf((speed - vne_eff) / (vne_eff * 0.25), 0.0, 1.0)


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


func is_spinning() -> bool:
	return absf(_spin) > 0.4    # tirabuzón desarrollado (autorrotación)


func spin_rate() -> float:
	return _spin                # rad/s con signo (telemetría / trazas)


## Muestra/oculta el modelo exterior. En vista de CABINA se oculta (desde adentro no sirve: verías
## el interior de las cajas). La cabina dibuja su propio marco + panel.
func set_model_visible(v: bool) -> void:
	if _model != null:
		_model.visible = v


# --- Wave Skimmer Overdrive (la recompensa de la pata Agua) ---
func skim_charge() -> float:
	return _skim                # 0..1 (para la barra del HUD)


func is_overdrive() -> bool:
	return _overdrive


## Multiplicador de daño de TUS armas. Lo lee el CombatSystem al spawnear proyectiles.
func damage_mult() -> float:
	return tuning.skim_damage_mult if _overdrive else 1.0


# ─────────────────────────────────────────────────────────────────────────────
## Lleva el avión a un estado conocido y limpia todos los acumuladores (escenarios de prueba, trazas doradas).
## `attitude`: X adelante · Y arriba · Z derecha, ortonormal. El vector velocidad arranca alineado al morro.
func reset_state(pos: Vector3, attitude: Basis, p_speed: float, p_throttle: float, p_fuel: float) -> void:
	water_impact = false
	contact_m = Vector3.ZERO
	position = pos
	orient = attitude
	velocity = orient.x.normalized() * p_speed
	speed = p_speed
	throttle = p_throttle
	fuel = p_fuel
	aoa = 0.0
	hp = max_hp
	_g_load = 1.0
	_veil = 0.0
	_redout = 0.0
	_g_stress = 0.0
	_gloc_time = 0.0
	_buffet = 0.0
	_bank = 0.0
	_pitch_sm = 0.0
	_roll_sm = 0.0
	_spin = 0.0
	_skim = 0.0
	if jet:
		jet.reset(self)
	if _overdrive:
		_overdrive = false
		EventBus.overdrive_changed.emit(false)
	_teleported = true
	_sync_node()
	_update_engine()


## `reason`: &"estrellado" (tocaste el agua) o &"derribado" (te quedaste sin HP). Lo oye la misión.
func _crash(reason: StringName) -> void:
	EventBus.player_down.emit(reason)
	position.y = 14.0
	var f := Vector3(orient.x.x, 0.0, orient.x.z).normalized()
	if f.length() < 0.1:
		f = Vector3.RIGHT
	orient = Basis(f, Vector3.UP, f.cross(Vector3.UP)).orthonormalized()
	velocity = f * tuning.speed_start
	speed = tuning.speed_start
	fuel = tuning.fuel_start   # respawn
	hp = max_hp                # respawn con HP completo
	_spin = 0.0                # cortar cualquier tirabuzón heredado
	if jet:
		jet.reset(self)
	reload_bombs()             # rearme: bombas de vuelta en los pilones
	_teleported = true
	_sync_node()               # salto de posición: que el motor no interpole a través del respawn
	EventBus.player_respawned.emit()   # el CombatSystem repone el Exocet


func _update_engine() -> void:
	if jet_exterior and jet:
		jet_exterior.power = jet.spool
	if _engine_mat == null:
		return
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
	if exterior:
		# Los accesorios siguen en coordenadas del juego. Sólo la malla usa metros.
		var shell := exterior.instantiate() as Node3D
		jet_exterior = shell as JetExterior
		_update_engine()
		shell.scale = Vector3.ONE / tuning.meters_per_unit
		# En el polígono los soportes de práctica ocupan los anclajes alares.
		var tanks := shell.get_node_or_null("Depositos") as Node3D
		if tanks and store_visual:
			tanks.hide()
		_model.add_child(shell)
		return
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


## Carga N bombas visibles en pilones bajo el ala. Lo llama el CombatSystem (combat_tuning.bomb_stock).
func set_bomb_load(n: int) -> void:
	for m in _bomb_mounts:
		m.queue_free()
	_bomb_mounts.clear()
	_bombs = n
	_bomb_load = n
	for i in range(n):
		var t := 0.0 if n <= 1 else float(i) / float(n - 1) * 2.0 - 1.0   # -1..1 a lo ancho del ala
		if store_visual:
			var store := store_visual.instantiate() as Node3D
			store.scale = Vector3.ONE / tuning.meters_per_unit
			var z := signf(t) * (.88 + absf(t)*1.91)
			store.position = Vector3(-.62,-.88 + absf(z)*.074,z) / tuning.meters_per_unit
			_model.add_child(store)
			_bomb_mounts.append(store)
		else:
			_bomb_mounts.append(_bomb_box(Vector3(0.0, -0.32, t * 1.4)))


## Repone la carga completa y vuelve a mostrar los pilones (respawn / rearme).
func reload_bombs() -> void:
	_bombs = _bomb_load
	for m in _bomb_mounts:
		m.visible = true


func _bomb_box(pos: Vector3) -> Node3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.95, 0.2, 0.2)   # cuerpo alargado, nariz hacia adelante (X)
	mi.mesh = bm
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.18, 0.2)
	m.roughness = 0.7
	mi.material_override = m
	_model.add_child(mi)
	return mi


func bombs_remaining() -> int:
	return _bombs


## Suelta la próxima bomba: oculta su pilón y devuelve su posición mundial (para spawnear el proyectil).
func release_next_bomb() -> Vector3:
	if _bombs <= 0:
		return position
	_bombs -= 1
	var mount := _bomb_mounts[_bombs]
	mount.visible = false
	return mount.global_position
