extends Node
## PRUEBA DE SUAVIDAD (tick fijo + interpolación).
##
## La simulación corre a tick fijo y la pantalla a otro ritmo. Si la cámara leyera la posición del último tick,
## el avión avanzaría "a saltos" (frames con 0 ticks, frames con 1). Esta prueba mide, frame a frame, cuánto
## avanza la pose CRUDA (`position`) y cuánto la de PRESENTACIÓN (`Aircraft.view_transform()`), y exige que la
## segunda sea pareja.
##
##   godot --headless --fixed-fps 144 --path . res://tests/SmoothnessProbe.tscn
##
## El refresco simulado (--fixed-fps) tiene que ser DISTINTO del tick para que la prueba diga algo.

const WARMUP := 40
const FRAMES := 400
const MAX_JITTER := 0.03   ## desvío tolerado de un paso respecto del promedio de sus vecinos (fracción)

var _a: Aircraft
var _frame := 0
var _raw: PackedVector3Array = []
var _view: PackedVector3Array = []


func _ready() -> void:
	var tuning: FlightTuning = load("res://data/flight_tuning.tres") as FlightTuning
	var sc := FlightScenarios.find(&"nivelado")
	_a = Aircraft.new()
	_a.tuning = tuning
	var pilot := ScenarioController.new()
	pilot.scenario = sc
	pilot.aircraft = _a
	pilot.tuning = tuning
	_a.controller = pilot
	_a.add_child(pilot)
	add_child(_a)
	_a.reset_state(Vector3(0.0, 2000.0 / tuning.meters_per_unit, 0.0), sc.initial_basis(), sc.speed, sc.throttle, 1.0)


func _process(_delta: float) -> void:
	_frame += 1
	if _frame <= WARMUP:
		return
	_raw.append(_a.position)
	_view.append(_a.view_transform().origin)
	if _raw.size() < FRAMES:
		return
	var raw_j := _jitter(_raw)
	var view_j := _jitter(_view)
	print("SUAVIDAD · tick %d Hz · interpolación %s" % [Engine.physics_ticks_per_second,
		"ON" if get_tree().physics_interpolation else "OFF"])
	print("  pose cruda (último tick):   irregularidad máx %5.1f %%" % (raw_j * 100.0))
	print("  pose de presentación:       irregularidad máx %5.1f %%" % (view_j * 100.0))
	var ok := view_j <= MAX_JITTER
	if raw_j <= MAX_JITTER:
		print("  (la pose cruda también salió pareja: el refresco coincide con el tick; corré con --fixed-fps 144)")
	print("RESULTADO: %s" % ("OK" if ok else "FALLA: la pose de presentación avanza a saltos"))
	set_process(false)
	get_tree().quit(0 if ok else 1)


## Irregularidad del avance por frame: cuánto se aparta cada paso del promedio de sus dos vecinos.
func _jitter(pts: PackedVector3Array) -> float:
	var steps := PackedFloat64Array()
	for i: int in range(1, pts.size()):
		steps.append(pts[i].distance_to(pts[i - 1]))
	var mean := 0.0
	for d: float in steps:
		mean += d
	mean /= float(steps.size())
	var worst := 0.0
	for i: int in range(1, steps.size() - 1):
		worst = maxf(worst, absf(steps[i] - 0.5 * (steps[i - 1] + steps[i + 1])))
	return worst / maxf(mean, 0.000001)
