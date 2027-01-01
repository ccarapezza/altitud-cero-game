class_name MissionFilm
extends Node3D
## Secuenciador de planos. No mueve al jugador ni modifica Engine.time_scale.
signal finished

const TITLES := preload("res://src/campaign/film_titles.gd")

var sequence: FilmSequence
var report: StringName
var desk: NavalPanel
var camera := Camera3D.new()
var radio := FlightRadio.new()
var ambience := AudioStreamPlayer.new()
var detached := false
var remaining_stores := PackedInt32Array()
var stage: Node3D
var shot_index := -1
var elapsed := 0.
var paused := false
var portraits_only := false
var _shot_time := 0.
var _duration := 0.
var _reverse_at := INF
var _reduced := false
var _sea: SouthAtlantic
var _overlay := Control.new()
var _progress := Control.new()
var _can_return := false

func begin(data: FilmSequence, mission: MissionDef, sea: SouthAtlantic, settings: Dictionary) -> void:
	sequence = data
	_can_return = data == mission.briefing
	_sea = sea
	Bindings.changed.connect(_overlay.queue_redraw)
	_reduced = settings.reduced
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	sea.showcase.hide()
	sea.visible = sequence.over_sea
	if sequence.over_sea:
		scale = Vector3.ONE/sea.water.meters
	camera.far = 5200.
	camera.near = .035
	add_child(camera)
	camera.make_current()
	stage = sequence.stage.instantiate()
	add_child(stage)
	if stage is FilmStage:
		stage.remaining_stores = remaining_stores
		stage.detached = detached
		stage.prepare(mission,camera)
		if sequence.over_sea:
			stage.position.y += sequence.altitude_offset_m
	add_child(ambience)
	if sequence.ambient:
		ambience.stream = sequence.ambient
		ambience.volume_db = sequence.gain_db
		ambience.play()
	var layer := CanvasLayer.new()
	layer.layer = 9
	add_child(layer)
	if mission.roster:
		for issue in mission.roster.issues(mission.dialogue):
			push_warning(issue)
	radio.bank = mission.cast_dialogue()
	if report and radio.bank:
		var tailored := DialogueBank.new()
		for line in radio.bank.cues:
			if line.track == &"return_report" and line.id != report:
				continue
			tailored.cues.append(line)
		radio.bank = tailored
	radio.cinematic = true
	radio.in_person = sequence.in_person
	# Muestrear la voz antes de aplicar la actuación en el mismo cuadro.
	radio.process_priority = process_priority-1
	radio.configure(settings)
	if sequence.in_person:
		TITLES.matte(layer)
	layer.add_child(radio)
	radio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if mission.naval and _can_return:
		desk = NavalPanel.new()
		desk.practice = true
		desk.reduced = _reduced
		desk.skip_practice.connect(_next)
		desk.instrument = SearchRadar.new(mission.naval)
		layer.add_child(desk)
		desk.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_progress)
	_progress.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_progress.draw.connect(_draw_progress)
	_next()
	_process(0.)

func shot_length(shot: FilmShot) -> float:
	var length := maxf(.2,shot.seconds)
	if not shot.track.is_empty() and radio.bank:
		length = maxf(length,radio.bank.duration(shot.track)+.42)
	return length

func _next() -> void:
	_overlay.queue_redraw()
	shot_index += 1
	_shot_time = 0.
	if shot_index >= sequence.shots.size():
		finished.emit()
		return
	var shot := sequence.shots[shot_index]
	if desk:
		desk.visible = shot.track == &"map"
		desk.set_process(desk.visible)
	if stage is FilmStage and not shot.light_cue.is_empty():
		stage.change_light(shot.light_cue)
		if shot.light_cue==&"strike":
			ambience.stop()
		elif shot.light_cue==&"help" and ambience.stream:
			ambience.play()
	_duration = shot_length(shot)
	_reverse_at = INF
	if not shot.track.is_empty() and radio.bank:
		if shot.reverse and not shot.reverse_cue.is_empty():
			for entry in radio.bank.schedule(shot.track):
				if entry.cue.id == shot.reverse_cue:
					_reverse_at = clampf(entry.start + shot.reverse_offset,0.,_duration)
					break
		radio.play(shot.track)
	else:
		radio.clear()

func set_paused(value: bool) -> void:
	paused = value
	if desk:
		desk.set_process(not value and desk.visible)
		desk.reset_input()
		desk.effect.stream_paused = value
	radio.set_process(not value)
	radio.voice.stream_paused = value
	ambience.stream_paused = value
	if stage:
		for child in stage.get_children():
			if child is AudioStreamPlayer:
				child.stream_paused = value
	_overlay.queue_redraw()

func can_toggle_portraits() -> bool:
	return sequence.in_person and stage is FilmStage and stage.people != null

func toggle_portraits() -> void:
	if not can_toggle_portraits():
		return
	portraits_only = not portraits_only
	(stage as FilmStage).people.visible = not portraits_only
	radio.show_cutouts(portraits_only)
	_frame_shot()
	_overlay.queue_redraw()

func camera_shot() -> FilmShot:
	var shot := sequence.shots[shot_index]
	if portraits_only and shot.cutaway:
		return shot.cutaway
	return shot.reverse if _shot_time >= _reverse_at else shot

func stop() -> void:
	set_process(false)
	ambience.stop()
	radio.clear()

