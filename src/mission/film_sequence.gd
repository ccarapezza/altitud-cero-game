class_name FilmSequence
extends Resource
## Un escenario independiente o un plano sobre el entorno de vuelo activo.
@export var stage: PackedScene
@export var shots: Array[FilmShot] = []
@export var ambient: AudioStream
@export var in_person := false
@export_range(-60.,0.,.5) var gain_db := -15.
@export var over_sea := false
@export var altitude_offset_m := 0.
@export var speed_mps := 0.

func playable() -> bool:
	return stage != null and not shots.is_empty() and not shots.has(null)
