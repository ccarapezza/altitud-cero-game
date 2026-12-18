class_name MissionDef
extends Resource
## Una salida de observación. Las distancias se expresan en metros.

@export var id: StringName
@export var title: String
@export var callsign: StringName
@export var date: String
@export var station: String
@export var unit: String
@export_multiline var brief: String
@export var airframe: Airframe
@export var loadout: StringName
@export var configuration: String
@export var vessel: PackedScene
@export var dialogue: Script
@export_multiline var record: String
@export_multiline var testimony: String
@export var source: String
@export var archive_title: String
@export var memories: Array[AircrewMemory] = []
@export_group("Recorrido")
@export var start_height := 300.0
@export var descent_at := 3660.0
@export var report_at := 8600.0
@export var vessel_at := 12100.0
@export var observation_height := 135.0
@export var return_height := 180.0
@export var home_leg := Vector2(4740, 1350)
@export var wait_seconds := 5.0
