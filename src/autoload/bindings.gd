extends Node
## Un solo mapa para el piloto, las escenas y sus indicaciones. La primera
## entrada de cada dispositivo es editable. Se conservan las teclas auxiliares.
signal changed
signal pad_lost

const CONFIG := "user://controles.cfg"
const GROUPS := ["Vuelo", "Misión", "Polígono", "Escenas","Pista","Radar","Cursor"]
const RUDDER := [&"yaw_left",&"yaw_right"]
const FLIGHT := [&"pitch_up",&"pitch_down",&"roll_left",&"roll_right",&"yaw_left",&"yaw_right",&"throttle_up",&"throttle_down",
	&"toggle_camera",&"toggle_help",&"pause_flight"]
const MISSION := [&"observe_contact",&"campaign_bomb",&"campaign_cannon",&"reply_first",&"reply_second",&"finish_practice"]
const RANGE := [&"fire_cannon",&"drop_bomb",&"cycle_lock",&"launch_exocet",&"toggle_emcon",&"restart_mission"]
const SCENES := [&"switch_presentation",&"film_pause",&"film_skip"]
const FIELD := [&"gear",&"flaps_more",&"flaps_less",&"brake"]
const SEARCH := [&"radar_emit",&"radar_prev",&"radar_next",&"radar_up",&"radar_down",&"designate",&"erase_echo",&"section_call",&"missile_order"]
const CURSOR := [&"scope_zoom",&"cursor_left",&"cursor_right",&"cursor_up",&"cursor_down",&"go_home"]
const ACTIONS := [FLIGHT,MISSION,RANGE,SCENES,FIELD,SEARCH,CURSOR]
# Orden de las acciones de campaña nuevas. Los semiejes usan el mismo
# formato que el archivo de preferencias. La cruceta cambia según la fase.
const NAVAL_DEFAULTS := [
	[KEY_G,102],[KEY_F,112],[KEY_V,111],[KEY_SPACE,100],
	[KEY_R,102],[KEY_U,113],[KEY_O,114],[KEY_P,111],[KEY_N,112],
	[KEY_SPACE,100],[KEY_Z,101],[KEY_M,109],[KEY_B,110],
	[KEY_TAB,108],[KEY_J,-3],[KEY_L,3],[KEY_I,-4],[KEY_K,4],[KEY_T,107],
	[KEY_COMMA,-3],[KEY_PERIOD,3]]

# Los controladores leen estas acciones en cada tick y admiten gatillos.
# Las que abren pantallas o cambian la cámara requieren un botón discreto.
const AXIS_ACTIONS := [&"cursor_up",&"cursor_down",&"cursor_right",&"cursor_left",&"brake",&"pitch_up",&"pitch_down",&"roll_left",&"roll_right",&"yaw_left",&"yaw_right",&"throttle_up",&"throttle_down",
	&"observe_contact",&"campaign_cannon",&"campaign_bomb",&"fire_cannon",&"drop_bomb",&"cycle_lock",&"launch_exocet",&"toggle_emcon"]
