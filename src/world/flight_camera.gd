class_name FlightCamera
extends Camera3D
## Cámara de vuelo con tres modos que cicla [C]:
##  - CHASE: detrás del avión. En campaña y polígono sigue la trayectoria
##    con amortiguación. En el laboratorio sigue el morro.
##  - COCKPIT (1ª persona): pegada a la cabina, rota con el avión (roll/pitch) → inmersiva.
##  - TÁCTICA 3·4: altura fija relativa, no rota con el rumbo, mira al avión.

enum Mode { CHASE, COCKPIT, TACTICAL }

## Ubicación del ojo del piloto en coords locales del avión (la cabina está en ~(0.5, 0.34)).
const COCKPIT_FWD := 0.55               ## adelante (hacia el morro)
const COCKPIT_UP := 0.6                 ## arriba (sobre la cabina, para ver por encima del morro)
const COCKPIT_FOV := 70.0               ## FOV más amplio = sensación de cabina

var aircraft: Aircraft
var tuning: FlightTuning
var close_chase := false
var reduce_motion := false
var observation_target: Node3D
var following := false
var _load_impulse := 0.
var _vibration := 0.
var _follow_pose := Transform3D.IDENTITY
var _linger := 0.
var _released_s := 0.
var _drop_axes := Basis.IDENTITY
var refueling: RefuelFlight
var _normal_fov := 0.
var _observing_time := 0.
var _mode := Mode.CHASE
var _cam_up := Vector3.UP               ## up persistente (transporte paralelo)
var _trail := Vector3.ZERO
var _roll_follow := 0.0
var _steady_speed := 0.0
var _shake := FastNoiseLite.new()
var _shake_time := 0.0
var _last_reset := -1
var _spray: MultiMeshInstance3D
var _air: ShaderMaterial
var _glass: MultiMeshInstance3D
var _drops := ShaderMaterial.new()
var _wet := 0.
var _spray_reset := -1


func _ready() -> void:
	# La cámara se mueve por FRAME (no por tick), siguiendo la pose INTERPOLADA del avión: así el seguimiento
	# es suave a cualquier refresco de pantalla. Por eso el motor no tiene que interpolarla a ella.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	projection = PROJECTION_PERSPECTIVE
	fov = tuning.fov_base if tuning else 50.0
	current = true
	if aircraft != null:
		aircraft.set_model_visible(_mode != Mode.COCKPIT)
		if close_chase and aircraft.jet:
			_build_spray()


func _build_spray() -> void:
	_air = ShaderMaterial.new()
	_air.shader = preload("res://shaders/rocio.gdshader")
	var mist := MultiMesh.new()
	mist.transform_format = MultiMesh.TRANSFORM_3D
	mist.use_custom_data = true
	mist.mesh = QuadMesh.new()
	mist.instance_count = 480
	mist.custom_aabb = AABB(Vector3.ONE * -18.0, Vector3.ONE * 36.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	for i in mist.instance_count:
		mist.set_instance_transform(i, Transform3D.IDENTITY)
		mist.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_spray = MultiMeshInstance3D.new()
	_spray.multimesh = mist
	_spray.material_override = _air
	_spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_spray)
	# Reutilizar la distribución de semillas del aire para las gotas del parabrisas.
	_glass = MultiMeshInstance3D.new()
	_glass.multimesh = mist
	_drops.shader = preload("res://shaders/parabrisas.gdshader")
	_drops.render_priority = 5
	_glass.material_override = _drops
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_glass.hide()
	add_child(_glass)


func sea_spray(dt: float, seconds: float, amount: float) -> void:
	if not _glass:
		return
	if _spray_reset != aircraft.jet.reset_count or reduce_motion:
		_spray_reset = aircraft.jet.reset_count
		_wet = 0.
	if not reduce_motion:
		_wet = lerpf(_wet, amount, 1.-exp(-dt * (11. if amount > _wet else 2.7)))
	_glass.visible = is_cockpit() and _wet > .025
	if _glass.visible:
		_drops.set_shader_parameter(&"seconds", seconds)
		_drops.set_shader_parameter(&"wetness", _wet)


func is_cockpit() -> bool:
	return _mode == Mode.COCKPIT


func current_mode() -> Mode:
	return _mode


## Salta a un modo puntual (lo usa el MissionDirector para los cambios de acto). El jugador igual
## puede seguir ciclando con [C].
func set_mode(m: Mode) -> void:
	_mode = m
	_trail = Vector3.ZERO
	# Desde la cabina el modelo exterior no sirve (verías el interior de las cajas) → ocultarlo.
	if aircraft != null:
		aircraft.set_model_visible(_mode != Mode.COCKPIT)


func go_tactical() -> void:
	set_mode(Mode.TACTICAL)


