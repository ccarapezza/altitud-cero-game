class_name AircraftCallout
extends Resource
## Punto de la lámina en metros locales. En la sonda, los cañones y las
## cargas, offset_m es relativo al anclaje que se usa durante el vuelo.
enum Anchor { BODY, PROBE, MUZZLE, STORE }

@export var title: String
@export_multiline var text: String
@export var anchor := Anchor.BODY
@export var index := 0
@export var offset_m := Vector3.ZERO
## Vacío si la explicación es común a todas las configuraciones.
@export var loadout: StringName
## Desvíos opcionales desde el punto proyectado, en la lámina de 1920 × 1080.
## Sirven para pasar alrededor de otra pieza antes de ir al margen.
@export var guides := PackedVector2Array()

func location(probe_m: Vector3, kit: WeaponLoadout) -> Vector3:
	if not loadout.is_empty() and (not kit or loadout != kit.id):
		return Vector3.INF
	match anchor:
		Anchor.PROBE:
			return Vector3.INF if probe_m.is_zero_approx() else probe_m+offset_m
		Anchor.MUZZLE, Anchor.STORE:
			if not kit:
				return Vector3.INF
			var mounts := kit.muzzles_m if anchor == Anchor.MUZZLE else kit.stations_m
			return mounts[index]+offset_m if index>=0 and index<mounts.size() else Vector3.INF
	return offset_m
