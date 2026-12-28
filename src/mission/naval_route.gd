class_name NavalRoute
extends Resource
## Medidas y tiempos de juego. Ningún eco se identifica en el instrumento.
@export var field: RunwayProfile
@export var climb_m := 540.
@export var ingress_m := 10400.
@export var final_m := 9200.
@export var return_m := 5800.
@export var outward_cost := .09
@export var inward_cost := .115
@export var crossing_cost := .065
## Banda del desafío en el juego, en metros sobre el mar.
@export var search_band_m := Vector2(180,360)
@export var sweep_s := 3.4
@export var exposure_s := 58.
@export var stale_s := 26.
@export var search_s := 178.
@export var gap_m := 2700.
@export var delay_s := 2.4
@export var weather := .82
## Centro aproximado del sector comunicado, en coordenadas del visor.
@export var reference := Vector2(.4,-.47)
@export var echoes := PackedVector3Array()
@export var focus := 0
@export var wing_focus := 0
@export var return_scene: FilmSequence
@export var bridge_scene: FilmSequence
@export var meeting: FilmSequence
@export var passage: FilmSequence
@export var approach: FilmSequence

func valid() -> bool:
	for scene in [meeting,passage,approach,return_scene,bridge_scene]:
		if not scene or not scene.playable():
			return false
	return field and field.valid() and climb_m > field.elevation_m and ingress_m > 0. and final_m > 0. \
		and search_band_m.y > search_band_m.x and return_m > 0. and sweep_s > 0. and exposure_s > sweep_s*2. and stale_s > delay_s \
		and focus >= 0 and focus < echoes.size() and wing_focus >= 0 and wing_focus < echoes.size() \
		and weather >= 0. and weather <= 1. and outward_cost >= 0. and crossing_cost >= 0. and inward_cost >= 0. \
		and delay_s > 0. and search_s > sweep_s*2. and gap_m > 0.