func _process(delta: float) -> void:
	if paused or not sequence:
		return
	elapsed += delta
	_shot_time += delta
	if desk and desk.visible:
		# La marca correcta deja un momento para leer la devolución.
		# Mientras el alumno esté probando, la toma permanece abierta.
		if desk.graduated:
			_shot_time = maxf(_shot_time,_duration-3.)
		else:
			_shot_time = minf(_shot_time,_duration-3.)
	if _shot_time >= _duration:
		_next()
		if shot_index >= sequence.shots.size():
			return
	_frame_shot()
	if stage is FilmStage:
		stage.action = &"" if _reduced else sequence.shots[shot_index].action
		stage.action_time = 0. if _reduced else _shot_time
		stage.sample(0. if _reduced else elapsed)
		if sequence.in_person and not _reduced:
			stage.perform(radio.current,radio.strength(),radio.progress(),delta)
	if sequence.over_sea:
		var travel := 0. if _reduced else elapsed*sequence.speed_mps/_sea.water.meters
		_sea._follow(Transform3D(Basis.IDENTITY,Vector3.UP*camera.global_position.y),delta,travel)
	# La cartela sólo se desplaza durante la entrada. Conservar la última
	# posición incluso si un cuadro largo salta el fin de la animación.
	if sequence.in_person and not _reduced and _shot_time-delta < .46:
		_overlay.queue_redraw()
	_progress.queue_redraw()

func _frame_shot() -> void:
	var shot := camera_shot()
	var start := _reverse_at if shot == sequence.shots[shot_index].reverse else 0.
	var finish := minf(_duration,_reverse_at) if shot == sequence.shots[shot_index] else _duration
	var u := .5 if _reduced else clampf((_shot_time-start)/maxf(.01,finish-start),0.,1.)
	var blend := lerpf(u,smoothstep(0.,1.,u),.36)
	camera.position = shot.eye.lerp(shot.end_eye,blend)+shot.arc*(4.*blend*(1.-blend))
	var direction := shot.target.lerp(shot.end_target,blend)-camera.position
	if sequence.over_sea:
		camera.position.y += sequence.altitude_offset_m
	if direction.length_squared()>.0001:
		camera.basis = Basis.looking_at(direction,Vector3.BACK if absf(direction.normalized().y)>.9999 else Vector3.UP)
	camera.fov = shot.fov
	if sequence.in_person:
		# En 4:3 y 16:10 conservar ambos extremos de la mesa y los pilotos.
		var ratio := get_viewport().get_visible_rect().size.aspect()
		if ratio>0. and ratio<16./9.:
			camera.fov = rad_to_deg(2.*atan(tan(deg_to_rad(shot.fov*.5))*16./(9.*ratio)))
	if camera.attributes != shot.lens:
		camera.attributes = shot.lens

func _draw_overlay() -> void:
	if shot_index >= sequence.shots.size():
		return
	var shot := sequence.shots[shot_index]
	var prompt := "{film_pause}  "+("Seguir" if paused else "Pausa")+"      {film_skip}  Omitir"
	if desk and desk.visible and not paused:
		# El botón inferior del mando y Espacio designan ecos durante la práctica.
		prompt = "{pause_flight}  Pausa y opciones"
	if can_toggle_portraits():
		var switch := "Modelos 3D" if portraits_only else "Retratos"
		prompt = "{switch_presentation}  "+switch+"      "+prompt
	if _can_return and not (desk and desk.visible and not paused):
		prompt += "      {ui_cancel}  Volver"
	if sequence.in_person:
		TITLES.overlay(_overlay,shot,prompt,shot_index,sequence.shots.size(),_shot_time,paused,_reduced)
	else:
		_draw_flight(shot,prompt)

func _draw_progress() -> void:
	if shot_index >= sequence.shots.size():
		return
	if sequence.in_person:
		TITLES.progress(_progress,shot_index,sequence.shots.size(),clampf(_shot_time/_duration,0.,1.))
	else:
		_flight_progress()
	var fade := minf(_shot_time if shot_index==0 else 1.,_duration-_shot_time if shot_index==sequence.shots.size()-1 else 1.)
	if fade < .39:
		_progress.draw_rect(Rect2(Vector2.ZERO,_progress.size),Color(0.,0.,0.,1.-smoothstep(0.,.39,fade)))

func _draw_flight(shot: FilmShot, prompt: String) -> void:
	var w := _overlay.size.x
	var h := _overlay.size.y
	var dark := Color("#080e12")
	_overlay.draw_rect(Rect2(0,0,w,74),dark)
	_overlay.draw_rect(Rect2(0,h-79,w,79),dark)
	_overlay.draw_string(FlightRadio.MONO,Vector2(66,47),shot.caption.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,w-350.,24,FlightRadio.PAPER)
	var room := minf(1040.,maxf(650.,w-150.-FlightRadio.MONO.get_string_size(shot.note,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x))
	var width := ControlGlyphs.line(_overlay,FlightRadio.MONO,Vector2(w-room-65,h-30),prompt,23,FlightRadio.PAPER,room,HORIZONTAL_ALIGNMENT_RIGHT)
	_overlay.draw_string(FlightRadio.MONO,Vector2(58,h-30),shot.note,HORIZONTAL_ALIGNMENT_LEFT,w-width-150.,23,FlightRadio.ICE)

func _flight_progress() -> void:
	var x := _progress.size.x-62.-sequence.shots.size()*43.
	for i in sequence.shots.size():
		_progress.draw_rect(Rect2(x+i*43,34,36,5),Color("#47555c"))
		if i <= shot_index:
			_progress.draw_rect(Rect2(x+i*43,34,36*(_shot_time/_duration if i==shot_index else 1.),5),FlightRadio.GOLD)
