class_name RefuelProfile
extends Resource
## Una cita con un cisterna. Unidades SI, +X hacia adelante, +Z a estribor.
## Sólo parámetros compartidos. Cada intento tiene su propio RefuelFlight.

@export var tanker: PackedScene
@export var registration := ""
@export var callsign := "LOCO"
@export var height_m := 3000.
@export var speed_mps := 126.
@export var join_s := 20.
@export var precontact_m := 74.
## Salida de la manguera derecha en el sistema local del cisterna.
@export var socket_m := Vector3(-3.83,.79,14.65)
@export var trail_m := Vector3(-23.,-4.3,0.)
@export_group("Transferencia")
@export_range(.1,1.) var initial_fuel := .7
@export_range(.1,1.) var target_fuel := .98
## Cupo sobre la capacidad del receptor. Un reintento no repone lo gastado.
@export_range(.01,1.) var allotment := .65
@export var transfer_s := 18.
@export var limit_s := 165.
## Cero permite tantas aproximaciones como dé el combustible.
@export_range(0,20) var attempts := 0
@export_group("Dificultad")
@export_range(0.,1.) var assistance := .90
@export_range(0.,2.) var turbulence := .7
@export var capture_m := .47
@export var breakaway_m := 1.50
@export var max_closure_mps := 1.2

func valid() -> bool:
	return tanker != null and tanker.can_instantiate() and not callsign.strip_edges().is_empty() \
		and height_m > 150. and speed_mps > 0. and join_s > 1. and precontact_m > 5. \
		and transfer_s > 0. and limit_s > join_s+transfer_s+6. and attempts >= 0 \
		and initial_fuel > 0. and initial_fuel <= target_fuel and target_fuel <= 1. and allotment > 0. and allotment <= 1. \
		and assistance >= 0. and assistance <= 1. and turbulence >= 0. and turbulence <= 2. \
		and capture_m > 0. and breakaway_m > capture_m and max_closure_mps > 0. \
		and socket_m.z > 5. and trail_m.x < -6.
