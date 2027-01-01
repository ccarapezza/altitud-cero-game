extends Node
## Recorre la interfaz con eventos de teclado y un segundo joystick simulado.
## Para revisar el dibujo, pasar la carpeta de capturas después de --.
var game: Campaign
var failures := 0
var folder := ""

func _ready() -> void:
	if not OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless":
		folder = OS.get_cmdline_user_args()[0]
	Bindings.config_path = "user://mandos-prueba-%d.cfg" % OS.get_process_id()
	Bindings.reset_all()
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_test.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("OK      " if ok else "FALLA   ",message)

func _send(event: InputEvent) -> void:
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	_send(e)
	e = e.duplicate()
	e.pressed = false
	_send(e)

func _pad(id: JoyButton) -> void:
	var e := InputEventJoypadButton.new()
	e.device = 2
	e.button_index = id
	e.pressed = true
	_send(e)
	e = e.duplicate()
	e.pressed = false
	_send(e)

func _axis(value: float) -> void:
	var e := InputEventJoypadMotion.new()
	e.device = 2
	e.axis = JOY_AXIS_RIGHT_Y
	e.axis_value = value
	_send(e)

func _label(id: StringName, pad: bool) -> String:
	return ControlGlyphs.caption(Bindings.primary(id,pad))

func _shot(id: String) -> void:
	await get_tree().process_frame
	if folder.is_empty():
		return
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	check(frame.save_webp(folder.path_join("mandos-"+id+".webp"),true,.93) == OK,"captura "+id)

