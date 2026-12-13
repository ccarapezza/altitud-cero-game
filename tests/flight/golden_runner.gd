extends Node
## TRAZAS DORADAS DEL VUELO (docs/arquitectura.html §11).
##
## Vuela cada escenario de `FlightScenarios` con mandos guionados, a paso fijo, y compara la serie temporal
## contra la grabada en `tests/golden/`. Protege la MATEMÁTICA del vuelo frente a refactors: usa una copia
## congelada del tuning (`flight_tuning.golden.json`, con TODOS los valores explícitos), así que ni tunear
## `data/flight_tuning.tres` ni cambiar un default del script la rompen.
##
##   Chequear:  godot --headless --fixed-fps 120 --path . res://tests/GoldenRunner.tscn     (o tools/check.sh)
##   Regrabar:  godot --headless --path . res://tests/GoldenRunner.tscn -- --record
##              (toma el tuning actual como nueva referencia: hacelo sólo tras un cambio de feel validado)
##
## El chequeo hace DOS pasadas contra las mismas doradas:
##   1. paso manual  — este corredor llama `Aircraft.step(dt)` en un bucle (rápido, sin motor de por medio);
##   2. bucle motor  — los aviones vuelan con el `_physics_process` real de Godot, todos a la vez. Prueba que
##      el juego corriendo hace la misma cuenta que la pasada 1. Sin `--fixed-fps` tarda tiempo real (~30 s).
##
## (`tests/golden/` lleva un `.gdignore`: si no, Godot importa los CSV como tablas de traducción.)
##
## Opciones, después de `--`:  --record · --only=<id> · --no-engine · --hz=<n> · --out=<carpeta absoluta>
## `--hz` y `--out` son para estudiar el efecto del paso de simulación; no tocan las doradas.

const TUNING_LIVE := "res://data/flight_tuning.tres"
const TUNING_GOLDEN := "res://tests/golden/flight_tuning.golden.json"
const GOLDEN_DIR := "res://tests/golden/"
const SAMPLE_HZ := 10
const COLS := "t,x,y,z,vx,vy,vz,fx,fy,fz,ux,uy,uz,speed,aoa,g,thr,fuel,skim,od,spin,veil"
const ABS_TOL := 2e-3
const REL_TOL := 2e-4

var _respawns := 0

## Una corrida de la pasada "bucle motor": el avión lo mueve Godot; este nodo sólo muestrea.
class EngineRun:
	var scenario: FlightScenario
	var aircraft: Aircraft
	var rows: Array[PackedFloat64Array] = []
	var steps := 0
	var done := false

var _runs: Array[EngineRun] = []
var _tick := 0
var _hz := 0
var _failures := 0


func _ready() -> void:
	set_physics_process(false)
	var record := false
	var engine_pass := true
	var only := ""
	var out_dir := ""
	var hz: int = ProjectSettings.get_setting("physics/common/physics_ticks_per_second", 60)
	for arg: String in OS.get_cmdline_user_args():
		if arg == "--record":
			record = true
		elif arg == "--no-engine":
			engine_pass = false
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
		elif arg.begins_with("--hz="):
			hz = int(arg.trim_prefix("--hz="))
		elif arg.begins_with("--out="):
			out_dir = arg.trim_prefix("--out=")

	EventBus.player_respawned.connect(func() -> void: _respawns += 1)
	if out_dir != "":
		_dump(out_dir, hz, only)
	elif record:
		_record(hz, only)
	else:
		_failures = _check(hz, only)
		if engine_pass and _start_engine_pass(hz, only):
			return   # sigue en _physics_process; sale al terminar
	get_tree().quit(1 if _failures > 0 else 0)


# ─────────────────────────────────────────────────────────────────────────────
# Modos
# ─────────────────────────────────────────────────────────────────────────────
func _record(hz: int, only: String) -> void:
	_freeze_tuning(load(TUNING_LIVE) as FlightTuning)
	var frozen := _load_frozen_tuning()
	print("GRABANDO trazas doradas · %d Hz · tuning congelado desde %s" % [hz, TUNING_LIVE])
	for sc: FlightScenario in FlightScenarios.all():
		if only != "" and String(sc.id) != only:
			continue
		var rows := _trace(sc, frozen, hz)
		_write_csv(GOLDEN_DIR + String(sc.id) + ".csv", rows, hz)
		print("  grabada  %-22s %s" % [sc.id, _summary(rows, frozen)])


func _check(hz: int, only: String) -> int:
	var tuning := _load_frozen_tuning()
	if tuning == null:
		push_error("No hay trazas doradas. Grabalas con: -- --record")
		return 1
	print("TRAZAS DORADAS · %d Hz · paso manual" % hz)
	var failures := 0
	for sc: FlightScenario in FlightScenarios.all():
		if only != "" and String(sc.id) != only:
			continue
		var path := GOLDEN_DIR + String(sc.id) + ".csv"
		if not FileAccess.file_exists(path):
			print("  FALTA    %-22s sin traza grabada (corré con -- --record)" % sc.id)
			failures += 1
			continue
		var want := _read_csv(path, hz)
		var got := _trace(sc, tuning, hz)
		var verdict := _compare(want, got)
		if verdict.begins_with("OK"):
			print("  OK       %-22s %s" % [sc.id, verdict.trim_prefix("OK ")])
		else:
			failures += 1
			print("  FALLA    %-22s %s" % [sc.id, verdict])
			print("           protege: %s" % sc.protects)
	print("  → %s" % ("todas coinciden" if failures == 0 else "%d escenario(s) cambiaron" % failures))
	return failures


