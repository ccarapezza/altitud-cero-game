class_name WeaponImpact
extends RefCounted
## Efecto de un solo uso, hermano de los proyectiles. Una suelta inerte
## levanta agua o polvo, aunque el casco no reciba daño.

static var _shapes: Dictionary[Vector3, QuadMesh] = {}
static var _fade: Gradient

static func _shape(unit: float, bomb: bool, flash: bool, dust: bool) -> QuadMesh:
	var key := Vector3(unit,float(bomb),2. if flash else float(dust))
	if not _shapes.has(key):
		var drop := QuadMesh.new()
		drop.size = Vector2(1.8,3.8)*unit*(1. if bomb else .27)
		var mist := ShaderMaterial.new()
		mist.shader = preload("res://shaders/contacto.gdshader")
		mist.set_shader_parameter(&"foam",preload("res://assets/textures/rompiente.png"))
		mist.set_shader_parameter(&"flash",flash)
		mist.set_shader_parameter(&"dust",dust)
		drop.material = mist
		_shapes[key] = drop
	return _shapes[key]

static func show_at(parent: Node3D, point: Vector3, unit: float, hull: bool, bomb: bool, blast: bool) -> void:
	var puff := make(point,unit,hull,bomb,blast)
	parent.add_child(puff)
	puff.finished.connect(puff.queue_free)
	puff.emitting = true

static func make(point: Vector3, unit: float, hull: bool, bomb: bool, blast: bool) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.one_shot = true
	puff.emitting = false
	puff.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.position = point
	puff.direction = Vector3.UP
	puff.explosiveness = .94
	puff.spread = 49. if hull else 22.
	puff.lifetime = (1.5 if bomb else .52) if not hull else .37
	puff.amount = 88 if bomb else 10
	var force := (16. if not hull else 9.) if bomb else 7.
	puff.initial_velocity_min = force*.3*unit
	puff.initial_velocity_max = force*unit
	puff.gravity = Vector3(-1.,-18.,.8)*unit
	puff.scale_amount_min = .25
	puff.scale_amount_max = 1.
	if not _fade:
		_fade = Gradient.new()
		_fade.colors = PackedColorArray([Color.WHITE, Color(1.,1.,1.,0.)])
	puff.mesh = _shape(unit,bomb,blast or (hull and not bomb),hull)
	puff.color_ramp = _fade
	return puff
