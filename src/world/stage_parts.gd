class_name StageParts
extends RefCounted
## Piezas intercambiables en metros para los ensayos de escala y encuadre.
static func box(parent: Node3D, at: Vector3, extent: Vector3, paint: Color, lit := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = extent
	var mat := StandardMaterial3D.new()
	mat.albedo_color = paint
	mat.roughness = .83
	if lit:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shape.material = mat
	part.mesh = shape
	part.position = at
	parent.add_child(part)
	return part

static func block_letter(parent: Node3D, at: Vector3, value: String, px: float, paint: Color) -> Label3D:
	var label := Label3D.new()
	label.text = value
	label.pixel_size = px
	label.font_size = 62
	label.modulate = paint
	label.outline_size = 0
	label.position = at
	parent.add_child(label)
	return label