func go_chase() -> void:
	set_mode(Mode.CHASE)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		set_mode((_mode + 1) % Mode.size())   # CHASE → COCKPIT → TÁCTICA → CHASE


func weapon_pulse(kind: StringName) -> void:
	if kind == &"bomb":
		_released_s = 0.
		_drop_axes = Basis(Vector3.UP,-atan2(aircraft.velocity.z,aircraft.velocity.x))
	if reduce_motion:
		return
	if kind == &"bomb":
		_load_impulse = 1.
	else:
		_vibration = 1.

## Vista opcional de la práctica. El jugador sigue al mando en todo momento.
func watch_store(pressed: bool, body: Node3D, delta: float) -> void:
	var meters := tuning.meters_per_unit
	var mounted := aircraft.bombs_remaining() > 0 and not is_instance_valid(body)
	if not pressed:
		_linger = 0.
	elif mounted or is_instance_valid(body):
		var pose := aircraft.view_transform()
		var p := pose * (Vector3(-.28,-1.23,0.)/meters) if mounted else body.get_global_transform_interpolated().origin
		var side := Basis(Vector3.UP,-atan2(aircraft.velocity.z,aircraft.velocity.x)) if mounted else _drop_axes
		var flight := 0. if mounted else smoothstep(.18,1.32,_released_s)
		var wide := 1.-smoothstep(4.,44.,p.y*meters)
		var offset := Vector3(-9.,-5.8,9.).lerp(Vector3(-10.,4.,6.6),flight)
		# Mantener el objetivo y el ojo por encima de las crestas en rasante.
		offset = offset.lerp(Vector3(-18.,11.,12.),wide)
		var center := p + Vector3.UP*wide*3.7/meters
		_follow_pose = Transform3D(Basis.IDENTITY,p+side*offset/meters).looking_at(center)
		_linger = 1.25
	else:
		_linger = maxf(0.,_linger-delta)
	following = _linger > 0.
	aircraft.set_model_visible(following or not is_cockpit())

func _process(delta: float) -> void:
	if aircraft == null:
		return
	if _normal_fov > 0.:
		fov = _normal_fov
		_normal_fov = 0.
	_shake_time += delta
	var view := aircraft.view_transform()   # pose interpolada entre ticks (no la del último tick)
	match _mode:
		Mode.CHASE:
			_chase(view, delta)
		Mode.COCKPIT:
			_cockpit(view, delta)
		_:
			_tactical(view, delta)
	if refueling:
		_refuel_view(view)
	if observation_target:
		# Mantener la cámara habitual actualizada detrás de la vista de observación.
		_observing_time += delta
		_normal_fov = fov
		global_position = view.origin + view.basis*Vector3(6.2,1.25,0.)/tuning.meters_per_unit
		var point := observation_target.global_position + Vector3.UP*12./tuning.meters_per_unit
		var range_m := global_position.distance_to(point)*tuning.meters_per_unit
		var lens := clampf(rad_to_deg(2.*atan(94./maxf(1.,range_m))),5.,32.)
		fov = lerpf(30.,lens,1. if reduce_motion else smoothstep(0.,.22,_observing_time))
		look_at(point)
	else:
		_observing_time = 0.
	_released_s += delta
	_load_impulse = maxf(0.,_load_impulse-delta*2.7)
	_vibration = maxf(0.,_vibration-delta*10.)
	if following:
		_normal_fov = fov
		fov = 48.
		global_transform = _follow_pose
	elif not reduce_motion and not refueling and _mode != Mode.TACTICAL:
		var strength := 1. if is_cockpit() else .52
		rotate_object_local(Vector3.RIGHT,strength*(.013*_load_impulse*sin(_load_impulse*TAU)+.0037*_vibration))
		rotate_object_local(Vector3.UP,strength*.0021*_vibration*sin(19.*_vibration))
	if _spray:
		_spray.visible = not following and not reduce_motion and _mode != Mode.TACTICAL and not observation_target
		if _spray.visible:
			_air.set_shader_parameter(&"velocity", aircraft.velocity)
			_air.set_shader_parameter(&"intensity", _speed_effect() * (.43 if is_cockpit() else .66))


