class_name FlightCamera
extends Camera3D
## Cámara de vuelo con dos modos conmutables ([C]):
##  - CHASE (After Burner): detrás del avión, sigue el cabeceo, FOV por velocidad,
##    up por transporte paralelo (sin flips al hacer loops), deja ver los rulos.
##  - TÁCTICA 3·4: altura fija relativa, no rota con el rumbo, mira al avión.

enum Mode { CHASE, TACTICAL }

var aircraft: Aircraft
var tuning: FlightTuning
var _mode := Mode.CHASE
var _cam_up := Vector3.UP               ## up persistente (transporte paralelo)


func _ready() -> void:
	projection = PROJECTION_PERSPECTIVE
	fov = tuning.fov_base if tuning else 50.0
	current = true


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_camera"):
		_mode = Mode.TACTICAL if _mode == Mode.CHASE else Mode.CHASE


func _process(delta: float) -> void:
	if aircraft == null:
		return
	if _mode == Mode.CHASE:
		_chase(delta)
	else:
		_tactical(delta)


func _chase(delta: float) -> void:
	var p := aircraft.position
	var fwd := aircraft.forward()
	var desired := p - fwd * tuning.chase_dist + Vector3(0, tuning.chase_h, 0)
	position = position.lerp(desired, tuning.chase_lerp * delta)
	# Up por transporte paralelo: continuo, sin flips en loops completos.
	var up := _cam_up - fwd * _cam_up.dot(fwd)
	if up.length() < 0.001:
		up = aircraft.orient.y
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
		position += Vector3(randf() - 0.5, randf() - 0.5, randf() - 0.5) * buf * 0.7
	look_at(p + fwd * tuning.chase_look, up)
	var sf := clampf((aircraft.speed - tuning.speed_min) / (tuning.speed_max - tuning.speed_min), 0.0, 1.0)
	fov = lerpf(fov, tuning.fov_base + sf * tuning.fov_boost, 3.0 * delta)


func _tactical(delta: float) -> void:
	var p := aircraft.position
	var goal := p + Vector3(0, tuning.tac_height, tuning.tac_back)
	position = position.lerp(goal, tuning.tac_lerp * delta)
	look_at(p, Vector3.UP)
	fov = lerpf(fov, 48.0, 4.0 * delta)


func mode_name() -> String:
	return "CHASE" if _mode == Mode.CHASE else "3·4 TÁCTICA"
