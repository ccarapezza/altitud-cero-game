class_name RunwayProfile
extends Resource
## Coordenadas locales en metros. El origen de la pista es el umbral de salida.
@export var length_m := 3200.
@export var width_m := 65.
@export var elevation_m := 18.
@export var shoulder_m := 1300.
@export var surface: PackedScene

func valid() -> bool:
	return length_m > 800. and width_m > 12. and elevation_m > 8. and shoulder_m > 50. and surface != null

func land(p: Vector3) -> bool:
	return p.x >= -shoulder_m and p.x <= length_m+shoulder_m and absf(p.z) <= shoulder_m

func paved(p: Vector3) -> bool:
	return p.x >= 0. and p.x <= length_m and absf(p.z) <= width_m*.5