func _refuel_view(view: Transform3D) -> void:
	var flight := refueling
	var weight := smoothstep(.0,4.,flight.elapsed)
	if flight.phase == RefuelFlight.Phase.DEPART:
		weight *= 1.-smoothstep(1.,5.95,flight.since)
	var approach := smoothstep(.0,flight.profile.join_s,flight.elapsed)
	var offset := Vector3(-17.,5.8,5.1).lerp(Vector3(-18.65,5.8,9.35),approach)
	var focus := Vector3(9.,1.18,-8.34)
	var lens := 54.
	if _mode==Mode.COCKPIT:
		offset = Vector3(2.36,1.32,0.)
		focus = Vector3(14.,-.85,-.26)
		lens = 56.
	elif _mode==Mode.TACTICAL:
		offset = Vector3(-21.,14.,23.)
		focus = Vector3(17.,1.,-10.)
		lens = 51.
	if not reduce_motion:
		var t := flight.elapsed
		var bump := exp(-flight.since*6.) if flight.phase in [RefuelFlight.Phase.TRANSFER,RefuelFlight.Phase.RECOVER,RefuelFlight.Phase.DEPART] else 0.
		offset += Vector3(0.,.022*sin(t*8.3)+bump*.11*sin(33.*t),.018*sin(13.*t))
	var pose := Transform3D(Basis.IDENTITY,view.origin+view.basis*offset/tuning.meters_per_unit)
	pose = pose.looking_at(view.origin+view.basis*focus/tuning.meters_per_unit,view.basis.y)
	global_transform = global_transform.interpolate_with(pose,weight)
	fov = lerpf(fov,lens,weight)

func _chase(view: Transform3D, delta: float) -> void:
	var p := view.origin
	var fwd := view.basis.x.normalized()
	if close_chase and aircraft.jet:
		_follow_path(view, delta)
		return
	var desired := p - fwd * tuning.chase_dist + Vector3(0, tuning.chase_h, 0)
	position = position.lerp(desired, tuning.chase_lerp * delta)
	# Up por transporte paralelo: continuo, sin flips en loops completos.
	var up := _cam_up - fwd * _cam_up.dot(fwd)
	if up.length() < 0.001:
		up = view.basis.y
	up = up.normalized()
	# Re-nivelar suave hacia la vertical solo cuando volás ~derecho (mata el drift sin pelear rulos).
	var level := 1.0 - clampf(absf(fwd.y) / 0.7, 0.0, 1.0)
	var world_perp := Vector3.UP - fwd * Vector3.UP.dot(fwd)
	if world_perp.length() > 0.1:
		up = up.lerp(world_perp.normalized(), clampf(2.5 * delta, 0.0, 1.0) * level).normalized()
	_cam_up = up
	# Buffeting: vibración de cámara por sobrevelocidad / borde de pérdida.
	var buf := aircraft.buffet_amount()
	if buf > 0.01 and not reduce_motion:
		position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * buf * 0.35
	look_at(p + fwd * tuning.chase_look, up)
	var sf := clampf((aircraft.speed - tuning.speed_min) / (tuning.speed_max - tuning.speed_min), 0.0, 1.0)
	fov = lerpf(fov, tuning.fov_base + sf * tuning.fov_boost, 3.0 * delta)


## Filtrar la dirección, nunca la posición absoluta. El alabeo sólo inclina el
## horizonte. Así, al nivelar las alas la cámara no orbita en sentido contrario.
func _follow_path(view: Transform3D, dt: float) -> void:
	var jet := aircraft.jet
	var t := jet.profile
	var alpha := lerpf(jet.previous_alpha, aircraft.aoa, Engine.get_physics_interpolation_fraction())
	# Con derrape el avión se ve cruzado porque la cámara sigue la trayectoria.
	var slip := lerpf(jet.previous_slip, jet.slip, Engine.get_physics_interpolation_fraction())
	var frame := view.basis.rotated(view.basis.y.normalized(), slip) if slip != 0.0 else view.basis
	var course := frame.x.rotated(frame.z.normalized(), -alpha).normalized()
	var snap := _trail == Vector3.ZERO or jet.reset_count != _last_reset
	if snap:
		_last_reset = jet.reset_count
		_trail = course
		_cam_up = view.basis.y if absf(course.y) > .95 else Vector3.UP
		_roll_follow = 0.0
		_steady_speed = aircraft.speed
	else:
		# Con vectores casi paralelos el eje de slerp pierde precisión,
		# particularmente en el tramo recto al oeste después del viraje.
		var blend := 1.0 - exp(-dt / maxf(.01,t.camera_time))
		_trail = (_trail.lerp(course,blend) if _trail.dot(course)>.9999 else _trail.slerp(course,blend)).normalized()
	var up := _cam_up.slide(_trail)
	if up.length_squared() < .0001:
		up = view.basis.y.slide(_trail)
	up = up.normalized()
	# Transportar el encuadre por los dos pasos verticales del rulo. La
	# vertical del mundo cambia de lado en la cima y no debe voltear la cámara.
	var level := Vector3.UP.slide(_trail)
	if level.length_squared() > .01 and view.basis.y.y > 0.0:
		var angle := up.signed_angle_to(level.normalized(), _trail)
		var weight := smoothstep(.0, .7, view.basis.y.y) * smoothstep(.1, .65, level.length())
		up = up.rotated(_trail, clampf(angle, -1.0, 1.0) * (1.0 - exp(-dt * 3.0 * weight)))
	_cam_up = up
	var bank_sin := view.basis.y.dot(_trail.cross(up))
	var target := 0.0 if reduce_motion else bank_sin * t.cam_up_blend
	_roll_follow = lerpf(_roll_follow, target, 1.0 - exp(-dt / maxf(.01, t.camera_roll_time)))
	# Al ras, dejar espacio entre la cola y los instrumentos para ver la estela.
	# Usar la altitud media evita transmitir el vaivén de cada ola a la cámara.
	var low := 0. if reduce_motion else 1.-smoothstep(5., 36., view.origin.y*t.meters_per_unit)
	# Al dar gas el avión se adelanta en el cuadro y al frenar se acerca.
	_steady_speed = lerpf(_steady_speed, aircraft.speed, 1.0 - exp(-dt * 1.4))
	var surge := 0.0 if reduce_motion else clampf((aircraft.speed - _steady_speed) * .16, -.35, .45)
	position = view.origin - _trail * (t.chase_dist + .62*low + surge) + up * t.chase_h
	var target_point := view.origin + _trail * t.chase_look - up * (.71*low)
	look_at(target_point, up.rotated(_trail, _roll_follow))
	var buf := aircraft.buffet_amount()
	if buf > .01 and not reduce_motion:
		var jolt := _buffet_noise() * buf * .012
		rotate_object_local(Vector3.RIGHT, jolt.x)
		rotate_object_local(Vector3.BACK, jolt.z)
	var boost := _speed_effect()
	fov = lerpf(fov, t.fov_base + t.fov_boost * boost, 1.0 if snap else 1.0 - exp(-dt * 3.0))


