class_name DebugTools
extends CanvasLayer
## Debug (autoload) — herramientas de desarrollo ENCIMA del juego. Sólo existen en builds de debug.
##
##   F1  panel: tuning en vivo (una pestaña por Resource registrado en `Tuning`) + Laboratorio
##   F2  telemetría: gráficos de los últimos segundos de vuelo
##   F3  alterna tus cambios de tuning ↔ el original (A/B)
##   F4  pausa        F6  avanza un tick
##
## El juego NO conoce este nodo: las herramientas encuentran al avión por el grupo "player" y usan su API pública.
## Sacar este autoload de project.godot no rompe nada.
##
## Línea de comandos (después de `--`), para verificar sin manos:
##   --debug-panel[=<pestaña>]   --debug-telemetry   --debug-scenario=<id>   --debug-camera=<chase|cockpit|tactical>
##   --debug-set=<conjunto>.<prop>=<valor>   --debug-speed=<x>   --debug-shot=<png absoluto>   --debug-shot-at=<s>
##   --debug-start=<inicio|picada|rasante|ataque>   --debug-press=<acción de entrada>
## (El `class_name` es sólo para tipar las referencias desde la UI. Se usa siempre como `Debug`.)

const SPEEDS: Array[float] = [0.1, 0.25, 0.5, 1.0]
const HINT_SECONDS := 6.0

var infinite_fuel := false
var no_damage := false
var telemetry: Telemetry

var _panel: DebugPanel
var _graphs: TelemetryView
var _status: Label
var _base_tick := 60
var _speed := 1.0
var _step_ticks := 0
var _script_pilot: ScenarioController
var _script_prev: Controller
var _script_plane: Aircraft
var _script_left := 0.0
var _last_recording := ""
var _shot_path := ""
var _shot_at := 3.0
var _started_ms := 0


func _ready() -> void:
	if not OS.is_debug_build():
		set_process(false)
		set_physics_process(false)
		set_process_input(false)
		return
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS   # las herramientas siguen vivas con el juego en pausa
	process_physics_priority = 1000           # medir DESPUÉS del tick del juego
	_base_tick = Engine.physics_ticks_per_second
	telemetry = Telemetry.new()
	_started_ms = Time.get_ticks_msec()
	_build_status()
	_apply_cli.call_deferred()


# ─────────────────────────────────────────────────────────────────────────────
# A quién miran las herramientas
# ─────────────────────────────────────────────────────────────────────────────
func subject() -> Aircraft:
	return get_tree().get_first_node_in_group(&"player") as Aircraft


## La misión en curso (null si la escena no tiene). Se encuentra por grupo, igual que el avión.
func mission() -> MissionDirector:
	return get_tree().get_first_node_in_group(&"mission") as MissionDirector


## Reinicia el escenario de prueba desde uno de sus puntos de partida (inicio · picada · rasante · ataque):
## flota a flote, armamento completo, y el avión puesto en ese tramo.
func goto_mission_start(id: StringName) -> void:
	var m := mission()
	if m == null:
		return
	stop_script()
	m.goto_start(id)


# ─────────────────────────────────────────────────────────────────────────────
# Teclas
# ─────────────────────────────────────────────────────────────────────────────
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_F1:
			set_panel_visible(not is_panel_visible())
		KEY_F2:
			set_telemetry_visible(not is_telemetry_visible())
		KEY_F3:
			Tuning.set_comparing(not Tuning.is_comparing())
		KEY_F4:
			set_paused(not get_tree().paused)
		KEY_F6:
			step_tick()
		_:
			return
	get_viewport().set_input_as_handled()


# ─────────────────────────────────────────────────────────────────────────────
# Paneles (se construyen la primera vez que se abren)
# ─────────────────────────────────────────────────────────────────────────────
func is_panel_visible() -> bool:
	return _panel != null and _panel.visible


func set_panel_visible(on: bool, tab: StringName = &"") -> void:
	if _panel == null:
		if not on:
			return
		_panel = DebugPanel.new()
		_panel.tools = self
		add_child(_panel)
	_panel.visible = on
	if on and tab != &"":
		_panel.show_tab(tab)


func is_telemetry_visible() -> bool:
	return _graphs != null and _graphs.visible


