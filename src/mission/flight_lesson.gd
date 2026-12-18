class_name FlightLesson
extends Resource
## Una ventana de práctica sobre el eje de ingreso. No bloquea la navegación.
enum Task { BANK_AND_LEVEL, THROTTLE, LOW_PASS }
@export var task: Task
@export var title: String
@export var start_m: float
@export var end_m: float
@export var minimum: float
@export var maximum: float
@export var hold_s := 2.
@export var track: StringName

func accepts(plane: Aircraft) -> bool:
	match task:
		Task.BANK_AND_LEVEL:
			return absf(plane.bank_deg()) < 6. and absf(plane.velocity.y)*plane.tuning.meters_per_unit < 5.
		Task.THROTTLE:
			return plane.throttle*100. >= minimum and plane.throttle*100. <= maximum
		Task.LOW_PASS:
			return plane.altitude_m() >= minimum and plane.altitude_m() <= maximum and absf(plane.bank_deg()) < 12. and absf(plane.velocity.y)*plane.tuning.meters_per_unit < 4.
	return false