## Sacudida continua de -1 a 1 por eje. Un valor al azar por cuadro temblaba distinto según los FPS.
func _buffet_noise() -> Vector3:
	_shake.frequency = 1.
	var t := _shake_time*11.
	return Vector3(_shake.get_noise_2d(t,0.),_shake.get_noise_2d(t,40.),_shake.get_noise_2d(t,80.))


func _speed_effect() -> float:
	if reduce_motion or not aircraft.jet:
		return 0.0
	var speed := smoothstep(tuning.speed_min, tuning.speed_max, aircraft.speed)
	var low := 1.0 - smoothstep(12.0, 210.0, aircraft.altitude_m())
	return speed * (.85 + .15 * low)


## Cabina (1ª persona): el ojo va pegado a la cabina y la cámara rota EXACTAMENTE con el avión
## (roll, cabeceo, guiñada, incluso invertido) → inmersión total. Sin lag: está buloneada al avión.
func _cockpit(view: Transform3D, delta: float) -> void:
	var fwd := view.basis.x.normalized()
	var up := view.basis.y.normalized()
	var offset := Vector3(COCKPIT_FWD, COCKPIT_UP, 0.0)
	if aircraft.jet_exterior and not aircraft.jet_exterior.pilot_eye_m.is_zero_approx():
		offset = aircraft.jet_exterior.pilot_eye_m / tuning.meters_per_unit
	var eye := view.origin + view.basis * offset
	# Buffeting: temblor de cabina por sobrevelocidad / borde de pérdida (en ejes del avión).
	var buf := aircraft.buffet_amount()
	if buf > 0.01 and not reduce_motion:
		eye += view.basis * (_buffet_noise() * buf * 0.05)
	global_position = eye
	look_at(eye + fwd, up)
	if aircraft.jet and buf > 0.01 and not reduce_motion:
		var jolt := _buffet_noise() * buf * .006
		rotate_object_local(Vector3.RIGHT, jolt.x)
		rotate_object_local(Vector3.BACK, jolt.z)
	fov = lerpf(fov, COCKPIT_FOV + 7.0 * _speed_effect(), 1.0 - exp(-7.0 * delta))


func _tactical(view: Transform3D, delta: float) -> void:
	var p := view.origin
	var goal := p + Vector3(0, tuning.tac_height, tuning.tac_back)
	if close_chase and aircraft.jet:
		# Un cambio de vista o un reinicio no debe barrer el mapa.
		position = goal
	else:
		position = position.lerp(goal, clampf(tuning.tac_lerp * delta, 0.0, 1.0))
	look_at(p, Vector3.UP)
	fov = lerpf(fov, 48.0, 1.0 - exp(-4.0 * delta))


func mode_name() -> String:
	match _mode:
		Mode.CHASE:
			return "CHASE"
		Mode.COCKPIT:
			return "COCKPIT"
		_:
			return "3·4 TÁCTICA"
