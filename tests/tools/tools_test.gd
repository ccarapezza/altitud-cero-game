extends Node
## PRUEBAS DE LAS HERRAMIENTAS DE DESARROLLO: el autoload `Tuning` (cambiar, comparar, revertir, guardar,
## recargar desde disco) y el autoload `Debug` (pausa, +1 tick, cámara lenta exacta, escenarios, ayudas).
## Trabaja sobre una COPIA del tuning en user:// — nunca toca data/*.tres.
##
##   godot --headless --path . res://tests/ToolsTest.tscn

const COPY := "user://tools_test_combat.tres"
const COPY_FLIGHT := "user://tools_test_flight.tres"

var _fails := 0
var _plane: Aircraft
var _last_delta := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # esta prueba pausa el árbol y tiene que seguir corriendo
	_run()


func _physics_process(delta: float) -> void:
	_last_delta = delta


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("  %s  %s" % ["OK   " if ok else "FALLA", what])


func _ticks(n: int) -> void:
	for i: int in range(n):
		await get_tree().physics_frame


func _run() -> void:
	print("HERRAMIENTAS · Tuning")
	await _test_tuning()
	print("HERRAMIENTAS · Debug")
	await _test_debug()
	print("HERRAMIENTAS · Panel (mouse y teclas inyectados en el viewport)")
	await _test_panel()
	print("RESULTADO: %s" % ("OK" if _fails == 0 else "%d FALLA(S)" % _fails))
	get_tree().paused = false
	get_tree().quit(1 if _fails > 0 else 0)


# ─────────────────────────────────────────────────────────────────────────────
func _test_tuning() -> void:
	ResourceSaver.save(CombatTuning.new(), COPY)
	var res := Tuning.add(&"test", "Prueba", COPY) as CombatTuning
	_check(res != null, "registra un Resource y devuelve el objeto vivo")
	var props := Tuning.properties(&"test")
	var range_prop := Tuning.property(&"test", &"firma_umbral")
	_check(props.size() == 23, "descubre los 23 tunables de CombatTuning por reflexión (encontró %d)" % props.size())
	_check(range_prop != null and range_prop.ranged and is_equal_approx(range_prop.max_value, 1.0),
		"lee el rango de @export_range")
	_check(range_prop != null and range_prop.group == "Firma / detección" and range_prop.doc != "",
		"lee el grupo y el comentario ## del script")

	var notified := [0]
	res.changed.connect(func() -> void: notified[0] += 1)
	Tuning.set_value(&"test", &"aa_range", 140.0)
	_check(is_equal_approx(res.aa_range, 140.0) and notified[0] == 1, "set_value cambia el Resource vivo y emite `changed`")
	_check(Tuning.is_modified(&"test", &"aa_range") and Tuning.modified_count(&"test") == 1, "marca qué se tocó")
	Tuning.set_value(&"test", &"bomb_stock", 6.7)
	_check(res.bomb_stock == 7 and typeof(Tuning.get_value(&"test", &"bomb_stock")) == TYPE_INT, "respeta el tipo (int sigue int)")

	Tuning.set_comparing(true)
	_check(is_equal_approx(res.aa_range, 90.0) and res.bomb_stock == 4, "comparar: el juego usa el original")
	_check(Tuning.modified_count(&"test") == 2, "comparar: sigue mostrando tus 2 cambios")
	Tuning.set_value(&"test", &"aa_range", 10.0)
	_check(is_equal_approx(res.aa_range, 90.0), "comparar: no deja editar")
	Tuning.set_comparing(false)
	_check(is_equal_approx(res.aa_range, 140.0) and res.bomb_stock == 7, "dejar de comparar: vuelven tus cambios")

	Tuning.revert(&"test", &"bomb_stock")
	_check(res.bomb_stock == 4 and Tuning.modified_count(&"test") == 1, "revertir una propiedad")

	_check(Tuning.save(&"test") == OK, "guardar")
	var on_disk := ResourceLoader.load(COPY, "", ResourceLoader.CACHE_MODE_IGNORE) as CombatTuning
	_check(on_disk != null and is_equal_approx(on_disk.aa_range, 140.0), "lo guardado está en el archivo")
	_check(Tuning.modified_count(&"test") == 0, "lo guardado pasa a ser el original")

	# La fecha que observa Tuning tiene resolución de un segundo. Esperar un
	# cambio real en disco, independientemente de cuánto avance el reloj del juego.
	var saved_time := FileAccess.get_modified_time(COPY)
	var outside := CombatTuning.new()
	outside.aa_range = 55.0
	var deadline := Time.get_ticks_msec() + 3000
	while FileAccess.get_modified_time(COPY) == saved_time and Time.get_ticks_msec() < deadline:
		await get_tree().create_timer(.15, true, false, true).timeout
		if ResourceSaver.save(outside, COPY) != OK:
			break
	_check(FileAccess.get_modified_time(COPY) != saved_time, "la edición externa modifica la fecha del archivo")
	deadline = Time.get_ticks_msec() + 2000
	while not is_equal_approx(res.aa_range, 55.0) and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	_check(is_equal_approx(res.aa_range, 55.0), "recarga solo cuando el archivo cambia en disco")
	_check(Tuning.modified_count(&"test") == 0, "tras recargar, sin cambios pendientes")
	Tuning.remove(&"test")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(COPY))


