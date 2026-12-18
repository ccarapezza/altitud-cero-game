class_name ReferenceField
extends Node3D
## Objetos de referencia para juzgar el FEEL: boyas que pasan (sensación de velocidad y de altura).
## Cubren un corredor sobre el eje X (de `x_from` a `x_to`) y `z_half` a cada lado; quien arma la escena
## lo estira hasta donde haga falta. Son UN solo draw call (MultiMesh), así que el largo no cuesta.

const BUOY_SPACING := 120.0

var x_from := -480.0
var x_to := 480.0
var z_half := 480.0


func _ready() -> void:
	_build_buoys()
	# Los buques los pone la misión a través del CombatSystem (enemy_ship.gd). Ver src/combat/.


func _build_buoys() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.2
	cyl.bottom_radius = 1.8
	cyl.height = 7.0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.9, 0.35, 0.15)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.5, 0.2)
	m.emission_energy_multiplier = 0.5
	cyl.material = m

	var ix0 := floori(x_from / BUOY_SPACING)
	var ix1 := ceili(x_to / BUOY_SPACING)
	var iz1 := floori(z_half / BUOY_SPACING)
	var spots: Array[Vector3] = []
	for gx: int in range(ix0, ix1 + 1):
		for gz: int in range(-iz1, iz1 + 1):
			# pseudo-aleatorio determinista para que no sea una grilla perfecta
			var h := absi((gx * 73856093) ^ (gz * 19349663))
			@warning_ignore("integer_division")
			var jitter := Vector3(float(h % 50) - 25.0, 0.0, float((h / 50) % 50) - 25.0)
			spots.append(Vector3(float(gx) * BUOY_SPACING, 2.0, float(gz) * BUOY_SPACING) + jitter)

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = cyl
	mm.instance_count = spots.size()
	for i: int in range(spots.size()):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, spots[i]))
	var field := MultiMeshInstance3D.new()
	field.multimesh = mm
	add_child(field)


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
