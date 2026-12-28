extends Node
@export var mode: StringName
func _ready() -> void:
	launch.call_deferred()

func launch() -> void:
	var game := get_parent() as Campaign
	game.select_mission(game.menu.departure_index(&"sheffield"))
	game.mission = game.mission.duplicate() as MissionDef
	game.mission.exercise = mode
	game.choose(&"launch")
