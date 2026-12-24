class_name Campaign
extends Node3D
## Coordinación de pantallas y audio común. Sólo existe un intento a la vez.

@export var missions: Array[MissionDef] = []
const CONFIG := "user://preferencias.cfg"
const DEFAULTS := {&"assist":true,&"invert":false,&"large":false,&"faces":true,&"reduced":false,
	&"voice":true,&"subtitles":true,&"volume":75}
var settings: Dictionary
var south := SouthAtlantic.new()
var menu := CampaignMenu.new()
var run: CampaignRun
var film: MissionFilm
var mission: MissionDef
var _before_practice: MissionDef
var music := AudioStreamPlayer.new()
var click := AudioStreamPlayer.new()
var result: Dictionary
var _history: Array[Array] = []
var _crew_loader := preload("res://src/campaign/crew_loader.gd").new()
var _last_view := FlightCamera.Mode.CHASE

static func load_settings(path := CONFIG) -> Dictionary:
	var values := DEFAULTS.duplicate()
	var saved := ConfigFile.new()
	if saved.load(path) == OK:
		for key: StringName in values:
			var v: Variant = saved.get_value("settings",key,values[key])
			if typeof(v) == typeof(values[key]):
				values[key] = v
	values.volume = clampi(values.volume,0,100)
	if not values.voice:
		values.subtitles = true
	return values

func _ready() -> void:
	settings = load_settings()
	Input.joy_connection_changed.connect(_joy_changed)
	add_child(south)
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	layer.add_child(menu)
	menu.selected.connect(choose)
	menu.highlighted.connect(_tick.bind(false))
	add_child(click)
	click.stream = preload("res://assets/audio/llave.wav")
	music.stream = preload("res://assets/audio/bruma.ogg")
	music.volume_db = -32
	add_child(music)
	get_tree().create_timer(.18).timeout.connect(music.play)
	_apply()
	select_mission(0)
	_page(&"home")

func select_mission(index: int) -> void:
	if run or film or index < 0 or index >= missions.size():
		return
	var candidate := missions[index]
	if not candidate.weapons() or not candidate.weapons().valid():
		push_error("Configuración no disponible para "+candidate.title)
		return
	if candidate.strike and (not candidate.strike.valid() or candidate.contact_rule != MissionDef.ContactRule.HISTORICAL):
		push_error("Revisá el viraje, el parte y la consigna de "+candidate.title)
		return
	if candidate.refuel and (not candidate.refuel.valid() or candidate.airframe.probe_m.is_zero_approx() or not candidate.airframe.flight is JetTuning):
		push_error("Revisá el perfil de reabastecimiento y la sonda de "+candidate.title)
		return
	mission = candidate
	GameState.selected_aircraft = mission.airframe.id
	GameState.selected_pilot = mission.callsign
	GameState.current_mission = index+1
	south.set_airframe(mission.airframe)

func _apply() -> void:
	AudioServer.set_bus_volume_db(0,linear_to_db(maxf(.00001,settings.volume*.01)))
	south.reduce_motion = settings.reduced
	if run:
		run.apply_settings(settings)

func _save() -> void:
	var save := ConfigFile.new()
	for key: StringName in settings:
		save.set_value("settings",key,settings[key])
	if save.save(CONFIG) != OK:
		push_warning("No se pudieron guardar las preferencias.")

func _exit_tree() -> void:
	_crew_loader.close()

func _process(delta: float) -> void:
	_crew_loader.collect()
	var target := -10.0
	if film:
		target = -27.
	elif menu.visible:
		if menu.page == &"archive":
			target = -65
		elif run:
			target = -22
	elif run:
		target = -19 if run.radio.key.is_empty() else -29
	music.volume_db = move_toward(music.volume_db,target,delta*25)

func _tick(pressed: bool) -> void:
	click.pitch_scale = 1.0 if pressed else 1.34
	click.volume_db = -8.0 if pressed else -15.0
	click.play()

