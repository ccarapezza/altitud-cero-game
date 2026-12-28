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
@export var wheels_m := PackedVector3Array()
@export_group("Ficha de vuelo")
@export var service: String
@export var facts: Dictionary[String,String] = {}
@export var diagrams: Array[AircraftDiagram] = []

func has_sheet() -> bool:
	if not exterior or diagrams.is_empty():
		return false
	for diagram in diagrams:
		if not diagram or diagram.direction.is_zero_approx() or diagram.height_m<=0.:
			return false
	return true

func loadout(key: StringName) -> WeaponLoadout:
	for kit in loadouts:
		if kit and kit.id == key:
			return kit
	return null
