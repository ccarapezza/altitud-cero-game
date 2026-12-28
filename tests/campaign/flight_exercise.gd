extends Node
## Acceso directo con F6. Comparte el catálogo y la salida de la portada.
@export var departure: MissionDef

func _ready() -> void:
	_fly.call_deferred()

func _fly() -> void:
	var game := get_parent() as Campaign
	var index := game.missions.find(departure)
	if index < 0 or not departure.free_flight:
		push_error("El ensayo necesita una salida de vuelo libre del catálogo.")
		return
	game.select_mission(index)
	game.choose(&"launch")
