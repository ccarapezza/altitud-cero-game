class_name StrikeRoute
extends Resource
## Dos encuentros con el mismo buque. Coordenadas en metros respecto del contacto.
@export var reversal: FilmSequence
@export var debrief: FilmSequence
@export var exit_m := 2700.
@export var second_run_m := 4400.
@export var section_count := 4
@export var abort_s := 12.
@export var regroup_height_m := 110.
## Velocidad escénica sobre el eje de navegación del mercante.
@export_range(0.,12.) var vessel_speed_mps := 2.8

func valid() -> bool:
	return reversal and reversal.playable() and debrief and debrief.playable() \
		and exit_m > 0. and second_run_m > 0. and section_count in [3,4] and abort_s > 0.
