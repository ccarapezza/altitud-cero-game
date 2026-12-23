class_name BrakeChute
extends MeshInstance3D
## Campana de gajos y suspentes en la misma malla. Su eje sigue el del cuerpo.
static var _canopy: ArrayMesh

func _init() -> void:
	if not _canopy:
		_canopy = _make()
	mesh = _canopy
	cast_shadow = SHADOW_CASTING_SETTING_OFF
	position = Vector3(-.96,0.,0.)
	hide()

func unfold(amount: float) -> void:
	if amount > 0.:
		show()
		var opening := maxf(.01,amount*amount)
		scale = Vector3(amount,opening,opening)

static func _make() -> ArrayMesh:
	var fabric := StandardMaterial3D.new()
	fabric.vertex_color_use_as_albedo = true
	fabric.vertex_color_is_srgb = true
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = .94
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	surface.set_material(fabric)
	surface.set_smooth_group(-1)
	var rings := [Vector2(-1.62,.63),Vector2(-1.89,.58),Vector2(-2.10,.39),Vector2(-2.19,.09)]
	for i in 16:
		var a := Vector3.UP.rotated(Vector3.RIGHT,TAU*i/16.)
		var b := Vector3.UP.rotated(Vector3.RIGHT,TAU*(i+1)/16.)
		surface.set_color(Color("#c6bd99") if i%2==0 else Color("#e5e0c9"))
		for j in rings.size()-1:
			var r: Vector2 = rings[j]
			var s: Vector2 = rings[j+1]
			var left := Vector3.RIGHT*r.x + a*r.y
			var right := Vector3.RIGHT*r.x + b*r.y
			var upper := Vector3.RIGHT*s.x + a*s.y
			var corner := Vector3.RIGHT*s.x + b*s.y
			for point in [left,upper,right,right,upper,corner]:
				surface.add_vertex(point)
		if i%2 == 0:
			surface.set_color(Color("#7f765a"))
			var end := Vector3(-1.62,0.,0.) + a*.63
			var side := a.cross(Vector3.RIGHT)*.009
			for point in [-side,side,end-side,side,end+side,end-side]:
				surface.add_vertex(point)
	surface.generate_normals()
	return surface.commit()
