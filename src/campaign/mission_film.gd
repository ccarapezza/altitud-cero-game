class_name MissionFilm
extends Node3D
## Secuenciador de planos. No mueve al jugador ni modifica Engine.time_scale.
signal finished

var sequence: FilmSequence
var camera := Camera3D.new()
var radio := FlightRadio.new()
var ambience := AudioStreamPlayer.new()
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
var _pad := false

func begin(data: FilmSequence, mission: MissionDef, sea: SouthAtlantic, settings: Dictionary, pad: bool) -> void:
	sequence = data
	_sea = sea
	_pad = pad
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
		stage.prepare(mission,camera)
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
	radio.cinematic = true
	radio.in_person = sequence.in_person
	# Muestrear la voz antes de aplicar la actuación en el mismo cuadro.
	radio.process_priority = process_priority-1
	radio.configure(settings)
	layer.add_child(radio)
	radio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.draw.connect(_draw_overlay)
	_next()
	_process(0.)

func shot_length(shot: FilmShot) -> float:
	var length := maxf(.2,shot.seconds)
	if not shot.track.is_empty() and radio.bank:
		length = maxf(length,radio.bank.duration(shot.track)+.42)
	return length

func _next() -> void:
	shot_index += 1
	_shot_time = 0.
	if shot_index >= sequence.shots.size():
		finished.emit()
		return
	var shot := sequence.shots[shot_index]
	_duration = shot_length(shot)
	_reverse_at = INF
	if not shot.track.is_empty() and radio.bank:
		if shot.reverse and not shot.reverse_cue.is_empty():
			for entry in radio.bank.schedule(shot.track):
				if entry.cue.id == shot.reverse_cue:
					_reverse_at = entry.start
					break
		radio.play(shot.track)
	else:
		radio.clear()

func set_paused(value: bool) -> void:
	paused = value
	radio.set_process(not value)
	radio.voice.stream_paused = value
	ambience.stream_paused = value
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
	_overlay.queue_redraw()

func _frame_shot() -> void:
	var shot := camera_shot()
	var start := _reverse_at if shot == sequence.shots[shot_index].reverse else 0.
	var u := .5 if _reduced else clampf((_shot_time-start)/maxf(.01,_duration-start),0.,1.)
	var blend := lerpf(u,smoothstep(0.,1.,u),.36)
	camera.position = shot.eye.lerp(shot.end_eye,blend)
	var direction := shot.target.lerp(shot.end_target,blend)-camera.position
	if direction.length_squared()>.0001:
		camera.basis = Basis.looking_at(direction,Vector3.BACK if absf(direction.normalized().y)>.9999 else Vector3.UP)
	camera.fov = shot.fov

func _draw_overlay() -> void:
	if shot_index >= sequence.shots.size():
		return
	var shot := sequence.shots[shot_index]
	var w := _overlay.size.x
	var h := _overlay.size.y
	var dark := Color("#080e12")
	_overlay.draw_rect(Rect2(0,0,w,74),dark)
	_overlay.draw_rect(Rect2(0,h-79,w,79),dark)
	_overlay.draw_string(FlightRadio.MONO,Vector2(66,47),shot.caption.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,w-350.,24,FlightRadio.PAPER)
	var prompt := "Y  Pausa      A  Omitir" if _pad else "Espacio  Pausa      Enter  Omitir"
	if paused:
		prompt = "Y  Seguir      A  Omitir" if _pad else "Espacio  Seguir      Enter  Omitir"
	if can_toggle_portraits():
		var switch := "Modelos 3D" if portraits_only else "Retratos"
		prompt = ("X" if _pad else "Tab")+"  "+switch+"      "+prompt
	var width := FlightRadio.MONO.get_string_size(prompt,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+4.
	_overlay.draw_string(FlightRadio.MONO,Vector2(58,h-30),shot.note,HORIZONTAL_ALIGNMENT_LEFT,w-width-150.,23,FlightRadio.ICE)
	_overlay.draw_string(FlightRadio.MONO,Vector2(w-width-65,h-30),prompt,HORIZONTAL_ALIGNMENT_RIGHT,width,23,FlightRadio.PAPER)
	var x := w-62.-sequence.shots.size()*43.
	for i in sequence.shots.size():
		_overlay.draw_rect(Rect2(x+i*43,34,36,5),Color("#47555c"))
		if i <= shot_index:
			_overlay.draw_rect(Rect2(x+i*43,34,36*(_shot_time/_duration if i==shot_index else 1.),5),FlightRadio.GOLD)
	var fade := minf(_shot_time if shot_index==0 else 1.,_duration-_shot_time if shot_index==sequence.shots.size()-1 else 1.)
	if fade < .39:
		_overlay.draw_rect(Rect2(Vector2.ZERO,_overlay.size),Color(0.,0.,0.,1.-smoothstep(0.,.39,fade)))
