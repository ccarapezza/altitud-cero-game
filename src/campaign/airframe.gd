class_name Airframe
extends Resource
## Datos de catálogo, sin estado del intento. Las mallas se autoran en metros.

@export var id: StringName
@export var designation: String
@export var exterior: PackedScene
@export var flight: FlightTuning
@export var loadouts: Array[StringName] = []
## Punta de la lanza en las coordenadas locales del modelo en metros.
@export var probe_m := Vector3.ZERO
