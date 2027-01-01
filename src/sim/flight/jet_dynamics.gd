class_name JetDynamics
extends RefCounted
## Masa puntual con alabeo y ángulo de ataque dinámicos. El eje X del marco
## de viento sigue la velocidad. Y es la normal del ala, Z el ala derecha.
## El morro difiere de X en el ángulo de ataque y en el derrape, positivo con
## el morro a la derecha de la trayectoria. El único estado compartido entre aviones es el perfil.

var profile: JetTuning
var external_drag := 0.
var _lift_factor := 1.
var roll_rate := 0.0
var bank_hold := 0.0
var alpha_rate := 0.0
var spool := 0.0
var elevator := 0.0
var aileron := 0.0
var rudder := 0.0
## Derrape en radianes y su velocidad. Con cero exacto el vuelo es coordinado.
var slip := 0.0
var slip_rate := 0.0
var previous_slip := 0.0
## Giro lateral que la deriva ya acompaña. Lo que falta aparece como derrape.
var steady_drift := 0.0
## Segundos desde que se soltó cada eje. Gradúan la entrada de la ayuda.
var _roll_free := INF
var _pitch_free := INF
## De 0 a 1 cuando el mar queda cerca para el arco de nivelación normal.
var _urgency := 0.0
var bank := 0.0
var path := 0.0
var previous_alpha := 0.0
var reset_count := 0

func _init(data: JetTuning) -> void:
	profile = data

func reset(plane: Aircraft) -> void:
	reset_count += 1
	trim_for_flight(plane)

## Retomar el vuelo desde el marco de viento sin reiniciar el mundo ni la cámara.
func trim_for_flight(plane: Aircraft) -> void:
	roll_rate = 0.0
	bank_hold = 0.0
	alpha_rate = 0.0
	elevator = 0.0
	aileron = 0.0
	rudder = 0.0
	slip = 0.0
	slip_rate = 0.0
	previous_slip = 0.0
	_roll_free = INF
	_pitch_free = INF
	_urgency = 0.0
	spool = plane.throttle if plane.fuel > 0.0 else 0.0
	var wind := plane.orient
	bank = 0.0
	bank = _bank_angle(wind)
	steady_drift = _drift(plane, wind)
	path = asin(clampf(wind.x.y, -1.0, 1.0))
	var density := _density(plane)
	var trim := _incidence(profile.gravity * cos(path), plane.speed, spool * profile.thrust_max * pow(density,.8),density)
	var limit := deg_to_rad(profile.aoa_crit_deg - profile.aoa_limit_margin)
	plane.aoa = clampf(trim, -limit, limit)
	previous_alpha = plane.aoa
	plane.orient = wind.rotated(wind.z, plane.aoa)

## Del avión a la trayectoria y de vuelta. Primero el derrape sobre la normal,
## después la incidencia sobre el ala.
func _wind(plane: Aircraft) -> Basis:
	var body := plane.orient
	if slip != 0.0:
		body = body.rotated(body.y.normalized(), slip)
	return body.rotated(body.z, -plane.aoa)

func body_frame(wind: Basis, alpha: float) -> Basis:
	var body := wind.rotated(wind.z, alpha)
	return body.rotated(body.y.normalized(), -slip) if slip != 0.0 else body

## En tierra las ruedas alinean el morro con la marcha.
func settle_slip(pedal: float, dt: float) -> void:
	previous_slip = slip
	slip = move_toward(slip, 0.0, dt * .3)
	slip_rate = 0.0
	rudder = move_toward(rudder, pedal, dt / maxf(profile.rudder_time, .01))

func _bank_angle(wind: Basis) -> float:
	# En vertical la referencia de horizonte es indeterminada.
	if absf(wind.x.y) > .99999:
		return bank
	return atan2(-wind.z.y, wind.y.y)

func _density(plane: Aircraft) -> float:
	if profile.density_height_m <= 0.:
		return 1.
	return exp(-maxf(0.,plane.altitude_m()) / profile.density_height_m)

func _incidence(normal: float, speed: float, thrust: float, density := 1.) -> float:
	# Invertir la curva de sustentación en su tramo lineal. Para el trim
	# basta la aproximación sin(alpha) ≈ alpha del empuje normal.
	var slope := profile.lift_k * speed * speed * profile.cl_slope * density * _lift_factor
	var zero := deg_to_rad(profile.zero_lift_deg)
	return (normal + zero * slope) / maxf(.001, slope + thrust)

