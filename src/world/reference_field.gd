class_name ReferenceField
extends Node3D
## Objetos de referencia para juzgar el FEEL: boyas que pasan (sensación de velocidad)
## y un par de buques placeholder (escala + algo a lo que volar cerca/rasante).

const BUOY_GRID := 9          ## NxN boyas
const BUOY_SPACING := 120.0


func _ready() -> void:
	_build_buoys()
	# Los buques ahora los spawnea el CombatSystem (enemy_ship.gd). Ver src/combat/.


func _build_buoys() -> void:
	var half := BUOY_GRID / 2
	for ix in range(-half, half + 1):
		for iz in range(-half, half + 1):
			var gx := int(ix)
			var gz := int(iz)
			# pseudo-aleatorio determinista para que no sea una grilla perfecta
			var h := absi((gx * 73856093) ^ (gz * 19349663))
			var jitter := Vector3(float(h % 50) - 25.0, 0.0, float((h / 50) % 50) - 25.0)
			var pos := Vector3(float(gx) * BUOY_SPACING, 0.0, float(gz) * BUOY_SPACING) + jitter
			_buoy(pos)


func _buoy(pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.8
	cyl.height = 7.0
	mi.mesh = cyl
	mi.position = pos + Vector3(0, 2.0, 0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.35, 0.15)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.2)
	m.emission_energy_multiplier = 0.5
	mi.material_override = m
	add_child(mi)


func _build_ship(pos: Vector3) -> void:
	var ship := Node3D.new()
	ship.position = pos
	add_child(ship)
	var hull := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(22, 4, 7)
	hull.mesh = hb
	hull.position = Vector3(0, 2, 0)
	var hm := StandardMaterial3D.new()
	hm.albedo_color = Color(0.32, 0.36, 0.40)
	hull.material_override = hm
	ship.add_child(hull)
	var tower := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(5, 5, 4)
	tower.mesh = tb
	tower.position = Vector3(-2, 6, 0)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.5, 0.54, 0.58)
	tower.material_override = tm
	ship.add_child(tower)
