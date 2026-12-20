class_name ShipDefinition
extends Resource
## Dimensiones en metros. Resistencia y tiempos de juego editables por buque.
@export var length_m := 159.
@export var beam_m := 22.84
@export_range(1.,100.) var strength := 5.
@export_range(1.,100.) var break_at := 2.
@export_range(1.,60.) var sink_seconds := 7.
@export var sink_depth_m := 42.
