class_name FlightCamera
extends Camera3D
## Cámara de vuelo con tres modos que cicla [C]:
##  - CHASE (After Burner): detrás del avión, sigue el cabeceo, FOV por velocidad,
##    up por transporte paralelo (sin flips al hacer loops), deja ver los rulos.
##  - COCKPIT (1ª persona): pegada a la cabina, rota con el avión (roll/pitch) → inmersiva.
##  - TÁCTICA 3·4: altura fija relativa, no rota con el rumbo, mira al avión.

enum Mode { CHASE, COCKPIT, TACTICAL }

## Ubicación del ojo del piloto en coords locales del avión (la cabina está en ~(0.5, 0.34)).
const COCKPIT_FWD := 0.55               ## adelante (hacia el morro)
const COCKPIT_UP := 0.6                 ## arriba (sobre la cabina, para ver por encima del morro)
const COCKPIT_FOV := 70.0               ## FOV más amplio = sensación de cabina

var aircraft: Aircraft
var tuning: FlightTuning
var _mode := Mode.CHASE
var _cam_up := Vector3.UP               ## up persistente (transporte paralelo)


func _ready() -> void:
	# La cámara se mueve por FRAME (no por tick), siguiendo la pose INTERPOLADA del avión: así el seguimiento
	# es suave a cualquier refresco de pantalla. Por eso el motor no tiene que interpolarla a ella.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	projection = PROJECTION_PERSPECTIVE
	fov = tuning.fov_base if tuning else 50.0
	current = true
	if aircraft != null:
		aircraft.set_model_visible(_mode != Mode.COCKPIT)


func is_cockpit() -> bool:
	return _mode == Mode.COCKPIT


## Salta a un modo puntual (lo usa el MissionDirector para los cambios de acto). El jugador igual
## puede seguir ciclando con [C].
func set_mode(m: Mode) -> void:
	_mode = m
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


func _process(delta: float) -> void:
	if aircraft == null:
		return
	var view := aircraft.view_transform()   # pose interpolada entre ticks (no la del último tick)
	match _mode:
		Mode.CHASE:
			_chase(view, delta)
		Mode.COCKPIT:
			_cockpit(view, delta)
		_:
			_tactical(view, delta)


func _chase(view: Transform3D, delta: float) -> void:
	var p := view.origin
	var fwd := view.basis.x.normalized()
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
	if buf > 0.01:
		position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * buf * 0.35
	look_at(p + fwd * tuning.chase_look, up)
	var sf := clampf((aircraft.speed - tuning.speed_min) / (tuning.speed_max - tuning.speed_min), 0.0, 1.0)
	fov = lerpf(fov, tuning.fov_base + sf * tuning.fov_boost, 3.0 * delta)


## Cabina (1ª persona): el ojo va pegado a la cabina y la cámara rota EXACTAMENTE con el avión
## (roll, cabeceo, guiñada, incluso invertido) → inmersión total. Sin lag: está buloneada al avión.
func _cockpit(view: Transform3D, _delta: float) -> void:
	var fwd := view.basis.x.normalized()
	var up := view.basis.y.normalized()
	var eye := view.origin + view.basis * Vector3(COCKPIT_FWD, COCKPIT_UP, 0.0)
	# Buffeting: temblor de cabina por sobrevelocidad / borde de pérdida (en ejes del avión).
	var buf := aircraft.buffet_amount()
	if buf > 0.01:
		eye += view.basis * (Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * buf * 0.12)
	global_position = eye
	look_at(eye + fwd, up)
	fov = lerpf(fov, COCKPIT_FOV, 10.0 * _delta)


func _tactical(view: Transform3D, delta: float) -> void:
	var p := view.origin
	var goal := p + Vector3(0, tuning.tac_height, tuning.tac_back)
	position = position.lerp(goal, tuning.tac_lerp * delta)
	look_at(p, Vector3.UP)
	fov = lerpf(fov, 48.0, 4.0 * delta)


func mode_name() -> String:
	match _mode:
		Mode.CHASE:
			return "CHASE"
		Mode.COCKPIT:
			return "COCKPIT"
		_:
			return "3·4 TÁCTICA"
