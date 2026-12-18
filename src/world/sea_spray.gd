class_name SeaSpray
extends MultiMeshInstance3D
## Dos abanicos de agua en el lugar de la pasada. Cada muestra ocupa una
## instancia por banda. El shader anima la nube y las gotas sin nodos por gota.

const SPACING_M := 1.4
const CAPACITY := 384
const LIFETIME := .91
const START_M := 26.
var _material := ShaderMaterial.new()
var _previous := Vector3.ZERO
var _remainder := 0.
var _next := 0
var _last := -1.
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_material.shader = preload("res://shaders/estela.gdshader")
	_material.set_shader_parameter(&"foam", preload("res://assets/textures/rompiente.png"))
	material_override = _material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _fan()
	multimesh.instance_count = CAPACITY
	clear(Vector3.ZERO)

func _fan() -> ArrayMesh:
	var quads := SurfaceTool.new()
	quads.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Base, penacho, bruma y gotas. UV2 contiene el índice dentro del abanico.
	for slot in 10:
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE,
				Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
			quads.set_uv(corner)
			quads.set_uv2(Vector2(slot, 0.))
			quads.add_vertex(Vector3(corner.x, corner.y, 0.))
	return quads.commit()

func clear(origin: Vector3) -> void:
	visible = false
	_next = 0
	_last = -1.
	_remainder = 0.
	_previous = origin
	_rng.seed = 1982
	multimesh.visible_instance_count = 0

static func intensity(clearance_m: float) -> float:
	return 1. - smoothstep(3., START_M, clearance_m)

func trail(water: OceanSurface, pose: Transform3D, dt: float, pressure: float) -> void:
	var from := _previous
	_previous = pose.origin
	var path := _previous - from
	path.y = 0.
	var length_m := path.length() * water.meters
	# Un reinicio o un salto de escenario no debe trazar una estela entre ambos.
	if length_m > 80.:
		clear(_previous)
		return
	# Margen para el alabeo y la altura de la cresta al entrar en la banda.
	if pressure > .01 and length_m > .001 and dt > 0. and minf(from.y,_previous.y)*water.meters < START_M + 10.:
		var forward := path.normalized()
		var right := forward.cross(Vector3.UP)
		var axes := Basis(forward, Vector3.UP, right)
		# Espaciado por distancia, independiente de la tasa de cuadros.
		var at := SPACING_M - _remainder
		while at <= length_m:
			var progress := at / length_m
			var birth := water.clock - (1.-progress) * dt
			var center := from.lerp(_previous, progress) - forward * (1.7 / water.meters)
			for side: float in [-1., 1.]:
				var point := center + right * (side * 2.42 / water.meters)
				var sea_m := water.height_m(Vector2(point.x, point.z) * water.meters)
				var clearance := center.y*water.meters + side*pose.basis.z.y*2.85 - sea_m
				var force := pressure * intensity(clearance)
				if force > .012:
					point.y = sea_m / water.meters
					multimesh.set_instance_transform(_next,Transform3D(axes,point))
					multimesh.set_instance_custom_data(_next, Color(birth, force, _rng.randf(), side))
					_next = (_next + 1) % CAPACITY
					multimesh.visible_instance_count = mini(CAPACITY, multimesh.visible_instance_count + 1)
					_last = birth
			at += SPACING_M
		_remainder = fposmod(_remainder + length_m, SPACING_M)
	else:
		_remainder = 0.
	visible = _last >= 0. and water.clock - _last < LIFETIME
	if visible:
		var extent := Vector3.ONE * (330. / water.meters)
		custom_aabb = AABB(_previous-extent,extent*2.)
		_material.set_shader_parameter(&"seconds", water.clock)
		_material.set_shader_parameter(&"meters", water.meters)
	elif _last >= 0.:
		clear(_previous)