# ─────────────────────────────────────────────────────────────────────────────
func _test_debug() -> void:
	var tuning: FlightTuning = load("res://data/flight_tuning.tres") as FlightTuning
	tuning = tuning.duplicate() as FlightTuning
	_plane = Aircraft.new()
	_plane.tuning = tuning
	_plane.add_to_group(&"player")
	_plane.process_mode = Node.PROCESS_MODE_PAUSABLE   # (esta prueba es ALWAYS; el avión no tiene que heredarlo)
	add_child(_plane)
	var tick: int = Engine.physics_ticks_per_second
	var dt := 1.0 / float(tick)
	await _ticks(5)
	_check(Debug.subject() == _plane, "encuentra al avión por el grupo \"player\"")
	_check(Debug.telemetry.samples >= 4, "la telemetría toma una muestra por tick")

	# Pausa y +1 tick
	Debug.set_paused(true)
	var x0 := _plane.position.x
	await _ticks(6)
	_check(is_equal_approx(_plane.position.x, x0), "pausa: la simulación no avanza")
	Debug.step_tick()
	await _ticks(6)
	var moved := _plane.position.x - x0
	_check(get_tree().paused and absf(moved - _plane.velocity.x * dt) < 0.01,
		"+1 tick: avanza exactamente un tick (%.3f u) y vuelve a pausar" % moved)
	Debug.set_paused(false)

	# Cámara lenta exacta
	Debug.set_speed(0.25)
	await _ticks(3)
	_check(Engine.physics_ticks_per_second == roundi(float(tick) * 0.25) and is_equal_approx(_last_delta, dt),
		"cámara lenta ×0.25: %d ticks/s y el dt de cada tick sigue siendo 1/%d" % [Engine.physics_ticks_per_second, tick])
	Debug.set_speed(1.0)
	await _ticks(2)
	_check(Engine.physics_ticks_per_second == tick and is_equal_approx(Engine.time_scale, 1.0), "vuelve a velocidad normal")

	# Escenarios
	var sc := FlightScenarios.find(&"perdida")
	Debug.goto_scenario(sc, true)
	_check(absf(_plane.altitude_m() - sc.alt_m) < 1.0 and _plane.controller is ScenarioController,
		"escenario con guion: lleva al avión a la condición inicial y toma los mandos")
	await _ticks(4)
	_check(_plane.intent.pitch > 0.5, "el guion mueve la palanca")
	Debug.stop_script()
	_check(_plane.controller == null and is_zero_approx(_plane.intent.pitch), "al terminar devuelve el control y suelta los mandos")

	# Ayudas
	Debug.infinite_fuel = true
	Debug.no_damage = true
	_plane.fuel = 0.3
	_plane.hp = 1
	await _ticks(2)
	_check(is_equal_approx(_plane.fuel, 1.0) and _plane.hp == _plane.max_hp, "combustible infinito y sin daño")
	Debug.infinite_fuel = false
	Debug.no_damage = false

	# El avión rederiva el planeo cuando cambia el tuning (lo que hace el panel al mover un slider).
	var before := _plane._glide_drag_mult
	tuning.glide_ratio *= 2.0
	tuning.emit_changed()
	_check(not is_equal_approx(_plane._glide_drag_mult, before), "el avión rederiva el planeo al cambiar el tuning")
	_plane.queue_free()


