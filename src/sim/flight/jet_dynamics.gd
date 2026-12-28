class_name JetDynamics
extends RefCounted
## Masa puntual con alabeo y ángulo de ataque dinámicos. El eje X del marco
## de viento sigue la velocidad. Y es la normal del ala, Z el ala derecha.
## El morro difiere de X en el ángulo de ataque. Se supone vuelo coordinado
## sin resbalamiento. El único estado compartido entre aviones es el perfil.

var profile: JetTuning
var external_drag := 0.
var _lift_factor := 1.
var roll_rate := 0.0
var bank_hold := 0.0
var alpha_rate := 0.0
var spool := 0.0
var elevator := 0.0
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
	spool = plane.throttle if plane.fuel > 0.0 else 0.0
	var wind := plane.orient
	bank = 0.0
	bank = _bank_angle(wind)
	path = asin(clampf(wind.x.y, -1.0, 1.0))
	var density := _density(plane)
	var trim := _incidence(profile.gravity * cos(path), plane.speed, spool * profile.thrust_max * pow(density,.8),density)
	var limit := deg_to_rad(profile.aoa_crit_deg - profile.aoa_limit_margin)
	plane.aoa = clampf(trim, -limit, limit)
	previous_alpha = plane.aoa
	plane.orient = wind.rotated(wind.z, plane.aoa)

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
	var room := maxf(.01, (plane.altitude_m() - t.recovery_alt_m) / t.meters_per_unit)
	var required := plane.speed * plane.speed * (1.0 - cos(path)) / room
	var limit := clampf(required, t.level_g * t.gravity, t.recovery_g * t.gravity)
	vertical = clampf(vertical, -t.push_g * t.gravity, limit)
	return (t.gravity * cos(path) + vertical) / maxf(.45, cos(bank))

func _roll(wind: Basis, stick: float, assisted: bool, authority: float, dt: float) -> Basis:
	var t := profile
	# La palanca pide una velocidad de rotación sobre el eje local. Con
	# cabeceo activo hay que poder pasar la vertical y tirar en invertido.
	var target := stick * t.roll_rate
	if not is_zero_approx(stick) or not is_zero_approx(elevator):
		bank_hold = t.bank_hold_s
	else:
		bank_hold = maxf(0.0, bank_hold - dt)
		if assisted and bank_hold <= 0.0:
			var error := -_bank_angle(wind)
			var horizon := smoothstep(.0, .25, 1.0 - absf(wind.x.y))
			target = clampf(error * t.bank_gain, -t.roll_rate, t.roll_rate) * horizon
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

func step(plane: Aircraft, dt: float) -> void:
	var t := profile
	_lift_factor = plane.landing.lift_scale() if plane.landing else 1.
	var over := plane.overspeed_amount()
	var stall := smoothstep(t.aoa_crit_deg, t.aoa_crit_deg + t.stall_break_deg, absf(plane.aoa_deg()))
	var awake := not plane.is_gloc()
	var assisted := plane.intent.assisted and awake and not plane.is_flameout()
	var roll := plane.intent.roll if awake else 0.0
	var pitch := plane.intent.pitch if awake else 0.0
	# Con una tecla se puede dar un toque corto sin pedir la carga máxima.
	# La palanca vuelve al centro más rápido de lo que llega al tope.
	var centering := (pitch - elevator) * elevator < 0.0
	var slew := (2.5 if centering else 1.0) / maxf(t.stick_time, .01)
	elevator = move_toward(elevator, pitch, slew * dt)
	var authority := lerpf(1.0, t.compress_auth_min, over) * (1.0 - .68 * stall)
	authority *= smoothstep(0.0, t.speed_min, plane.speed)
	var wind := plane.orient.rotated(plane.orient.z, -plane.aoa)
	if plane.landing:
		roll *= smoothstep(0.,.45,plane.landing.air_time)
	wind = _roll(wind, roll, assisted, authority, dt)
	# La autorrotación nace sólo de una pérdida asimétrica.
	var spin_target := roll * stall * t.spin_rate_max * maxf(0.0, pitch)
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
	var drag := (t.drag_k + external_drag + gear_drag + t.induced_k * cl * cl + t.stall_drag * stall) * v2
	var normal := t.lift_k * cl * v2 + thrust * sin(plane.aoa)
	normal = clampf(normal, -t.max_load * t.gravity, t.max_load * t.gravity)
	var axial := thrust * cos(plane.aoa) - drag
	var acceleration := wind.x * axial + wind.y * normal + Vector3.DOWN * t.gravity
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
	plane.orient = wind.rotated(wind.z, plane.aoa)
	plane.position += (old_velocity + plane.velocity) * (.5 * dt)
	plane._g_load = normal / t.gravity
	plane._bank = -roll_rate / maxf(.01,t.roll_rate)
	plane._buffet = maxf(over, smoothstep(t.aoa_warn_deg, t.aoa_crit_deg + 2.0,absf(plane.aoa_deg())))
