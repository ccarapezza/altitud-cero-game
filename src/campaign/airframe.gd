class_name Airframe
extends Resource
## Datos de catálogo, sin estado del intento. Las mallas se autoran en metros.

@export var id: StringName
@export var designation: String
@export var exterior: PackedScene
@export var flight: FlightTuning
@export var loadouts: Array[WeaponLoadout] = []
## Punta de la lanza en las coordenadas locales del modelo en metros.
@export var probe_m := Vector3.ZERO

func loadout(key: StringName) -> WeaponLoadout:
	for kit in loadouts:
		if kit and kit.id == key:
			return kit
	return null