# ─────────────────────────────────────────────────────────────────────────────
func _test_panel() -> void:
	ResourceSaver.save(FlightTuning.new(), COPY_FLIGHT)
	var res := Tuning.add(&"gui", "GUI", COPY_FLIGHT) as FlightTuning

	_key(KEY_F1)
	await _frames(3)
	_check(Debug.is_panel_visible(), "F1 abre el panel")
	Debug.set_panel_visible(true, &"gui")
	await _frames(3)
	var gravity := _row(&"gravity")
	var auto_level := _row(&"auto_level")
	_check(gravity != null and auto_level != null and gravity.is_visible_in_tree(),
		"el panel arma una fila por tunable del conjunto nuevo")
	if gravity == null or auto_level == null:
		return
	var g0 := res.gravity

	_click(gravity, gravity._zone_rect(DebugTuningRow.Zone.PLUS).get_center())
	_check(res.gravity > g0 and gravity.is_modified(), "clic en + sube un paso (%.2f → %.2f)" % [g0, res.gravity])
	_click(gravity, gravity._zone_rect(DebugTuningRow.Zone.MINUS).get_center())
	_check(is_equal_approx(res.gravity, g0) and not gravity.is_modified(), "clic en − lo baja")

	var track := gravity._track()
	var y := gravity.size.y * 0.5
	_click(gravity, Vector2(lerpf(track.x, track.y, 0.75), y))
	var at_75 := lerpf(gravity._lo, gravity._hi, 0.75)
	_check(absf(res.gravity - at_75) <= gravity._step, "clic en la barra al 75%% → %.2f (esperado ~%.2f)" % [res.gravity, at_75])

	_mouse(gravity, Vector2(lerpf(track.x, track.y, 0.2), y), true)
	_move(gravity, Vector2(lerpf(track.x, track.y, 0.5), y))
	_mouse(gravity, Vector2(lerpf(track.x, track.y, 0.5), y), false)
	var at_50 := lerpf(gravity._lo, gravity._hi, 0.5)
	_check(absf(res.gravity - at_50) <= gravity._step, "arrastrar la barra al 50%% → %.2f (esperado ~%.2f)" % [res.gravity, at_50])
	_move(gravity, Vector2(lerpf(track.x, track.y, 0.9), y))
	_check(absf(res.gravity - at_50) <= gravity._step, "al soltar, mover el mouse ya no cambia nada")

	await _frames(1)
	_click(gravity, gravity._zone_rect(DebugTuningRow.Zone.RESET).get_center())
	_check(is_equal_approx(res.gravity, g0), "clic en ↺ vuelve al valor del archivo")

	var was := res.auto_level
	_click(auto_level, auto_level._zone_rect(DebugTuningRow.Zone.SWITCH).get_center())
	_check(res.auto_level != was, "clic en el interruptor cambia un bool")

	_key(KEY_F3)
	_check(Tuning.is_comparing() and res.auto_level == was, "F3 pasa al original")
	_click(gravity, gravity._zone_rect(DebugTuningRow.Zone.PLUS).get_center())
	_check(is_equal_approx(res.gravity, g0), "mirando el original, el panel no edita")
	_key(KEY_F3)
	_check(not Tuning.is_comparing() and res.auto_level != was, "F3 de nuevo: vuelven tus cambios")

	_key(KEY_F4)
	_check(get_tree().paused, "F4 pausa")
	_key(KEY_F4)
	_check(not get_tree().paused, "F4 de nuevo reanuda")
	_key(KEY_F2)
	await _frames(2)
	_check(Debug.is_telemetry_visible(), "F2 abre la telemetría")
	_key(KEY_F2)
	_key(KEY_F1)
	_check(not Debug.is_panel_visible() and not Debug.is_telemetry_visible(), "F1 / F2 cierran")
	Tuning.remove(&"gui")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(COPY_FLIGHT))


func _frames(n: int) -> void:
	for i: int in range(n):
		await get_tree().process_frame


func _row(prop: StringName) -> DebugTuningRow:
	for node: Node in Debug.find_children("*", "", true, false):
		var row := node as DebugTuningRow
		if row != null and row.key == &"gui" and row.prop.name == prop:
			return row
	return null


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	get_viewport().push_input(ev)


func _mouse(row: DebugTuningRow, local: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = row.get_global_rect().position + local
	ev.global_position = ev.position
	get_viewport().push_input(ev, true)


func _move(row: DebugTuningRow, local: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = row.get_global_rect().position + local
	ev.global_position = ev.position
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input(ev, true)


func _click(row: DebugTuningRow, local: Vector2) -> void:
	_mouse(row, local, true)
	_mouse(row, local, false)
