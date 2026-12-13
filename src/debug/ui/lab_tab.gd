class_name DebugLabTab
extends ScrollContainer
## Pestaña "Laboratorio" del panel F1: control del tiempo, escenarios de vuelo, ayudas, telemetría y rendimiento.
## Todo lo que hace lo hace a través de `DebugTools` (el autoload `Debug`).

var tools: DebugTools
var _pause: Button
var _speed_buttons: Array[Button] = []
var _fuel: CheckButton
var _damage: CheckButton
var _graphs: CheckButton
var _record: Button
var _record_info: Label
var _perf: Label
var _perf_t := 0.0


func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	focus_mode = Control.FOCUS_NONE
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 6)
	add_child(box)

	# --- Tiempo ---
	box.add_child(DebugTheme.heading("Tiempo"))
	var time_row := HBoxContainer.new()
	box.add_child(time_row)
	_pause = DebugTheme.button("Pausa · F4", "Congela la simulación. El panel sigue vivo: podés tunear en pausa.")
	_pause.toggle_mode = true
	_pause.toggled.connect(func(on: bool) -> void: tools.set_paused(on))
	time_row.add_child(_pause)
	var step := DebugTheme.button("+1 tick · F6", "Avanza exactamente un tick de simulación y vuelve a pausar.")
	step.pressed.connect(func() -> void: tools.step_tick())
	time_row.add_child(step)
	var speed_row := HBoxContainer.new()
	box.add_child(speed_row)
	speed_row.add_child(DebugTheme.label("Velocidad", DebugTheme.DIM, 13))
	for s: float in DebugTools.SPEEDS:
		var b := DebugTheme.button("×%s" % String.num(s, 2))
		b.toggle_mode = true
		b.pressed.connect(func() -> void: tools.set_speed(s))
		speed_row.add_child(b)
		_speed_buttons.append(b)
	box.add_child(_note("La cámara lenta es exacta: los mismos ticks, más espaciados. La física no cambia."))

	# --- Escenarios ---
	box.add_child(DebugTheme.heading("Escenarios de vuelo"))
	for sc: FlightScenario in FlightScenarios.all():
		var row := HBoxContainer.new()
		box.add_child(row)
		var name_label := DebugTheme.label(sc.title, Color.WHITE, 13)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		name_label.mouse_filter = Control.MOUSE_FILTER_PASS
		name_label.tooltip_text = DebugTuningRow._wrap("%s\nProtege: %s" % [sc.id, sc.protects], 62)
		row.add_child(name_label)
		var go := DebugTheme.button("Ir", "Te deja en esa condición inicial. Volás vos.")
		go.pressed.connect(func() -> void: tools.goto_scenario(sc, false))
		row.add_child(go)
		var play := DebugTheme.button("▶ Guion", "Repite la maniobra con los mandos grabados (%d s) y te devuelve el control.\nSiempre igual: sirve para comparar un cambio de tuning." % roundi(sc.duration))
		play.pressed.connect(func() -> void: tools.goto_scenario(sc, true))
		row.add_child(play)
	box.add_child(_note("Son los mismos escenarios que usan las trazas doradas (tests/flight)."))

	# --- Ayudas ---
	box.add_child(DebugTheme.heading("Ayudas"))
	_fuel = DebugTheme.toggle("Combustible infinito")
	_fuel.toggled.connect(func(on: bool) -> void: tools.infinite_fuel = on)
	box.add_child(_fuel)
	_damage = DebugTheme.toggle("Sin daño (HP fijo)", "La AA te sigue disparando, pero no te baja. El mar sí.")
	_damage.toggled.connect(func(on: bool) -> void: tools.no_damage = on)
	box.add_child(_damage)

	# --- Telemetría ---
	box.add_child(DebugTheme.heading("Telemetría"))
	_graphs = DebugTheme.toggle("Gráficos · F2")
	_graphs.toggled.connect(func(on: bool) -> void: tools.set_telemetry_visible(on))
	box.add_child(_graphs)
	_record = DebugTheme.button("● Grabar CSV", "Una fila por tick con todos los canales, en user://telemetry/")
	_record.pressed.connect(func() -> void: tools.toggle_recording())
	box.add_child(_record)
	_record_info = _note("")
	box.add_child(_record_info)

	# --- Rendimiento ---
	box.add_child(DebugTheme.heading("Rendimiento"))
	_perf = DebugTheme.label("", Color.WHITE, 13)
	box.add_child(_perf)


func _note(text: String) -> Label:
	var l := DebugTheme.label(text, DebugTheme.DIM, 12)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	# El estado puede cambiar por teclado (F2/F4) o por línea de comandos: los botones lo reflejan.
	_pause.set_pressed_no_signal(get_tree().paused)
	for i: int in range(_speed_buttons.size()):
		_speed_buttons[i].set_pressed_no_signal(is_equal_approx(DebugTools.SPEEDS[i], tools.speed()))
	_fuel.set_pressed_no_signal(tools.infinite_fuel)
	_damage.set_pressed_no_signal(tools.no_damage)
	_graphs.set_pressed_no_signal(tools.is_telemetry_visible())
	_record.text = "■ Detener grabación" if tools.telemetry.is_recording() else "● Grabar CSV"
	_record_info.text = tools.last_recording()
	_perf_t -= delta / maxf(Engine.time_scale, 0.01)
	if _perf_t <= 0.0:
		_perf_t = 0.25
		_perf.text = tools.perf_text()