func _test() -> void:
	check(not Bindings._is_playstation("Xbox Series Controller",{"vendor_id":"1118"}),
		"el mando Xbox conserva sus símbolos con el identificador de fabricante en texto")
	check(Bindings._is_playstation("Wireless Controller",{"vendor_id":0x054c})
		and Bindings._is_playstation("Wireless Controller",{"vendor_id":"1356"})
		and Bindings._is_playstation("Wireless Controller",{"vendor_id":"0x054C"}),
		"se reconoce a Sony con identificador numérico o en texto")
	check(Bindings._is_playstation("DualSense",{}) and not Bindings._is_playstation("Generic Controller",{}),
		"sin identificador se eligen los símbolos según el nombre del mando")
	await _shot("portada")
	_key(KEY_DOWN)
	_axis(.16)
	check(not Bindings.use_pad,"la deriva no cambia el dispositivo")
	_axis(.62)
	check(Bindings.use_pad,"una palanca fuera de la zona muerta activa el joystick")
	_key(KEY_UP)
	_axis(.78)
	check(not Bindings.use_pad,"un eje sostenido no desplaza al teclado")
	_axis(0.)
	game.choose(&"settings")
	await _shot("ajustes")
	game.choose(&"controls")
	var menu := game.menu
	_pad(JOY_BUTTON_DPAD_DOWN)
	await _shot("vuelo")
	check(menu.editor.focused == &"pitch_down","la cruceta selecciona la maniobra")
	_pad(JOY_BUTTON_A)
	_axis(.55)
	check(menu.editor.listening == &"pitch_down","capturar exige una deflexión deliberada")
	_axis(.95)
	_axis(0.)
	if menu.editor._swap != null:
		_pad(JOY_BUTTON_A)
	check(_label(&"pitch_down",true) == "R↓" and _label(&"pitch_down",false) == "S","cambiar un semieje conserva la tecla")
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_DPAD_DOWN)
	await _shot("mision")
	check(menu.editor.focused == &"campaign_bomb","se llega a la suelta con la cruceta")
	if folder:
		Bindings.playstation = true
		Bindings.changed.emit()
		await _shot("playstation")
		Bindings.playstation = false
		Bindings.changed.emit()
	_pad(JOY_BUTTON_A)
	await _shot("espera")
	_pad(JOY_BUTTON_B)
	check(not menu.editor.listening and _label(&"campaign_bomb",true) == "LB","cancelar captura conserva controles")
	_key(KEY_ENTER)
	_key(KEY_J)
	check(_label(&"campaign_bomb",false) == "J" and _label(&"drop_bomb",false) == "B","tecla nueva sólo en campaña")
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _shot("conflicto")
	check(menu.editor._swap != null and _label(&"campaign_bomb",true) == "LB","se pide confirmación antes de intercambiar")
	_pad(JOY_BUTTON_A)
	check(_label(&"campaign_bomb",true) == "RB" and _label(&"campaign_cannon",true) == "LB","el intercambio cambia ambos botones")
	Bindings.reload_bindings()
	check(_label(&"campaign_bomb",false) == "J" and _label(&"campaign_bomb",true) == "RB" and _label(&"pitch_down",true) == "R↓","las asignaciones sobreviven a la recarga")
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_DPAD_RIGHT)
	_pad(JOY_BUTTON_A)
	_key(KEY_V)
	check(_label(&"switch_presentation",false) == "V","se puede editar la ficha y el hangar")
	_key(KEY_ESCAPE)
	_key(KEY_ESCAPE)
	check(menu.page == &"home","volver desde la configuración recupera la portada")
	game.choose(&"brief")
	while game._preparing() or game.menu.sheet.is_processing():
		await get_tree().process_frame
	_key(KEY_V)
	check(game.menu.sheet.index == 1,"la tecla reasignada cambia de lámina")
	_pad(JOY_BUTTON_X)
	await _shot("ficha")
	check(game.menu.sheet.use_pad and game.menu.sheet.index == 0,"la ficha identifica el último dispositivo")
	_pad(JOY_BUTTON_A)
	for i in 28:
		await get_tree().process_frame
	_key(KEY_SPACE)
	await _shot("cine-teclado")
	check(game.film.paused and not Bindings.use_pad,"se puede cambiar de dispositivo durante el plan")
	_pad(JOY_BUTTON_X)
	await _shot("cine")
	check(game.film.portraits_only and Bindings.use_pad,"el cambio también funciona con la película pausada")
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	game.choose(&"practice")
	menu.buttons[2].grab_focus()
	await _shot("practica")
	game.choose(&"weapons")
	for i in 10:
		await get_tree().process_frame
	await _shot("armas")
	var r := game.run
	_key(KEY_B)
	await get_tree().physics_frame
	check(r.player.bombs_remaining()==3 and not r.hud.state.use_pad,"la tecla anterior ya no suelta las bombas")
	await _shot("armas-teclado")
	_axis(.9)
	for i in 4:
		await get_tree().physics_frame
	check(r.hud.state.use_pad and r.player.intent.pitch>.5,"el avión lee el eje nuevo del segundo mando")
	_axis(0.)
	_pad(JOY_BUTTON_START)
	game.choose(&"help")
	await _shot("ayuda")
	check(menu.page == &"help","se puede consultar el mapa sin reanudar")
	_pad(JOY_BUTTON_A)
	menu.buttons[-2].grab_focus()
	_pad(JOY_BUTTON_A)
	_pad(JOY_BUTTON_B)
	check(_label(&"campaign_bomb",true) == "RB","cancelar la restauración conserva el perfil")
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	_pad(JOY_BUTTON_B)
	for i in 4:
		await get_tree().physics_frame
	check(not menu.visible,"reanudar luego de editar en pausa")
	var release := InputEventJoypadButton.new()
	release.device = 2
	release.button_index = JOY_BUTTON_RIGHT_SHOULDER
	release.pressed = true
	_send(release)
	for i in 5:
		await get_tree().physics_frame
	release = release.duplicate()
	release.pressed = false
	_send(release)
	check(r.player.bombs_remaining() == 0,"el nuevo botón efectivamente suelta la carga")
	_key(KEY_H)
	game.choose(&"controls")
	menu.buttons[-2].grab_focus()
	_key(KEY_ENTER)
	_key(KEY_ENTER)
	Bindings.reload_bindings()
	check(_label(&"pitch_down",true) == "L↓" and _label(&"campaign_bomb",true) == "LB" and _label(&"campaign_bomb",false) == "B","restablecer recupera todas las acciones originales")
	# El timón comparte la palanca derecha con el cursor del radar.
	check(_label(&"yaw_left",false) == "," and _label(&"yaw_right",true) == "R→" and _label(&"cursor_right",true) == "R→",
		"el timón tiene tecla y palanca propias en vuelo")
	# Archivo guardado antes de que existiera el timón, con las palancas cruzadas.
	var old := ConfigFile.new()
	old.set_value("mando","roll_left",-3)
	old.set_value("mando","roll_right",3)
	old.set_value("mando","cursor_left",-1)
	old.set_value("mando","cursor_right",1)
	old.set_value("teclado","toggle_camera",KEY_COMMA)
	old.save(Bindings.config_path)
	Bindings.reload_bindings()
	check(_label(&"roll_left",true) == "R←" and _label(&"cursor_right",true) == "L→" and _label(&"toggle_camera",false) == ","
		and _label(&"yaw_left",true) == "L←" and _label(&"yaw_right",true) == "L→" and _label(&"yaw_left",false) == "C",
		"un archivo anterior conserva lo elegido y el timón toma el control libre")
	Bindings.reset_all()
	# Probar además el polígono independiente. Primero liberamos el gatillo.
	var stick := InputEventJoypadMotion.new()
	stick.axis = JOY_AXIS_RIGHT_Y
	stick.axis_value = 1.
	var trigger := InputEventJoypadMotion.new()
	trigger.axis = JOY_AXIS_TRIGGER_RIGHT
	trigger.axis_value = 1.
	check(Bindings.assign(&"throttle_up",stick,true).is_empty() and Bindings.assign(&"fire_cannon",trigger).is_empty(),
		"se puede asignar un gatillo al cañón del polígono")
	var custom := InputEventJoypadButton.new()
	custom.button_index = JOY_BUTTON_DPAD_LEFT
	check(Bindings.assign(&"toggle_help",custom,true).is_empty() and not Bindings.assign(&"switch_presentation",custom).is_empty(),
		"los botones de navegación se pueden usar en vuelo sin perder la navegación de la ficha")
	game.music.stop()
	game.click.stop()
	game._dispose()
	game.queue_free()
	await get_tree().process_frame
	var sandbox := preload("res://scenes/Training.tscn").instantiate()
	add_child(sandbox)
	var hud := sandbox.get("_hud") as Hud
	trigger.device = 2
	_send(trigger)
	for i in 5:
		await get_tree().physics_frame
	check(hud.aircraft.intent.fire and hud.state.use_pad,"el gatillo acciona el cañón fuera de campaña")
	trigger = trigger.duplicate()
	trigger.axis_value = 0.
	_send(trigger)
	_pad(JOY_BUTTON_DPAD_LEFT)
	await _shot("poligono")
	check(hud.state.help_open,"la ayuda del polígono usa el nuevo botón")
	_key(KEY_H)
	check(not hud.state.help_open and not hud.state.use_pad,"el teclado cierra la misma ayuda sin perder su asignación")
	sandbox.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.config_path))
	Bindings.config_path = Bindings.CONFIG
	Bindings.reload_bindings()
	var drain := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	print("ControlsSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)
