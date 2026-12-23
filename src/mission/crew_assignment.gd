class_name CrewAssignment
extends Resource
## Un puesto del guion en esta salida. El índice de avión sigue la formación.
@export var slot: StringName
@export var member: CrewMember
@export var callsign: String
@export var duty: String
@export var registration: String
@export_range(-1,15) var aircraft := -1
@export var ground: FlightKit
@export var flight: FlightKit

func speaker() -> RadioRole:
	var role := RadioRole.new()
	role.id = slot
	role.voice = member.voice
	role.badge = callsign
	role.location = duty if registration.is_empty() else duty+"   /   "+registration
	role.avatar = member.avatar
	role.cutout = member.portrait
	return role