## Margen de picada para la guía. La distancia vertical de un arco hasta
## nivelar es R * (1 - cos(ángulo)). Anticipar reacción y recorrido de palanca.
func pullout_margin_m(plane: Aircraft, reaction: float) -> float:
	var g := profile.gravity
	var v := plane.speed
	var slope := maxf(-path, 0.0)
	var ahead := reaction * maxf(0.0, -elevator)
	var future := minf(PI * .5, slope + ahead * profile.push_g * g / maxf(1.0, v))
	var loss := v * sin((slope + future) * .5) * ahead
	var arc := v * v * (1.0 - cos(future)) / (profile.level_g * g)
	return (arc + loss) * profile.meters_per_unit

func _required_pull(plane: Aircraft) -> float:
	var room := maxf(.01, (plane.altitude_m() - profile.recovery_alt_m) / profile.meters_per_unit)
	return plane.speed * plane.speed * (1.0 - cos(path)) / room

func _level_force(plane: Aircraft) -> float:
	var t := profile
	var vertical := -path * t.path_gain * plane.speed
	var wheels := plane.landing
	if wheels and wheels.assist_final:
		# En final el centrado amortigua la velocidad vertical. El piloto
		# conserva cabeceo, potencia y alineación, y puede irse al aire.
		var rate := 0.
		if wheels.down and wheels.flap > 0 and plane.throttle < .8:
			var h := plane.altitude_m()-wheels.strip.elevation_m-wheels.height(plane.orient)
			var to_aim := plane.position.x*t.meters_per_unit-wheels.strip.length_m+435.
			var descent := 5.3
			if plane.velocity.x < 0. and to_aim > 150.:
				descent = clampf(h*absf(plane.velocity.x)*t.meters_per_unit/to_aim,4.6,6.25)
			rate = -lerpf(1.7,descent,smoothstep(1.,12.,h))
		vertical = (rate/t.meters_per_unit-plane.velocity.y)*1.3
		return (t.gravity*cos(path)+vertical)/maxf(.6,cos(bank))
	# Con poco margen, cerrar el radio de recuperación hasta agotar la
	# autoridad disponible. No se toca la posición ni se impone un piso.
	var limit := clampf(_required_pull(plane), t.level_g * t.gravity, t.recovery_g * t.gravity)
	# Soltar no es una orden de nivelar ya: la corrección entra de a poco. Si
	# el mar apremia, entra entera y sin esperar.
	var ease := maxf(smoothstep(0.0, t.ease_s, _pitch_free), _urgency)
	vertical = clampf(vertical, -t.level_push_g * t.gravity, limit) * ease
	return (t.gravity * cos(path) + vertical) / maxf(.45, cos(bank))

func _roll(wind: Basis, stick: float, assisted: bool, authority: float, dt: float) -> Basis:
	var t := profile
	# La palanca pide una velocidad de rotación sobre el eje local. Con
	# cabeceo activo hay que poder pasar la vertical y tirar en invertido.
	# El viento de costado levanta el ala que avanza, aun sin tocar el alabeo.
	var target := aileron * t.roll_rate + slip * t.dihedral
	if not is_zero_approx(stick) or not is_zero_approx(elevator):
		bank_hold = t.bank_hold_s
		_roll_free = 0.0
	else:
		bank_hold = maxf(0.0, bank_hold - dt)
		if assisted and bank_hold <= 0.0:
			_roll_free += dt
			var error := -_bank_angle(wind)
			var horizon := smoothstep(.0, .25, 1.0 - absf(wind.x.y))
			var pace := lerpf(t.bank_rate, t.roll_rate, _urgency)
			var ease := maxf(smoothstep(0.0, t.ease_s, _roll_free), _urgency)
			target += clampf(error * t.bank_gain, -pace, pace) * horizon * ease
	var accel := (target * authority - roll_rate) / maxf(.01, t.roll_response)
	roll_rate += clampf(accel, -t.roll_accel, t.roll_accel) * dt
	return wind.rotated(wind.x, roll_rate * dt)

