extends Node
## F6. Ensayo de los dos encuentros en el hangar, sin guardar una partida.
## -- --parte abre directamente la mañana del 2 de mayo.
const MISSION := preload("res://data/campaign/trueno.tres")
var sea := SouthAtlantic.new()
var film: MissionFilm
var settings := Campaign.load_settings()

func _ready() -> void:
	add_child(sea)
	sea.set_airframe(MISSION.airframe)
	_show(OS.get_cmdline_user_args().has("--parte"))

func _show(debrief: bool) -> void:
	var portraits := film and film.portraits_only
	if film:
		film.stop()
		remove_child(film)
		film.queue_free()
	film = MissionFilm.new()
	add_child(film)
	if debrief:
		film.remaining_stores = PackedInt32Array([0,0,0,3])
	film.begin(MISSION.strike.debrief if debrief else MISSION.briefing,MISSION,sea,settings)
	if portraits:
		film.toggle_portraits()
	film.finished.connect(_advance)

func _advance() -> void:
	if film.sequence == MISSION.briefing:
		_show(true)
	else:
		get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"switch_presentation"):
		film.toggle_portraits()
	elif event.is_action_pressed(&"film_pause"):
		film.set_paused(not film.paused)
	elif event.is_action_pressed(&"film_skip"):
		_advance()
	elif event.is_action_pressed(&"ui_cancel"):
		get_tree().quit()