func set_telemetry_visible(on: bool) -> void:
	if _graphs == null:
		if not on:
			return
		_graphs = TelemetryView.new()
		_graphs.telemetry = telemetry
		_graphs.position = Vector2(10.0, 190.0)
		add_child(_graphs)
		_graphs.size = _graphs.custom_minimum_size
	_graphs.visible = on


# ─────────────────────────────────────────────────────────────────────────────
# Tiempo
# ─────────────────────────────────────────────────────────────────────────────
func set_paused(on: bool) -> void:
	_step_ticks = 0
	get_tree().paused = on


## Avanza exactamente un tick de simulación y vuelve a pausar (si no estaba en pausa, pausa).
func step_tick() -> void:
	if not get_tree().paused:
		get_tree().paused = true
		return
	_step_ticks = 1
	get_tree().paused = false


func speed() -> float:
	return _speed


## Cámara lenta EXACTA: baja el reloj y, en la misma proporción, los ticks por segundo. Cada tick sigue
## simulando el mismo dt, así que la física es idéntica a velocidad normal; sólo pasa más despacio.
func set_speed(s: float) -> void:
	_speed = clampf(s, 0.05, 1.0)
	Engine.time_scale = _speed
	Engine.physics_ticks_per_second = maxi(1, roundi(float(_base_tick) * _speed))


# ─────────────────────────────────────────────────────────────────────────────
# Escenarios
# ─────────────────────────────────────────────────────────────────────────────
## Lleva al avión a la condición inicial del escenario (conserva dónde está en el mapa; cambia altura, rumbo,
## velocidad, acelerador y fuel). Con `play`, además vuela el guion de mandos y después devuelve el control.
func goto_scenario(sc: FlightScenario, play: bool) -> void:
	var a := subject()
	if a == null or sc == null:
		return
	stop_script()
	var pos := Vector3(a.position.x, sc.alt_m / a.tuning.meters_per_unit, a.position.z)
	a.reset_state(pos, sc.initial_basis(), sc.speed, sc.throttle, sc.fuel)
	if not play:
		return
	_script_pilot = ScenarioController.new()
	_script_pilot.scenario = sc
	_script_pilot.aircraft = a
	_script_pilot.tuning = a.tuning
	a.add_child(_script_pilot)
	_script_prev = a.controller
	_script_plane = a
	a.controller = _script_pilot
	_script_left = sc.duration


func stop_script() -> void:
	if _script_pilot == null:
		return
	if is_instance_valid(_script_plane):
		_script_plane.controller = _script_prev
		_script_plane.intent.release()
	if is_instance_valid(_script_pilot):
		_script_pilot.queue_free()
	_script_pilot = null
	_script_prev = null
	_script_plane = null


# ─────────────────────────────────────────────────────────────────────────────
# Telemetría a disco
# ─────────────────────────────────────────────────────────────────────────────
func toggle_recording() -> void:
	if telemetry.is_recording():
		_last_recording = "Guardado: " + telemetry.stop_recording()
		print("Debug: telemetría → %s" % _last_recording)
	else:
		_last_recording = "Grabando: " + telemetry.start_recording()


func last_recording() -> String:
	return _last_recording


# ─────────────────────────────────────────────────────────────────────────────
# Por tick / por frame
# ─────────────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	if get_tree().paused:
		return
	var a := subject()
	if a != null:
		if infinite_fuel:
			a.fuel = 1.0
		if no_damage:
			a.hp = a.max_hp
		telemetry.push(a, delta)
	if _script_pilot != null:
		_script_left -= delta
		if _script_left <= 0.0 or not is_instance_valid(_script_plane):
			stop_script()
	if _step_ticks > 0:
		_step_ticks -= 1
		if _step_ticks == 0:
			get_tree().paused = true


func _process(_delta: float) -> void:
	_status.text = _status_text()
	_status.visible = _status.text != ""
	if _shot_path != "" and float(Time.get_ticks_msec() - _started_ms) / 1000.0 >= _shot_at:
		var path := _shot_path
		_shot_path = ""
		_take_shot(path)