const NAMES := {
	&"gear":"Subir / bajar tren", &"flaps_more":"Extender flaps", &"flaps_less":"Recoger flaps", &"brake":"Frenar",
	&"radar_emit":"Radar · emitir / espera", &"radar_prev":"Selector anterior", &"radar_next":"Selector siguiente",
	&"radar_up":"Aumentar ajuste", &"radar_down":"Reducir ajuste", &"designate":"Designar eco", &"erase_echo":"Borrar designación",
	&"section_call":"Señal al Dos", &"missile_order":"Orden de lanzamiento", &"scope_zoom":"Ampliar instrumento",
	&"cursor_left":"Cursor izquierda", &"cursor_right":"Cursor derecha", &"cursor_up":"Cursor arriba", &"cursor_down":"Cursor abajo", &"go_home":"Emprender regreso",
	&"pitch_up":"Bajar el morro", &"pitch_down":"Subir el morro",
	&"roll_left":"Inclinar a izquierda", &"roll_right":"Inclinar a derecha",
	&"yaw_left":"Timón a izquierda", &"yaw_right":"Timón a derecha",
	&"throttle_up":"Aumentar gas", &"throttle_down":"Reducir gas",
	&"toggle_camera":"Cambiar cámara", &"toggle_help":"Ayuda", &"pause_flight":"Pausa de misión",
	&"observe_contact":"Observar / seguir carga", &"campaign_bomb":"Soltar bombas",
	&"campaign_cannon":"Ráfaga de cañón", &"reply_first":"Radio · Sin confirmar",
	&"reply_second":"Radio · Esperar / mercante", &"finish_practice":"Cerrar práctica de armas",
	&"fire_cannon":"Disparar cañón", &"drop_bomb":"Soltar bomba", &"cycle_lock":"Fijar blanco",
	&"launch_exocet":"Lanzar Exocet", &"toggle_emcon":"Cambiar EMCON", &"restart_mission":"Reiniciar intento",
	&"switch_presentation":"Cambiar lámina / retratos", &"film_pause":"Pausar / seguir", &"film_skip":"Omitir escena"
}

var use_pad := false
var playstation := false
var config_path := CONFIG
var _pad_id := -1
var _deflected := {}
var _defaults := {}
var _events := {}

func _ready() -> void:
	# La interfaz nativa incluye las flechas y la cruceta. Algunas plataformas
	# sólo asignan teclado a aceptar y cancelar.
	for action in [&"ui_accept",&"ui_cancel",&"ui_up",&"ui_down",&"ui_left",&"ui_right"]:
		var events := InputMap.action_get_events(action)
		if action in [&"ui_accept",&"ui_cancel"] and not events.any(func(e): return e is InputEventJoypadButton):
			var button := InputEventJoypadButton.new()
			button.device = -1
			button.button_index = JOY_BUTTON_A if action == &"ui_accept" else JOY_BUTTON_B
			InputMap.action_add_event(action,button)
		_events[action] = InputMap.action_get_events(action)
	var extra := FIELD+SEARCH+CURSOR+RUDDER
	for i in extra.size():
		var id: StringName = extra[i]
		if not InputMap.has_action(id):
			InputMap.add_action(id,.22)
			InputMap.action_add_event(id,_decode(NAVAL_DEFAULTS[i][0],false))
			InputMap.action_add_event(id,_decode(NAVAL_DEFAULTS[i][1],true))
	for action: StringName in NAMES:
		_defaults[action] = InputMap.action_get_events(action)
	if OS.get_environment("ALTITUD_DEFAULT_CONTROLS") == "1":
		_restore_defaults()
	else:
		reload_bindings()
	Input.joy_connection_changed.connect(_connection)
	var devices := Input.get_connected_joypads()
	if not devices.is_empty():
		_select(devices[0])

func _connection(device: int, connected: bool) -> void:
	if connected:
		_select(device)
	elif device == _pad_id:
		if use_pad:
			pad_lost.emit()
		_deflected.clear()
		_pad_id = -1
		playstation = false
		use_pad = false
		for id in Input.get_connected_joypads():
			if id != device:
				_select(id)
				return
		changed.emit()

func _is_playstation(model: String, info: Dictionary) -> bool:
	# Godot puede entregar el identificador USB como entero o texto decimal.
	var vendor := str(info.get("vendor_id","")).strip_edges().to_lower()
	if vendor in [str(0x054c),"054c","0x054c"]:
		return true
	var label := model.to_lower()

	return ["playstation","dualshock","dualsense","ps4","ps5"].any(func(s): return s in label)

func _select(device: int) -> void:
	if device >= 0 and device != _pad_id:
		_pad_id = device
		var info := Input.get_joy_info(device) if device in Input.get_connected_joypads() else {}
		playstation = _is_playstation(Input.get_joy_name(device),info)
	elif use_pad == (device >= 0):
		return
	use_pad = device >= 0
	changed.emit()

func _input(event: InputEvent) -> void:
	observe(event)