func _command(plane: Aircraft, stick: float, assisted: bool, thrust: float, density: float) -> float:
	var t := profile
	var g := t.gravity
	# La carga pedida cae al perder velocidad. A baja velocidad aún se
	# puede exceder la sustentación disponible tirando a fondo en manual.
	var energy := clampf(pow(plane.speed / t.speed_start, 1.5), .5, 1.0)
	var pull := stick * (t.pull_g if stick > 0.0 else t.push_g) * energy
	var normal := g * (cos(path) + pull)
	if assisted:
		# Sólo al centrar se pide nivelar. Cerca de la vertical y en
		# invertido el horizonte deja de ser una referencia de mando.
		var upright := maxf(smoothstep(.10, .52, cos(bank)), smoothstep(1.3, 1.54, absf(path)))
		var level := 1.0 - smoothstep(0.0, .12, absf(elevator)) if is_zero_approx(plane.intent.pitch) else 0.0
		var recovery := clampf(_level_force(plane), -t.push_g * g, (1.0 + t.recovery_g) * g)
		normal = lerpf(normal, recovery, upright * level)
	var alpha := _incidence(normal, plane.speed, thrust, density)
	var limit := t.aoa_crit_deg - t.aoa_limit_margin
	if not assisted:
		limit += (t.stall_aoa_max_deg + t.aoa_limit_margin) * absf(stick)
	if plane.is_flameout():
		var glide := t.glide_speed_kn / (1.94384 * t.meters_per_unit)
		alpha = _incidence(g, glide, 0.0) + stick * deg_to_rad(12.0)
	return clampf(alpha, -deg_to_rad(limit), deg_to_rad(limit))

## Velocidad a la que el peso curva la trayectoria hacia el ala baja, rad/s.
func _drift(plane: Aircraft, wind: Basis) -> float:
	return -profile.gravity * wind.z.y / maxf(profile.speed_min, plane.speed)

## El timón corre el morro hacia un costado y la deriva lo devuelve con una
## oscilación amortiguada. La fuerza lateral se aplica después a la trayectoria.
func _yaw(plane: Aircraft, wind: Basis, pedal: float, assisted: bool, authority: float, dt: float) -> void:
	var t := profile
	rudder = move_toward(rudder, pedal, dt / maxf(t.rudder_time, .01))
	# Con más presión dinámica la deriva opone más resistencia al timón.
	var reach := deg_to_rad(t.slip_max_deg) * clampf(t.speed_start / maxf(1.0, plane.speed), .5, 1.35)
	var target := rudder * authority * reach
	var drift := _drift(plane, wind)
	steady_drift = lerpf(steady_drift, drift, 1.0 - exp(-dt / maxf(.01, t.slip_settle)))
	if not assisted:
		target -= ((drift - steady_drift) * t.slip_lag + roll_rate * t.adverse_yaw) * authority
	var omega := t.yaw_frequency
	slip_rate += (omega * omega * (target - slip) - 2.0 * omega * t.yaw_damping * slip_rate) * dt
	previous_slip = slip
	slip += slip_rate * dt
	if is_zero_approx(target) and absf(slip) < .00005 and absf(slip_rate) < .0005:
		slip = 0.0
		slip_rate = 0.0

