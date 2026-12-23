class_name CrewPlace
extends Marker3D
## Marca escénica. Los apoyos están en metros locales, mirando hacia +Z.
@export var slot: StringName
@export var listener: StringName
@export var confidant: StringName
@export var lean := .19
@export var right := Vector3(-.22,1.099,.394)
@export var left := Vector3(.18,1.099,.439)
## Dirección sobre la mesa. La inclinación depende del apoyo de la mano.
@export var right_direction := Vector3(.46,0.,1.)
@export var left_direction := Vector3(-.16,0.,1.)
## Arco de los dedos derecho e izquierdo. 0 carga el peso y 2 marca la carta.
@export var finger_curl := Vector2(.83,.11)
@export var on_helmet := false
@export var helmet: Node3D
@export_group("Salida")
## X, Z y rumbo en grados de cada pisada en el sistema de la mesa.
@export var footprints := PackedVector3Array()
@export var left_first := true
@export_range(.32,.8,.01) var step_seconds := .49
@export var delay := 0.