func _page(id: StringName, focus: StringName = &"") -> void:
	if id==&"brief" and mission.briefing and mission.briefing.in_person:
		_crew_loader.prepare(mission.roster)
	else:
		_crew_loader.clear()
	menu.display(id,mission,settings,result,focus)

func choose(action: StringName) -> void:
	_tick(true)
	if settings.has(action):
		if action == &"volume":
			settings.volume = (int(settings.volume)+25)%125
		else:
			settings[action] = not settings[action]
			# Siempre conservar al menos un canal de información.
			if not settings.voice and not settings.subtitles:
				settings[&"voice" if action == &"subtitles" else &"subtitles"] = true
		_apply()
		_save()
		_page(&"settings",action)
		return
	match action:
		&"plan":
			_play_film(mission.briefing)
		&"launch", &"retry":
			_start()
		&"back":
			_back()
		&"resume":
			_resume()
		&"accept":
			match menu.page:
				&"quit":
					set_process_input(false)
					menu.hide()
					music.stop()
					click.stop()
					await get_tree().create_timer(.18).timeout
					get_tree().quit()
				&"restart":
					_start()
				&"abandon":
					_dispose()
					_home()
		&"home":
			_home()
		&"next_memory":
			menu.memory_index += 1
			_page(&"voices")
		&"weapons":
			_before_practice = mission
			mission = preload("res://data/campaign/armamento.tres")
			_start()
		&"observation":
			_before_practice = mission
			mission = preload("res://data/campaign/observacion.tres")
			_history.append([menu.page,action])
			_page(&"brief")
		&"training":
			get_tree().change_scene_to_file.call_deferred("res://scenes/Training.tscn")
		&"sea_pass":
			get_tree().change_scene_to_file.call_deferred("res://scenes/Rasante.tscn")
		_:
			_history.append([menu.page,action])
			_page(action)

func _home() -> void:
	if _before_practice:
		mission = _before_practice
		_before_practice = null
	_history.clear()
	south.cover()
	_page(&"home")

func _back() -> void:
	if not _history.is_empty():
		var entry: Array = _history.pop_back()
		if entry[1] == &"observation":
			mission = _before_practice
			_before_practice = null
		_page(entry[0],entry[1])
	elif run:
		_resume()
	elif menu.page == &"home":
		choose(&"quit")
	else:
		_home()

func _play_film(sequence: FilmSequence) -> void:
	if film:
		return
	if not sequence or not sequence.playable():
		if not run:
			_start()
		return
	if run:
		run.process_mode = PROCESS_MODE_DISABLED
		run.pause_audio(true)
		run.radio.clear()
		run.hud.hide()
		run.hide()
	menu.hide()
	film = MissionFilm.new()
	if run:
		# El índice es el puesto en la escuadrilla, aunque alguien haya
		# salido de cuadro o regresado a la base antes que los demás.
		film.remaining_stores.append(run.player.armament.bombs)
		for partner in run.formation:
			film.remaining_stores.append(partner.armament.bombs)
	add_child(film)
	film.finished.connect(_finish_film)
	if sequence.in_person:
		_crew_loader.collect(true)
	film.begin(sequence,mission,south,settings,menu.use_pad)

func _finish_film(cancel := false) -> void:
	if not film:
		return
	var sequence := film.sequence
	film.stop()
	remove_child(film)
	film.queue_free()
	film = null
	south.show()
	if run:
		if mission.strike and sequence == mission.strike.debrief:
			_close()
			return
		if mission.strike and sequence == mission.strike.reversal:
			run.turn_back()
		run.camera.make_current()
		run.show()
		south.track(run.player,0.)
		_resume()
	elif cancel:
		south.cover()
		_page(&"brief")
	else:
		_start()