func _status_text() -> String:
	var parts := PackedStringArray()
	if get_tree().paused:
		parts.append("PAUSA  (F4 sigue · F6 +1 tick)")
	if not is_equal_approx(_speed, 1.0):
		parts.append("×%s" % String.num(_speed, 2))
	if Tuning.is_comparing():
		parts.append("TUNING ORIGINAL  (F3 vuelve a lo tuyo)")
	if _script_pilot != null:
		parts.append("GUION %s · %.1f s" % [_script_pilot.scenario.id, maxf(_script_left, 0.0)])
	if infinite_fuel:
		parts.append("FUEL ∞")
	if no_damage:
		parts.append("SIN DAÑO")
	if telemetry.is_recording():
		parts.append("● REC")
	if parts.is_empty() and float(Time.get_ticks_msec() - _started_ms) / 1000.0 < HINT_SECONDS \
			and subject() != null and not subject().jet and mission() != null:
		return "DEV · F1 panel · F2 telemetría · F4 pausa"
	return "   ·   ".join(parts)


func _build_status() -> void:
	_status = Label.new()
	_status.anchor_right = 1.0
	_status.offset_top = 46.0   # debajo del rótulo de acto del HUD
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.add_theme_font_size_override(&"font_size", 16)
	_status.add_theme_color_override(&"font_color", DebugTheme.MODIFIED)
	_status.add_theme_color_override(&"font_outline_color", Color(0, 0, 0, 0.85))
	_status.add_theme_constant_override(&"outline_size", 5)
	add_child(_status)


func perf_text() -> String:
	return "%d fps · frame %.1f ms\nsimulación %.2f ms por frame · tick %d Hz\n%d draw calls · %d nodos" % [
		roundi(Performance.get_monitor(Performance.TIME_FPS)),
		1000.0 / maxf(Performance.get_monitor(Performance.TIME_FPS), 1.0),
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0,
		Engine.physics_ticks_per_second,
		roundi(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)),
		roundi(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
	]


# ─────────────────────────────────────────────────────────────────────────────
# Línea de comandos
# ─────────────────────────────────────────────────────────────────────────────
func _apply_cli() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		return
	await get_tree().process_frame   # que la escena principal ya haya armado todo
	await get_tree().process_frame
	for arg: String in args:
		if arg == "--debug-panel":
			set_panel_visible(true)
		elif arg.begins_with("--debug-panel="):
			set_panel_visible(true, StringName(arg.get_slice("=", 1)))
		elif arg == "--debug-telemetry":
			set_telemetry_visible(true)
		elif arg.begins_with("--debug-scenario="):
			goto_scenario(FlightScenarios.find(StringName(arg.get_slice("=", 1))), true)
		elif arg.begins_with("--debug-camera="):
			var cam := get_viewport().get_camera_3d() as FlightCamera
			var modes: Dictionary[String, FlightCamera.Mode] = {
				"chase": FlightCamera.Mode.CHASE, "cockpit": FlightCamera.Mode.COCKPIT, "tactical": FlightCamera.Mode.TACTICAL}
			var mode_name := arg.get_slice("=", 1)
			if cam != null and modes.has(mode_name):
				cam.set_mode(modes[mode_name])
		elif arg.begins_with("--debug-set="):
			var target := arg.get_slice("=", 1)          # conjunto.prop
			Tuning.set_value(StringName(target.get_slice(".", 0)), StringName(target.get_slice(".", 1)),
				str_to_var(arg.get_slice("=", 2)))
		elif arg.begins_with("--debug-speed="):
			set_speed(arg.get_slice("=", 1).to_float())
		elif arg.begins_with("--debug-start="):
			goto_mission_start(StringName(arg.get_slice("=", 1)))
		elif arg.begins_with("--debug-press="):
			var press := InputEventAction.new()
			press.action = StringName(arg.get_slice("=", 1))
			press.pressed = true
			Input.parse_input_event(press)
		elif arg.begins_with("--debug-shot="):
			_shot_path = arg.get_slice("=", 1)
		elif arg.begins_with("--debug-shot-at="):
			_shot_at = arg.get_slice("=", 1).to_float()


func _take_shot(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("Debug: captura %s → %s" % ["OK" if err == OK else "FALLÓ (%d)" % err, path])
	print("Debug: " + perf_text().replace("\n", " · "))
	get_tree().quit()