## La campaña también llama a observe antes de consumir un evento de interfaz.
func observe(event: InputEvent) -> void:
	if event is InputEventJoypadMotion:
		var id := Vector2i(event.device,event.axis)
		if absf(event.axis_value) < .22:
			_deflected.erase(id)
		elif absf(event.axis_value) > .38 and _deflected.get(id,0) != signf(event.axis_value):
			_deflected[id] = signf(event.axis_value)
			_select(event.device)
	elif event.is_pressed() and not event.is_echo():
		if event is InputEventJoypadButton:
			_select(event.device)
		elif event is InputEventKey or event is InputEventMouseButton:
			_select(-1)

func primary(action: StringName, pad: bool) -> InputEvent:
	for event: InputEvent in _events[action]:
		if pad != (event is InputEventKey):
			return event
	return null

func _default(action: StringName, pad: bool) -> InputEvent:
	for event: InputEvent in _defaults[action]:
		if pad != (event is InputEventKey):
			return event
	return null

func title(action: StringName, inverted: bool) -> String:
	if inverted and action in [&"pitch_up",&"pitch_down"]:
		return NAMES[&"pitch_down" if action == &"pitch_up" else &"pitch_up"]
	return NAMES[action]

func key_code(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode else event.keycode

func _same(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		return key_code(a) == key_code(b)
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return a is InputEventJoypadButton and b is InputEventJoypadButton and a.button_index == b.button_index

func _overlap(a: StringName, b: StringName) -> bool:
	if a in SCENES or b in SCENES:
		return a in SCENES and b in SCENES
	# El cursor del radar tiene prioridad sobre el timón en CampaignController.
	if (a in RUDDER and b in CURSOR) or (a in CURSOR and b in RUDDER):
		return false
	if a in FIELD+SEARCH+CURSOR or b in FIELD+SEARCH+CURSOR:
		if a in MISSION+RANGE or b in MISSION+RANGE:
			return false
		return not ((a in FIELD and b in SEARCH) or (a in SEARCH and b in FIELD))
	if a in RANGE or b in RANGE:
		return not (a in MISSION or b in MISSION or &"pause_flight" in [a,b])
	if &"finish_practice" in [a,b]:
		return not (a in [&"reply_first",&"reply_second"] or b in [&"reply_first",&"reply_second"])
	return true

func conflict(action: StringName, proposed: InputEvent) -> StringName:
	for other: StringName in NAMES:
		if other != action and _overlap(action,other):
			for event: InputEvent in _events[other]:
				if _same(event,proposed):
					return other
	return &""

func restriction(action: StringName, event: InputEvent) -> String:
	if event is InputEventJoypadMotion:
		if action not in AXIS_ACTIONS:
			return "Para esta acción usá una tecla o un botón."
		if event.axis < 0 or event.axis >= JOY_AXIS_MAX or is_zero_approx(event.axis_value):
			return "Eje desconocido."
	elif event is InputEventKey:
		var code := key_code(event)
		if code in [KEY_NONE,KEY_UNKNOWN,KEY_F1,KEY_F2,KEY_F3,KEY_F4,KEY_F6] or (code == KEY_ESCAPE and action != &"pause_flight"):
			return "Tecla reservada. Elegí otra."
	elif not event is InputEventJoypadButton or event.button_index < 0 or event.button_index >= JOY_BUTTON_MAX or event.button_index == JOY_BUTTON_GUIDE:
		return "Botón no disponible."
	if action in SCENES:
		var reserved := [&"ui_cancel"]
		if action == &"switch_presentation":
			reserved.append_array([&"ui_accept",&"ui_left",&"ui_right",&"ui_up",&"ui_down"])
		for id in reserved:
			for fixed: InputEvent in _events[id]:
				if _same(event,fixed):
					return "Control reservado para la navegación. Elegí otro."
	return ""

## El archivo sólo contiene enteros. Un eje usa ±(índice + 1) para
## distinguir las dos direcciones incluso en el eje cero.
func _encode(event: InputEvent) -> int:
	if event is InputEventKey:
		return key_code(event)
	if event is InputEventJoypadMotion:
		return (event.axis+1) * int(signf(event.axis_value))
	return 100 + event.button_index

func _decode(value: int, pad: bool) -> InputEvent:
	var event: InputEvent
	if not pad:
		if value <= 0 or value >= KEY_UNKNOWN:
			return null
		event = InputEventKey.new()
		event.physical_keycode = value
	elif value >= 100 and value < 100+JOY_BUTTON_MAX:
		event = InputEventJoypadButton.new()
		event.button_index = value-100
	elif value != 0 and value >= -JOY_AXIS_MAX and value <= JOY_AXIS_MAX:
		event = InputEventJoypadMotion.new()
		event.axis = absi(value)-1
		event.axis_value = signi(value)
	else:
		return null
	event.device = -1
	return event

func _replace(action: StringName, value: InputEvent) -> void:
	var events: Array = _events[action]
	var pad := not value is InputEventKey
	var index := events.find(primary(action,pad))
	events[index] = value

func _apply(action: StringName) -> void:
	if Input.is_action_pressed(action):
		Input.action_release(action)
	InputMap.action_erase_events(action)
	for event: InputEvent in _events[action]:
		InputMap.action_add_event(action,event)

func reload_bindings() -> void:
	var file := ConfigFile.new()
	file.load(config_path)
	for action: StringName in NAMES:
		_events[action] = _defaults[action].duplicate()
		for pad in [false,true]:
			var value: Variant = file.get_value("mando" if pad else "teclado",action,0)
			if value is int and value != 0:
				var event := _decode(value,pad)
				if event and restriction(action,event).is_empty():
					_replace(action,event)
	# Un archivo anterior al timón puede tener ocupado su control. En ese caso
	# el timón toma el que quedó libre y se conserva lo que eligió el piloto.
	for action: StringName in RUDDER:
		for pad in [false,true]:
			var other := conflict(action,primary(action,pad))
			if other and not file.has_section_key("mando" if pad else "teclado",action):
				_replace(action,_default(other,pad))
	# Validar el conjunto completo admite intercambios guardados en cualquier orden.
	for action: StringName in NAMES:
		for pad in [false,true]:
			if not conflict(action,primary(action,pad)).is_empty():
				push_warning("Asignaciones incompatibles. Se usan los controles originales.")
				_restore_defaults()
				return
		_apply(action)
	changed.emit()

func _restore_defaults() -> void:
	for action: StringName in NAMES:
		_events[action] = _defaults[action].duplicate()
		_apply(action)
	changed.emit()

func reset_all() -> Error:
	var result := ConfigFile.new().save(config_path)
	if result == OK:
		_restore_defaults()
	return result

## Un intercambio debe ser válido para ambas acciones y todos sus contextos.
func assign(action: StringName, event: InputEvent, swap := false) -> String:
	var error := restriction(action,event)
	if not error.is_empty():
		return error
	var pad := not event is InputEventKey
	var old := primary(action,pad)
	var other := conflict(action,event)
	if other and (not swap or not _same(primary(other,pad),event) or not restriction(other,old).is_empty()):
		return "En uso por «%s». Elegí otro control." % NAMES[other]
	_replace(action,_decode(_encode(event),pad))
	if other:
		_replace(other,old)
		if conflict(other,old) or conflict(action,event):
			_replace(other,_decode(_encode(event),pad))
			_replace(action,old)
			return "El intercambio crearía otro conflicto. Elegí otro control."
	var file := ConfigFile.new()
	# Sólo guardar cambios para heredar correcciones futuras del proyecto.
	for id: StringName in NAMES:
		for i in _events[id].size():
			var e: InputEvent = _events[id][i]
			if not _same(e,_defaults[id][i]):
				file.set_value("teclado" if e is InputEventKey else "mando",id,_encode(e))
	if file.save(config_path) != OK:
		reload_bindings()
		return "No se pudo guardar la configuración."
	_apply(action)
	if other:
		_apply(other)
	changed.emit()
	return ""
