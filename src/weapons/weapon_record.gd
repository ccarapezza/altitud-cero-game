class_name WeaponRecord
extends RefCounted
## Un registro por actor e intento. Un contacto no implica una detonación.
var releases := 0
var dropped := 0
var rounds := 0
var bomb_hits := 0
var gun_hits := 0
var splashes := 0
var detonations := 0
var missiles := 0

func fired(kind: StringName, count: int) -> void:
	if kind == &"exocet":
		missiles += count
	elif kind == &"bomb":
		releases += 1
		dropped += count
	elif kind == &"cannon":
		rounds += count

func contact(kind: StringName, hull: bool, exploded: bool) -> void:
	if kind == &"bomb":
		if hull:
			bomb_hits += 1
		else:
			splashes += 1
		if exploded:
			detonations += 1
	elif kind == &"cannon" and hull:
		gun_hits += 1

func snapshot() -> Dictionary:
	return {"missiles":missiles,"releases":releases,"dropped":dropped,"rounds":rounds,"bomb_hits":bomb_hits,
		"gun_hits":gun_hits,"splashes":splashes,"detonations":detonations}
