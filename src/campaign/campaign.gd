class_name Campaign
extends Node3D
## Coordinación de pantallas y audio común. Sólo existe un intento a la vez.

@export var missions: Array[MissionDef] = []
const CONFIG := "user://preferencias.cfg"
const DEFAULTS := {&"assist":true,&"invert":false,&"large":false,&"faces":true,&"reduced":false,
	&"voice":true,&"subtitles":true,&"volume":75,&"render_height":1080}
const RENDER_HEIGHTS := [1080, 1440, 0, 720]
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
var approach_copy: Dictionary
var closing: Array[FilmSequence] = []
var _history: Array[Array] = []
var _crew_loader := preload("res://src/campaign/crew_loader.gd").new()
var _warmup := StageWarmup.new()
var _plan_requested := false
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
	if values.render_height not in RENDER_HEIGHTS:
		values.render_height = DEFAULTS.render_height
	if not values.voice:
		values.subtitles = true
	return values

func _ready() -> void:
	settings = load_settings()
	get_window().size_changed.connect(_resize_3d)
	Bindings.pad_lost.connect(_pause_on_inactive)
	add_child(south)
	add_child(_warmup)
	var layer := CanvasLayer.new()
	layer.layer = 12
	add_child(layer)
	menu.departures = missions.duplicate()
	menu.preview_requested.connect(_preview)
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
	if not candidate.airframe or not candidate.airframe.exterior or not candidate.weapons() or not candidate.weapons().valid():
		push_error("Configuración no disponible para "+candidate.title)
		return
	if candidate.naval and not candidate.valid_naval():
		push_error("Faltan datos de la sección, pista o radar de "+candidate.title)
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
	_preview(mission)

func _preview(data: MissionDef) -> void:
	if not run and not film:
		south.set_airframe(data.airframe,data.weapons())

static func render_scale(size: Vector2i, height: int) -> float:
	if height <= 0 or size.y <= height:
		return 1.0
	return maxf(0.25, float(height) / size.y)

func _resize_3d() -> void:
	# El lienzo de los instrumentos y textos conserva todos los píxeles de la ventana.
	var window := get_window()
	window.scaling_3d_scale = render_scale(window.size, settings.render_height)

func _apply() -> void:
	_resize_3d()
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
	if not _crew_loader.loading():
		# Con el plan ya pedido importa más terminar que mantener el ritmo de la ficha.
		for i in 2 if _plan_requested else 1:
			_warmup.advance()
	if menu.sheet:
		menu.sheet.status(_preparing())
	if _plan_requested and not _preparing():
		_plan_requested = false
		_play_film(mission.briefing)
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

func _preparing() -> bool:
	return _crew_loader.loading() or _warmup.busy()

func _tick(pressed: bool) -> void:
	# Al pasar fichas, dejar terminar el sonido anterior. La confirmación tiene prioridad.
	if not pressed and click.playing:
		return
	click.pitch_scale = 1.0 if pressed else 1.34
	click.volume_db = -8.0 if pressed else -15.0
	click.play()

func _page(id: StringName, focus: StringName = &"") -> void:
	_plan_requested = false
	if id == &"home" and mission != missions[0]:
		select_mission(0)
	if id==&"brief" and mission.briefing and mission.briefing.in_person:
		_crew_loader.prepare(mission.roster)
		_warmup.prepare(mission)
	else:
		_crew_loader.clear()
		_warmup.clear()
	menu.display(id,mission,settings,result,focus)
	if menu.sheet:
		menu.sheet.status(_preparing())

func choose(action: StringName) -> void:
	if _plan_requested and action == &"plan":
		return
	_plan_requested = false
	_tick(true)
	if menu.page == &"home":
		var index := menu.departure_index(action)
		if index > 0:
			select_mission(index)
			_history.append([menu.page,action])
			_page(&"brief")
			return
		if action != &"brief":
			_preview(mission)
	if settings.has(action):
		if action == &"volume":
			settings.volume = (int(settings.volume)+25)%125
		elif action == &"render_height":
			var next := (RENDER_HEIGHTS.find(settings.render_height)+1)%RENDER_HEIGHTS.size()
			settings.render_height = RENDER_HEIGHTS[next]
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
			# La ficha sigue animada y admite Volver mientras se lee y ensaya el hangar.
			if menu.sheet and _preparing():
				_plan_requested = true
			else:
				_play_film(mission.briefing)
		&"approach":
			if not approach_copy.is_empty():
				_launch_run(true)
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
	approach_copy = {}
	closing.clear()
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
		film.detached = run.naval!=null and run.naval.wing.separated
		film.remaining_stores.append(run.player.armament.missiles if mission.naval else run.player.armament.bombs)
		for partner in run.formation:
			film.remaining_stores.append(partner.armament.missiles if mission.naval else partner.armament.bombs)
	add_child(film)
	film.finished.connect(_finish_film)
	if sequence.in_person:
		_crew_loader.collect(true)
	film.report = result.get("report",&"") if mission.naval else &""
	film.begin(sequence,mission,south,settings)
	_warmup.clear()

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
		if mission.naval and run.director.leg == Sortie.Leg.DONE:
			if cancel:
				closing.clear()
			_next_closing()
			return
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
	_launch_run(false)