# ─────────────────────────────────────────────────────────────────────────────
# Pasada 2: el bucle real del motor
# ─────────────────────────────────────────────────────────────────────────────
func _start_engine_pass(hz: int, only: String) -> bool:
	if hz != Engine.physics_ticks_per_second:
		print("BUCLE MOTOR: omitido (--hz=%d no es el tick del proyecto, %d)" % [hz, Engine.physics_ticks_per_second])
		return false
	var tuning := _load_frozen_tuning()
	if tuning == null:
		return false
	_hz = hz
	for sc: FlightScenario in FlightScenarios.all():
		if only != "" and String(sc.id) != only:
			continue
		if not FileAccess.file_exists(GOLDEN_DIR + String(sc.id) + ".csv"):
			continue
		var run := EngineRun.new()
		run.scenario = sc
		run.aircraft = _spawn(sc, tuning, true)
		run.steps = roundi(sc.duration * float(hz))
		run.rows.append(_sample(run.aircraft, 0.0))
		_runs.append(run)
	if _runs.is_empty():
		return false
	print("TRAZAS DORADAS · %d Hz · bucle del motor (_physics_process)" % hz)
	process_physics_priority = 1000   # muestrear DESPUÉS de que los aviones hicieron su tick
	set_physics_process(true)
	return true


func _physics_process(_delta: float) -> void:
	_tick += 1
	@warning_ignore("integer_division")
	var every := maxi(1, _hz / SAMPLE_HZ)
	var pending := 0
	for run: EngineRun in _runs:
		if run.done:
			continue
		if _tick % every == 0:
			run.rows.append(_sample(run.aircraft, float(_tick) / float(_hz)))
		if _tick >= run.steps:
			run.done = true
			run.aircraft.set_physics_process(false)
		else:
			pending += 1
	if pending > 0:
		return
	set_physics_process(false)
	var failures := 0
	for run: EngineRun in _runs:
		var want := _read_csv(GOLDEN_DIR + String(run.scenario.id) + ".csv", _hz)
		var verdict := _compare(want, run.rows)
		if verdict.begins_with("OK"):
			print("  OK       %-22s %s" % [run.scenario.id, verdict.trim_prefix("OK ")])
		else:
			failures += 1
			print("  FALLA    %-22s %s" % [run.scenario.id, verdict])
	print("  → %s" % ("todas coinciden" if failures == 0 else "%d escenario(s) difieren del paso manual" % failures))
	_failures += failures
	print("RESULTADO: %s" % ("OK" if _failures == 0 else "%d FALLA(S)" % _failures))
	get_tree().quit(1 if _failures > 0 else 0)


func _dump(out_dir: String, hz: int, only: String) -> void:
	var tuning: FlightTuning = load(TUNING_LIVE) as FlightTuning
	DirAccess.make_dir_recursive_absolute(out_dir)
	for sc: FlightScenario in FlightScenarios.all():
		if only != "" and String(sc.id) != only:
			continue
		var rows := _trace(sc, tuning, hz)
		_write_csv(out_dir.path_join(String(sc.id) + ".csv"), rows, hz)
		print("  %d Hz  %-22s %s" % [hz, sc.id, _summary(rows, tuning)])


# ─────────────────────────────────────────────────────────────────────────────
# Tuning congelado: todos los tunables exportados, explícitos, en JSON
# ─────────────────────────────────────────────────────────────────────────────
func _freeze_tuning(live: FlightTuning) -> void:
	var data := {}
	for p: Dictionary in live.get_property_list():
		var usage: int = p["usage"]
		if usage & PROPERTY_USAGE_SCRIPT_VARIABLE and usage & PROPERTY_USAGE_STORAGE:
			var key: String = p["name"]
			data[key] = live.get(key)
	var f := FileAccess.open(TUNING_GOLDEN, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "\t", true, true) + "\n")
	f.close()


func _load_frozen_tuning() -> FlightTuning:
	if not FileAccess.file_exists(TUNING_GOLDEN):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TUNING_GOLDEN))
	if typeof(parsed) != TYPE_DICTIONARY:
		return null
	var data: Dictionary = parsed
	var t := FlightTuning.new()
	for key: String in data:
		var current: Variant = t.get(key)
		if current == null:
			push_warning("El tuning congelado trae '%s', que ya no existe en FlightTuning" % key)
			continue
		t.set(key, type_convert(data[key], typeof(current)))
	return t


