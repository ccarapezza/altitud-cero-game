class_name DebugLabTab
extends ScrollContainer
## Pestaña "Laboratorio" del panel F1: control del tiempo, puntos de partida de la misión, escenarios de vuelo,
## ayudas, telemetría y rendimiento.
## Todo lo que hace lo hace a través de `DebugTools` (el autoload `Debug`).

var tools: DebugTools
var _pause: Button
var _speed_buttons: Array[Button] = []
var _fuel: CheckButton
var _damage: CheckButton
var _graphs: CheckButton
var _record: Button
var _record_info: Label
var _restart_hint: Label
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

	# --- Misión de prueba: saltar a un tramo ---
	var mission := tools.mission()
	if mission != null:
		box.add_child(DebugTheme.heading("Misión de prueba"))
		var plane := tools.subject()
		var km_per_unit: float = (plane.tuning.meters_per_unit if plane != null else 4.0) / 1000.0
		for sp: MissionDirector.StartPoint in mission.start_points():
			var mrow := HBoxContainer.new()
			box.add_child(mrow)
			var mlabel := DebugTheme.label(sp.title, Color.WHITE, 13)
			mlabel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			mlabel.clip_text = true
			mlabel.mouse_filter = Control.MOUSE_FILTER_PASS
			mlabel.tooltip_text = DebugTuningRow._wrap(sp.note, 62)
			mrow.add_child(mlabel)
			var where := DebugTheme.label("%.0f m · a %.1f km" % [sp.alt_m, sp.dist * km_per_unit], DebugTheme.DIM, 12)
			mrow.add_child(where)
			var mgo := DebugTheme.button("Ir", "Reinicia el intento desde acá: flota a flote y armamento completo.")
			var start_id: StringName = sp.id
			mgo.pressed.connect(func() -> void: tools.goto_mission_start(start_id))
			mrow.add_child(mgo)
		_restart_hint = _note("")
		box.add_child(_restart_hint)
		Bindings.changed.connect(_refresh_restart)
		_refresh_restart()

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


func _refresh_restart() -> void:
	var key := ControlGlyphs.caption(Bindings.primary(&"restart_mission",Bindings.use_pad))
	_restart_hint.text = "En Misión podés ajustar distancias y alturas. Pulsá %s para reiniciar el intento completo." % key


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