func step(plane: Aircraft, dt: float) -> void:
	var t := profile
	_lift_factor = plane.landing.lift_scale() if plane.landing else 1.
	var over := plane.overspeed_amount()
	var stall := smoothstep(t.aoa_crit_deg, t.aoa_crit_deg + t.stall_break_deg, absf(plane.aoa_deg()))
	var awake := not plane.is_gloc()
	var assisted := plane.intent.assisted and awake and not plane.is_flameout()
	var roll := plane.intent.roll if awake else 0.0
	var pitch := plane.intent.pitch if awake else 0.0
	var yaw := plane.intent.yaw if awake else 0.0
	# Con una tecla se puede dar un toque corto sin pedir la carga máxima.
	# La palanca vuelve al centro más rápido de lo que llega al tope.
	var centering := (pitch - elevator) * elevator < 0.0
	# La carga máxima se gana sosteniendo: el último tramo opone resistencia.
	var firm := absf(elevator) >= t.firm_from and absf(pitch) > absf(elevator)
	var slew := (2.5 if centering else t.firm_rate if firm else 1.0) / maxf(t.stick_time, .01)
	elevator = move_toward(elevator, pitch, slew * dt)
	aileron = move_toward(aileron, roll, dt / maxf(t.roll_stick_time, .01))
	_pitch_free = _pitch_free + dt if is_zero_approx(pitch) else 0.0
	var authority := lerpf(1.0, t.compress_auth_min, over) * (1.0 - .68 * stall)
	authority *= smoothstep(0.0, t.speed_min, plane.speed)
	var wind := _wind(plane)
	if plane.landing:
		roll *= smoothstep(0.,.45,plane.landing.air_time)
		yaw *= smoothstep(0.,.45,plane.landing.air_time)
	# El timón no depende del ala. Conserva el mando durante la pérdida.
	_yaw(plane, wind, yaw, assisted, lerpf(1.0, t.compress_auth_min, over) * smoothstep(0.0, t.speed_min, plane.speed), dt)
	_urgency = smoothstep(.3, .8, _required_pull(plane) / (t.level_g * t.gravity)) if path < 0.0 else 0.0
	wind = _roll(wind, roll, assisted, authority, dt)
	# La autorrotación nace sólo de una pérdida asimétrica. El timón contrario la corta.
	var spin_target := clampf(roll + rudder, -1.0, 1.0) * stall * t.spin_rate_max * maxf(0.0, pitch)
	var spin_gain := t.spin_build if absf(spin_target) > absf(plane._spin) else t.spin_recover
	plane._spin = move_toward(plane._spin, spin_target, spin_gain * dt)
	wind = wind.rotated(wind.x, plane._spin * dt)
	bank = _bank_angle(wind)
	path = asin(clampf(wind.x.y, -1.0, 1.0))

	spool = lerpf(spool, plane.throttle if plane.fuel > 0 else 0.0, 1.0 - exp(-dt / maxf(.01,t.spool_s)))
	var density := _density(plane)
	var thrust := spool * t.thrust_max * pow(density,.8) * (t.skim_thrust_mult if plane.is_overdrive() else 1.0)
	var target := _command(plane, elevator * authority, assisted, thrust, density)
	var omega := t.pitch_frequency
	var accel := omega * omega * (target - plane.aoa) - 2.0 * omega * t.pitch_damping * alpha_rate
	alpha_rate += clampf(accel, -t.pitch_accel, t.pitch_accel) * dt
	alpha_rate = clampf(alpha_rate, -t.pitch_rate, t.pitch_rate)
	previous_alpha = plane.aoa
	plane.aoa += alpha_rate * dt

	var v2 := plane.speed * plane.speed * density
	var cl := plane._lift_coef(plane.aoa, deg_to_rad(t.zero_lift_deg))*_lift_factor
	var gear_drag := plane.landing.drag() if plane.landing else 0.
	var drag := (t.drag_k + external_drag + gear_drag + t.induced_k * cl * cl + t.stall_drag * stall + t.slip_drag * slip * slip) * v2
	var normal := t.lift_k * cl * v2 + thrust * sin(plane.aoa)
	normal = clampf(normal, -t.max_load * t.gravity, t.max_load * t.gravity)
	var axial := thrust * cos(plane.aoa) - drag
	# Con el morro corrido el aire pega de costado y la trayectoria lo sigue de a poco.
	var side := (t.side_force * t.lift_k * t.cl_slope * v2 + thrust) * sin(slip)
	var acceleration := wind.x * axial + wind.y * normal + wind.z * side + Vector3.DOWN * t.gravity
	# La componente lateral de la sustentación es la que curva la trayectoria.
	# Transportar el marco al nuevo vector velocidad, incluso en un rulo.
	var old_velocity := plane.velocity
	plane.velocity = (old_velocity + acceleration * dt).limit_length(t.speed_cap)
	plane.speed = plane.velocity.length()
	if plane.speed > .001:
		var direction := plane.velocity / plane.speed
		# En horizontal los giros por tick son menores que la precisión de
		# acos(dot). Conservar el seno para que el eje siga a la velocidad
		# incluso durante una aceleración larga a baja altura.
		var axis := wind.x.cross(direction)
		var w := 1. + wind.x.dot(direction)
		var turn := Quaternion(axis.x,axis.y,axis.z,w).normalized() if w>.00001 else Quaternion(wind.x,direction)
		wind = (Basis(turn) * wind).orthonormalized()
	plane.orient = body_frame(wind, plane.aoa)
	plane.position += (old_velocity + plane.velocity) * (.5 * dt)
	plane._g_load = normal / t.gravity
	plane._bank = -roll_rate / maxf(.01,t.roll_rate)
	plane._buffet = maxf(over, smoothstep(t.aoa_warn_deg, t.aoa_crit_deg + 2.0,absf(plane.aoa_deg())))
