class_name ScenarioController
extends Controller
## Maneja un avión siguiendo el guion de un `FlightScenario`. Lo usan las trazas doradas; también sirve para
## reproducir un escenario en el laboratorio de vuelo. El guion habla en "palanca" (como un humano), así que
## pasa por la misma curva expo que el `PlayerController`.

var scenario: FlightScenario
var aircraft: Aircraft
var tuning: FlightTuning
var _ticks := 0


func write_intent(intent: PilotIntent, delta: float) -> void:
	var t := float(_ticks) * delta
	_ticks += 1
	var stick := scenario.stick_at(t, aircraft.altitude_m(), aircraft.velocity.y * tuning.meters_per_unit)
	intent.pitch = PlayerController.shape(stick.x, tuning.pitch_expo)
	intent.roll = PlayerController.shape(stick.y, tuning.roll_expo)
	intent.throttle = stick.z


func restart() -> void:
	_ticks = 0