func _start() -> void:
	_crew_loader.clear()
	_dispose()
	menu.hide()
	_history.clear()
	result = {}
	run = CampaignRun.new()
	run.definition = mission
	run.environment = south
	run.finished.connect(_end)
	run.director.passage_requested.connect(_play_film.bind(mission.passage))
	if mission.strike:
		run.director.reversal_requested.connect(_play_film.bind(mission.strike.reversal),CONNECT_ONE_SHOT)
		run.director.returning.connect(_crew_loader.prepare.bind(mission.roster))
	add_child(run)
	run.apply_settings(settings)
	run.hud.state.use_pad = menu.use_pad
	run.camera.set_mode(_last_view)

func _pause(help := false) -> void:
	if not run or run.director.leg == Sortie.Leg.DONE:
		return
	run.process_mode = Node.PROCESS_MODE_DISABLED
	run.pause_audio(true)
	run.radio.voice.stream_paused = true
	run.hud.hide()
	_page(&"help" if help else &"pause")

func _resume() -> void:
	menu.hide()
	run.hud.show()
	run.process_mode = Node.PROCESS_MODE_INHERIT
	run.pause_audio(false)
	run.radio.voice.stream_paused = false

func _dispose() -> void:
	if run:
		_last_view = run.camera.current_mode()
		run.sound.stop()
		run.radio.voice.stop()
		remove_child(run)
		run.queue_free()
		run = null

func _end(snapshot: Dictionary) -> void:
	result = snapshot
	if mission.strike and result.outcome == &"completa":
		_play_film.call_deferred(mission.strike.debrief)
		return
	_close.call_deferred()

func _close() -> void:
	_dispose()
	south.cover()
	_page(&"result")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		if film:
			film.set_paused(true)
		elif run and not menu.visible:
			_pause()

func _joy_changed(_device: int, connected: bool) -> void:
	if not connected and menu.use_pad:
		if film:
			film.set_paused(true)
		elif run and not menu.visible:
			_pause()

func _input(event: InputEvent) -> void:
	if film:
		if event.is_pressed() and not event.is_echo():
			var pad_button := event as InputEventJoypadButton
			if (event is InputEventKey and event.keycode==KEY_TAB) or (pad_button and pad_button.button_index==JOY_BUTTON_X):
				film.toggle_portraits()
			elif (pad_button and pad_button.button_index == JOY_BUTTON_Y) or (event is InputEventKey and event.keycode == KEY_SPACE):
				film.set_paused(not film.paused)
			elif event.is_action_pressed(&"ui_cancel") or (pad_button and pad_button.button_index == JOY_BUTTON_B):
				_finish_film(true)
			elif event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"restart_mission"):
				_finish_film()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadMotion and absf(event.axis_value) > .38 and run and not menu.visible:
		menu.use_pad = true
		run.hud.state.use_pad = true
		return
	if not event.is_pressed() or event.is_echo():
		return
	var pad := event is InputEventJoypadButton
	if not pad and not event is InputEventKey:
		return
	if menu.use_pad != pad:
		menu.use_pad = pad
		menu.prompt()
		if run:
			run.hud.state.use_pad = pad
	var key: int = event.button_index if pad else event.keycode
	var cancel := key == JOY_BUTTON_B if pad else key == KEY_ESCAPE
	if menu.visible:
		if pad and key == JOY_BUTTON_A:
			get_viewport().set_input_as_handled()
			menu.activate()
			return
		if not cancel:
			return
		_back()
	elif run:
		if south.impact:
			if cancel or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"restart_mission"):
				south.finish_impact()
		elif (pad and key==JOY_BUTTON_START) or (not pad and cancel):
			_pause()
		elif event.is_action_pressed(&"toggle_help"):
			_pause(true)
		elif mission.weapons_practice and (key == JOY_BUTTON_A if pad else key in [KEY_ENTER,KEY_KP_ENTER]):
			run.director.end_exercise()
		elif (pad and key in [JOY_BUTTON_A,JOY_BUTTON_B]) or (not pad and key in [KEY_1,KEY_2,KEY_KP_1,KEY_KP_2]):
			run.director.respond(key==JOY_BUTTON_B if pad else key in [KEY_2,KEY_KP_2])
		else:
			return
	get_viewport().set_input_as_handled()
