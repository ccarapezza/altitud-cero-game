class_name PlayerController
extends Controller
## Teclado / joystick → `PilotIntent`. Es el ÚNICO lugar donde el vuelo lee `Input`.
## Aplica la curva expo del stick (centro blando, extremos sensibles), que es cosa del mando humano:
## una IA o un guion escriben la intención directamente.

var tuning: FlightTuning
var inverted := false
var assisted := false


func write_intent(intent: PilotIntent, _delta: float) -> void:
	intent.assisted = assisted
	# Los nombres de las acciones son históricos: "pitch_down" es la palanca ATRÁS (tirar).
	intent.pitch = shape(-Input.get_axis(&"pitch_down", &"pitch_up"), tuning.pitch_expo)
	if inverted:
		intent.pitch *= -1.0
	intent.roll = shape(Input.get_axis(&"roll_left", &"roll_right"), tuning.roll_expo)
	intent.yaw = shape(Input.get_axis(&"yaw_left", &"yaw_right"), tuning.roll_expo)
	intent.throttle = Input.get_axis(&"throttle_down", &"throttle_up")
	_weapons(intent)

func _weapons(intent: PilotIntent) -> void:
	intent.fire = Input.is_action_pressed(&"fire_cannon")
	intent.release_bombs = Input.is_action_pressed(&"drop_bomb") or Input.is_action_just_pressed(&"drop_bomb")
	intent.launch_missile = Input.is_action_pressed(&"launch_exocet") or Input.is_action_just_pressed(&"launch_exocet")
	intent.cycle_target = Input.is_action_just_pressed(&"cycle_lock")
	if Input.is_action_just_pressed(&"toggle_emcon"):
		intent.emcon = not intent.emcon


## Curva expo del stick: e=0 lineal, e=1 cúbica pura. Conserva el signo.
static func shape(x: float, e: float) -> float:
	return e * x * x * x + (1.0 - e) * x
