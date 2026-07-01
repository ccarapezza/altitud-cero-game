extends Node
## GameState (autoload) — estado global persistente del juego: progreso de campaña,
## Sunken Cash, avión/piloto seleccionado, settings. Único singleton de ESTADO.
## Patrón: ver skill game-design-patterns. Lógica de sistemas NO va acá.

var sunken_cash: int = 0
var current_mission: int = 1
var selected_aircraft: StringName = &"a4_skyhawk"
var selected_pilot: StringName = &"carballo"
var unlocked_aircraft: Array[StringName] = [&"a4_skyhawk"]

## Reinicia el estado de una corrida (no el progreso de meta).
func reset_run() -> void:
	pass