# ─────────────────────────────────────────────────────────────────────────────
# Vuelo de un escenario
# ─────────────────────────────────────────────────────────────────────────────
func _trace(sc: FlightScenario, tuning: FlightTuning, hz: int) -> Array[PackedFloat64Array]:
	_respawns = 0
	var a := _spawn(sc, tuning)
	var dt := 1.0 / float(hz)
	@warning_ignore("integer_division")
	var every := maxi(1, hz / SAMPLE_HZ)
	var steps := roundi(sc.duration * float(hz))
	var rows: Array[PackedFloat64Array] = []
	for i: int in range(steps + 1):
		var t := float(i) * dt
		if i % every == 0:
			rows.append(_sample(a, t))
		if i == steps:
			break
		a.step(dt)
	_despawn(a)
	return rows


func _sample(a: Aircraft, t: float) -> PackedFloat64Array:
	var f := a.orient.x
	var u := a.orient.y
	return PackedFloat64Array([
		t, a.position.x, a.position.y, a.position.z,
		a.velocity.x, a.velocity.y, a.velocity.z,
		f.x, f.y, f.z, u.x, u.y, u.z,
		a.speed, a.aoa_deg(), a.g_load(), a.throttle, a.fuel,
		a.skim_charge(), 1.0 if a.is_overdrive() else 0.0, a.spin_rate(), a.blackout_amount(),
	])


# --- Conductor del avión ---
func _spawn(sc: FlightScenario, tuning: FlightTuning, engine_driven: bool = false) -> Aircraft:
	var a := Aircraft.new()
	a.tuning = tuning
	var pilot := ScenarioController.new()
	pilot.scenario = sc
	pilot.aircraft = a
	pilot.tuning = tuning
	a.controller = pilot
	a.add_child(pilot)
	add_child(a)
	a.set_physics_process(engine_driven)   # false: el tick lo da este corredor, a mano
	a.reset_state(Vector3(0.0, sc.alt_m / tuning.meters_per_unit, 0.0), sc.initial_basis(),
		sc.speed, sc.throttle, sc.fuel)
	return a


func _despawn(a: Aircraft) -> void:
	remove_child(a)
	a.free()


# ─────────────────────────────────────────────────────────────────────────────
# CSV + comparación
# ─────────────────────────────────────────────────────────────────────────────
func _write_csv(path: String, rows: Array[PackedFloat64Array], hz: int) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("No pude escribir %s" % path)
		return
	f.store_line("# altitud-cero · traza dorada · hz=%d" % hz)
	f.store_line(COLS)
	for row: PackedFloat64Array in rows:
		var parts := PackedStringArray()
		for v: float in row:
			parts.append(String.num(v, 6))
		f.store_line(",".join(parts))
	f.close()


func _read_csv(path: String, hz: int) -> Array[PackedFloat64Array]:
	var rows: Array[PackedFloat64Array] = []
	var f := FileAccess.open(path, FileAccess.READ)
	var head := f.get_line()
	if not head.ends_with("hz=%d" % hz):
		push_warning("%s se grabó a otro paso (%s); se compara igual a %d Hz" % [path, head, hz])
	f.get_line()   # nombres de columnas
	while not f.eof_reached():
		var line := f.get_line()
		if line.strip_edges() != "":
			rows.append(line.split_floats(","))
	f.close()
	return rows


## "OK <detalle>" o la descripción de la primera diferencia.
func _compare(want: Array[PackedFloat64Array], got: Array[PackedFloat64Array]) -> String:
	if want.size() != got.size():
		return "cantidad de muestras: esperadas %d, obtenidas %d" % [want.size(), got.size()]
	var names := COLS.split(",")
	var worst := 0.0
	for r: int in range(want.size()):
		var w := want[r]
		var g := got[r]
		for c: int in range(w.size()):
			var d := absf(w[c] - g[c])
			worst = maxf(worst, d)
			if d > ABS_TOL + REL_TOL * absf(w[c]):
				return "primera diferencia en t=%.1fs, columna '%s': esperado %s, obtenido %s" % [
					w[0], names[c], String.num(w[c], 5), String.num(g[c], 5)]
	return "OK %d muestras · desvío máx %s" % [want.size(), String.num(worst, 6)]


func _summary(rows: Array[PackedFloat64Array], tuning: FlightTuning) -> String:
	var mpu := tuning.meters_per_unit
	var alt_min := INF
	var alt_max := -INF
	var g_max := 0.0
	var aoa_max := 0.0
	for row: PackedFloat64Array in rows:
		alt_min = minf(alt_min, row[2] * mpu)
		alt_max = maxf(alt_max, row[2] * mpu)
		g_max = maxf(g_max, absf(row[15]))
		aoa_max = maxf(aoa_max, absf(row[14]))
	var last := rows[rows.size() - 1]
	return "alt %5.0f→%5.0f m (mín %5.0f, máx %5.0f) · vel fin %4.0f km/h · G máx %.1f · AoA máx %4.1f° · respawns %d" % [
		rows[0][2] * mpu, last[2] * mpu, alt_min, alt_max, last[13] * mpu * 3.6, g_max, aoa_max, _respawns]
