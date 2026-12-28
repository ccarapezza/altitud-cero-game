extends Node
## F6. Extracto de Trueno. Usa las mismas tomas, animaciones y pausas de la campaña.
const MISSION := preload("res://data/campaign/trueno.tres")
const LEAD_IN := {&"coordinacion":.48, &"agua":1.42, &"silencio":.7}
var mission := MISSION.duplicate() as MissionDef
var sea := SouthAtlantic.new()
var film: MissionFilm
var mix: Tween

func _ready() -> void:
	# El montaje deja entrar en cuadro al actor antes de hablar. Nunca
	# se modifica la toma que usa la misión al recibir el evento de vuelo.
	mission.dialogue = DialogueBank.new()
	mission.dialogue.gap = MISSION.dialogue.gap
	for original in MISSION.dialogue.cues:
		var cue := original.duplicate() as RadioCue
		if LEAD_IN.has(cue.id):
			cue.at = LEAD_IN[cue.id]
		mission.dialogue.cues.append(cue)
	add_child(sea)
	sea.set_airframe(mission.airframe)
	_play(_hangar())

func _hangar() -> FilmSequence:
	var plan := mission.briefing
	var pair := plan.shots[2].duplicate() as FilmShot
	pair.caption = plan.shots[0].caption
	pair.note = "Trueno Uno    ·    C-215    /    Trueno Dos    ·    C-212"
	var sequence := FilmSequence.new()
	sequence.stage = plan.stage
	sequence.in_person = true
	sequence.shots.append(pair)
	return sequence

func _flight() -> FilmSequence:
	var crossing := mission.passage
	var low := FilmShot.new()
	low.action = &"rasante"
	low.track = &"aviso_bajo"
	low.seconds = 7.9
	low.caption = "Atlántico Sur    /    Vuelo rasante"
	low.note = "Trueno    ·    Rumbo a las islas"
	low.eye = Vector3(-21,79,12)
	low.end_eye = Vector3(-18,77.5,8)
	low.target = Vector3(1,74.95,0)
	low.end_target = low.target
	low.fov = 36.
	var back := crossing.shots[0].duplicate() as FilmShot
	back.track = &"silencio"
	back.seconds = LEAD_IN[&"silencio"] + 6.5
	back.caption = "Más tarde    /    De regreso"
	back.note = "Trueno    ·    Rumbo al continente"
	var three := FilmShot.new()
	three.track = &"alivio"
	three.caption = back.caption
	three.note = "Trueno    ·    Rumbo al continente"
	three.eye = Vector3(-39,94,-28)
	three.end_eye = Vector3(-35,90,-25)
	three.target = Vector3(0,73,0)
	three.end_target = three.target
	three.fov = 39.
	var sequence := FilmSequence.new()
	sequence.stage = preload("res://tests/voces/Rasante.tscn")
	sequence.over_sea = true
	sequence.speed_mps = crossing.speed_mps
	sequence.ambient = preload("res://assets/audio/aire.ogg")
	sequence.gain_db = -11.
	sequence.shots.assign([low,back,three])
	return sequence

func _play(sequence: FilmSequence) -> void:
	film = MissionFilm.new()
	add_child(film)
	film.begin(sequence,mission,sea,Campaign.DEFAULTS)
	film.finished.connect(_advance)
	if sequence.over_sea:
		var duration := 0.
		for shot in sequence.shots:
			duration += film.shot_length(shot)
		var volume := film.ambience.volume_db
		film.ambience.volume_db = -60.
		mix = film.create_tween()
		mix.tween_property(film.ambience,"volume_db",volume,.38)
		mix.tween_interval(duration-.88)
		mix.tween_property(film.ambience,"volume_db",-60.,.5)

func _advance() -> void:
	if film.sequence.over_sea:
		_finish()
		return
	film.stop()
	remove_child(film)
	film.queue_free()
	_play(_flight())

func _finish() -> void:
	set_process_unhandled_input(false)
	film.stop()
	# A paso fijo el mezclador sigue en tiempo real, como en TruenoSmoke.
	if DisplayServer.get_name() == "headless":
		var drain := Time.get_ticks_msec()+260
		while Time.get_ticks_msec() < drain:
			await get_tree().process_frame
	get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if OS.has_feature("movie"):
		return
	if event.is_action_pressed(&"switch_presentation"):
		film.toggle_portraits()
	elif event.is_action_pressed(&"film_pause"):
		film.set_paused(not film.paused)
		if mix and mix.is_valid():
			if film.paused:
				mix.pause()
			else:
				mix.play()
	elif event.is_action_pressed(&"film_skip"):
		_advance()
	elif event.is_action_pressed(&"ui_cancel"):
		_finish()
