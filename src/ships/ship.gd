class_name DamageableShip
extends Node3D
## El padre sigue las olas. El modelo suma escora, asiento e inundación en metros.
signal struck(zone: int, point_m: Vector3)
signal sunk

@export var profile: ShipDefinition
@onready var model: Node3D = $Modelo
var damage := Vector3.ZERO
var flooding := 0.
var destroyed := false
var _side := 0.
var _parts: Dictionary[MeshInstance3D, TriangleMesh] = {}
var _paint := ShaderMaterial.new()
var _scars := PackedVector4Array([Vector4.ZERO,Vector4.ZERO,Vector4.ZERO])
var _fires: Array[CPUParticles3D] = []

func _ready() -> void:
	_paint.shader = preload("res://shaders/buque.gdshader")
	_paint.set_shader_parameter(&"scar",_scars)
	for child in model.get_children():
		var part := child as MeshInstance3D
		if part:
			part.material_override = _paint
			_parts[part] = part.mesh.generate_triangle_mesh()

## Barrido de un tick. Compara la primera intersección entre todas las piezas visibles.
func intersection(start: Vector3, end: Vector3) -> Variant:
	if destroyed:
		return null
	var a := model.to_local(start)
	var b := model.to_local(end)
	if minf(absf(a.z),absf(b.z)) > profile.beam_m*.5 and a.z*b.z > 0.:
		return null
	var found := false
	var point := b
	for part: MeshInstance3D in _parts:
		if not part.visible or part.get_aabb().intersects_segment(a,point) == null:
			continue
		var hit := _parts[part].intersect_segment(a,point)
		if not hit.is_empty():
			found = true
			point = hit.position
	return point if found else null

func hit_segment(start: Vector3, end: Vector3, amount: float) -> bool:
	if amount <= 0.:
		return false
	var point: Variant = intersection(start,end)
	if point == null:
		return false
	apply_hit(point,amount)
	return true

func apply_hit(point: Vector3, amount: float) -> void:
	if destroyed or amount <= 0.:
		return
	var zone := clampi(floori(3.*(point.x/profile.length_m+.5)),0,2)
	var before := damage[zone]
	damage[zone] += amount
	_side += amount*clampf(point.z/(profile.beam_m*.5),-1.,1.)
	_scars[zone] = Vector4(point.x,point.y,point.z,2.5+damage[zone]*1.4)
	_paint.set_shader_parameter(&"scar",_scars)
	if before == 0.:
		_plume(point,false)
	if before < profile.break_at and damage[zone] >= profile.break_at:
		_plume(point,true)
		_break_gear(point)
	if damage.x+damage.y+damage.z >= profile.strength:
		destroyed = true
		for i in 3:
			if damage[i] < profile.break_at:
				var deck := Vector3((i-1)*profile.length_m*.28,9.,0.)
				_plume(deck,false)
				_plume(deck,true)
				_break_gear(deck)
		EventBus.ship_destroyed.emit(self)
	struck.emit(zone,point)

func _detachable(part: MeshInstance3D) -> bool:
	return part.name.begins_with("Grua") or part.name.begins_with("Palo") or part.name == &"Antenas"

func _break_gear(point: Vector3) -> void:
	var closest: MeshInstance3D
	var distance := INF
	for part: MeshInstance3D in _parts:
		if not part.visible or not _detachable(part):
			continue
		var d := point.distance_to(part.get_aabb().get_center())
		if d < distance:
			closest = part
			distance = d
	if not closest:
		return
	var pivot := Node3D.new()
	pivot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	model.add_child(pivot)
	pivot.position = closest.get_aabb().get_center()
	closest.reparent(pivot)
	_parts.erase(closest)
	var side := 1. if point.z >= 0. else -1.
	var fall := pivot.create_tween().set_parallel()
	fall.tween_property(pivot,"rotation:x",side*2.3,2.)
	fall.tween_property(pivot,"position:z",side*17.,2.)
	fall.tween_property(pivot,"position:y",-18.,2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func _plume(point: Vector3, fire: bool) -> void:
	var puff := smoke(point,fire)
	model.add_child(puff)
	_fires.append(puff)

static func smoke(point: Vector3, fire: bool) -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.position = point
	puff.local_coords = true
	puff.amount = 36 if fire else 22
	puff.lifetime = 1.45 if fire else 4.
	puff.direction = Vector3.UP
	puff.spread = 23.
	puff.initial_velocity_min = 4.
	puff.initial_velocity_max = 8.
	puff.gravity = Vector3(-2.,2.,1.) if fire else Vector3(-3.,3.,1.)
	puff.scale_amount_min = .6
	puff.scale_amount_max = 1.6
	var shape := QuadMesh.new()
	shape.size = Vector2(4.,6.) if fire else Vector2(10.,12.)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/incendio.gdshader")
	mat.set_shader_parameter(&"noise_map",preload("res://assets/textures/oleaje.png"))
	mat.set_shader_parameter(&"flame",fire)
	shape.material = mat
	puff.mesh = shape
	puff.color_ramp = Gradient.new()
	puff.color_ramp.colors = PackedColorArray([Color.WHITE,Color(1.,1.,1.,0.)])
	return puff

func _physics_process(delta: float) -> void:
	if flooding >= 1.:
		return
	if destroyed:
		flooding = minf(1.,flooding+delta/profile.sink_seconds)
	var roll := clampf(_side/profile.strength,-1.,1.)
	var trim := (damage.x-damage.z)/profile.strength
	model.rotation.x = roll*.16 + (1. if roll >= 0. else -1.)*flooding*.81
	model.rotation.z = clampf(trim,-1.,1.)*(.04+.16*flooding)
	model.position.y = -profile.sink_depth_m*flooding*flooding
	for puff in _fires:
		if (model.transform * puff.position).y < -1.:
			puff.emitting = false
	if flooding >= 1.:
		model.hide()
		sunk.emit()