func _launch_run(restore: bool) -> void:
	_plan_requested = false
	if not restore:
		approach_copy = {}
	closing.clear()
	_crew_loader.clear()
	_warmup.clear()
	_dispose()
	menu.hide()
	_history.clear()
	result = {}
	run = CampaignRun.new(mission.naval != null)
	run.definition = mission
	run.approach_copy = approach_copy
	run.environment = south
	run.finished.connect(_end)
	run.director.passage_requested.connect(_play_film.bind(mission.passage))
	if mission.strike:
		run.director.reversal_requested.connect(_play_film.bind(mission.strike.reversal),CONNECT_ONE_SHOT)
		run.director.returning.connect(_crew_loader.prepare.bind(mission.roster))
	add_child(run)
	if run.naval:
		run.naval.segment.connect(_play_film)
	run.apply_settings(settings)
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
	if run.naval:
		approach_copy = run.naval.checkpoint.duplicate(true) if result.can_retry else {}
		if result.arrived:
			closing.append(mission.naval.return_scene)
			if result.impact:
				closing.append(mission.naval.bridge_scene)
		_next_closing.call_deferred()
		return
	if mission.strike and result.outcome == &"completa":
		_play_film.call_deferred(mission.strike.debrief)
		return
	_close.call_deferred()

func _next_closing() -> void:
	while not closing.is_empty():
		var sequence: FilmSequence = closing.pop_front()
		if sequence and sequence.playable():
			_play_film(sequence)
			return
	_close()

func _close() -> void:
	_dispose()
	south.cover()
	_page(&"result")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_pause_on_inactive()

func _pause_on_inactive() -> void:
	if film:
		film.set_paused(true)
	elif run and not menu.visible:
		_pause()

func _input(event: InputEvent) -> void:
	Bindings.observe(event)
	if menu.visible and menu.deck and menu.deck.handle(event):
		get_viewport().set_input_as_handled()
		return
	if menu.visible and menu.editor and menu.editor.handle(event):
		get_viewport().set_input_as_handled()
		return
	if film:
		if film.desk and film.desk.visible and event.is_action_pressed(&"pause_flight"):
			film.set_paused(not film.paused)
			get_viewport().set_input_as_handled()
			return
		if film.desk and film.desk.visible and not film.paused and film.desk.handle(event):
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed(&"switch_presentation"):
			film.toggle_portraits()
		elif event.is_action_pressed(&"film_pause"):
			film.set_paused(not film.paused)
		elif event.is_action_pressed(&"ui_cancel"):
			_finish_film(true)
		elif event.is_action_pressed(&"film_skip"):
			_finish_film()
		get_viewport().set_input_as_handled()
		return
	if run and run.naval and not menu.visible and not south.impact and run.overlay.handle(event):
		get_viewport().set_input_as_handled()
		return
	if not (event is InputEventKey or event is InputEventJoypadButton) or not event.is_pressed() or event.is_echo():
		return
	if menu.visible:
		if menu.sheet and event.is_action_pressed(&"switch_presentation"):
			menu.sheet.next_view()
		elif event is InputEventJoypadButton and event.is_action_pressed(&"ui_accept"):
			menu.activate()
		elif event.is_action_pressed(&"ui_cancel"):
			_back()
		else:
			return
	elif run:
		if south.impact:
			if event.is_action_pressed(&"ui_cancel") or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"film_skip"):
				south.finish_impact()
		elif event.is_action_pressed(&"pause_flight"):
			_pause()
		elif event.is_action_pressed(&"toggle_help"):
			_pause(true)
		elif mission.weapons_practice and event.is_action_pressed(&"finish_practice"):
			run.director.end_exercise()
		elif not mission.naval and (event.is_action_pressed(&"reply_first") or event.is_action_pressed(&"reply_second")):
			run.director.respond(event.is_action_pressed(&"reply_second"))
		else:
			return
	get_viewport().set_input_as_handled()
