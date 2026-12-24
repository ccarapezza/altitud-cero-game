class_name WeaponLoadout
extends Resource
## Configuración compartida por los aviones. Coordenadas en metros del exterior,
## +X hacia el morro. Las existencias de cada intento viven en Armament.

@export var id: StringName
@export var tuning: CombatTuning
@export var muzzles_m := PackedVector3Array()
## -1 reserva el cañón sin límite del laboratorio.
@export_range(-1, 999) var rounds_per_gun := 0
@export var rack: PackedScene
@export var store: PackedScene
@export var stations_m := PackedVector3Array()
@export_range(1, 16) var release_count := 1
@export var parachute := false
@export var store_label := "BOMBAS"
@export var missiles := 0

func valid() -> bool:
	if id.is_empty() or not tuning or tuning.proj_life <= 0. or missiles < 0:
		return false
	if muzzles_m.is_empty() != (rounds_per_gun == 0) or rounds_per_gun < -1:
		return false
	if not muzzles_m.is_empty() and (tuning.cannon_cd <= 0. or tuning.cannon_speed <= 0.):
		return false
	if stations_m.is_empty():
		return not store and not rack and not parachute
	return store != null and release_count > 0 and release_count <= stations_m.size() and tuning.bomb_gravity > 0.

## El polígono conserva su separación alar y las cantidades editables con F1.
static func practice(data: CombatTuning, visual: PackedScene, meters: float) -> WeaponLoadout:
	var kit := WeaponLoadout.new()
	kit.id = &"poligono"
	kit.tuning = data
	kit.rounds_per_gun = -1
	kit.muzzles_m.append(Vector3.RIGHT * 4. * meters)
	kit.missiles = data.exocet_stock
	var count := data.bomb_stock
	if count > 0:
		kit.store = visual if visual else preload("res://scenes/weapons/LabStore.tscn")
	for i in count:
		var t := 0. if count == 1 else float(i) / (count - 1) * 2. - 1.
		var z := signf(t) * (.88 + absf(t)*1.91)
		var at := Vector3(-.62,-.88 + absf(z)*.074,z) if visual else Vector3(0.,-.32,t * 1.4)*meters
		kit.stations_m.append(at)
	return kit

## Sin inventario previo se monta la dotación completa. En los dobles sólo
## quedan los primeros puestos, porque Armament suelta desde el último.
func install(model: Node3D, remaining := -1) -> Array[Node3D]:
	var mounts: Array[Node3D] = []
	if rack:
		model.add_child(rack.instantiate())
	var count := stations_m.size() if remaining < 0 else mini(remaining,stations_m.size())
	for i in count:
		var item := store.instantiate() as Node3D
		item.position = stations_m[i]
		model.add_child(item)
		mounts.append(item)
	return mounts
