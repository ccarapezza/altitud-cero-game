class_name CrewModel
extends RefCounted
## Materiales por instancia. No escribir en el GLB compartido.
const TWILL := preload("res://assets/textures/sarga.png")
const LEATHER := preload("res://assets/textures/cuero.png")

static func tint(mesh: MeshInstance3D, index: int, tone: Color) -> void:
	var paint := mesh.mesh.surface_get_material(index).duplicate() as StandardMaterial3D
	paint.albedo_color *= tone
	mesh.set_surface_override_material(index,paint)

## La mesa y los dos pilotos comparten acabados y UV, con un tinte por puesto.
static func finish_helmet(root: Node3D, tone: Color) -> void:
	var shell := root.get_node("Casco") as MeshInstance3D
	var visor := root.get_node("Visor") as MeshInstance3D
	var coating := ShaderMaterial.new()
	coating.shader = preload("res://shaders/casco.gdshader")
	coating.set_shader_parameter(&"esmalte",preload("res://assets/textures/esmalte_casco.png"))
	coating.set_shader_parameter(&"tinte",tone)
	coating.set_shader_parameter(&"trama",TWILL)
	coating.set_shader_parameter(&"cuero",LEATHER)
	shell.material_override = coating
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/visor_casco.gdshader")
	glass.set_shader_parameter(&"roces",preload("res://assets/textures/esmalte_casco.png"))
	visor.material_override = glass

static func fabric_color(kit: FlightKit) -> Color:
	return Color(kit.cloth.x,kit.cloth.y,kit.cloth.z).linear_to_srgb()

static func dress(rig: Skeleton3D, kit: FlightKit) -> PackedStringArray:
	var issues := PackedStringArray()
	# El cuerpo y las piezas de volumen proyectan la silueta. Los detalles
	# coplanares ya reciben sombra del cuerpo y la oclusión del tejido.
	for mesh in rig.get_children():
		if mesh is MeshInstance3D and mesh.name not in [&"Cabello",&"Uniforme",&"Borceguis",&"Piel",
				&"Manos",&"Casco",&"Chaleco",&"Guantes"]:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var suit := rig.get_node_or_null("Uniforme") as MeshInstance3D
	if not suit:
		issues.append("Uniforme")
		return issues
	var fabric := suit.mesh.surface_get_material(0) as StandardMaterial3D
	var gear := rig.get_node_or_null("Equipo") as MeshInstance3D
	var twill: bool = gear and (gear.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2)!=0
	if fabric.ao_texture and fabric.normal_texture:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/indumentaria.gdshader")
		material.set_shader_parameter(&"tejido",fabric.albedo_texture)
		material.set_shader_parameter(&"pliegues",fabric.normal_texture)
		material.set_shader_parameter(&"oclusion",fabric.ao_texture)
		material.set_shader_parameter(&"con_sarga",twill)
		material.set_shader_parameter(&"trama",TWILL)
		material.set_shader_parameter(&"cuero",LEATHER)
		material.set_shader_parameter(&"tono",kit.cloth)
		material.set_shader_parameter(&"desgaste",kit.wear)
		material.set_shader_parameter(&"servicio",kit.garment==FlightKit.Garment.JACKET)
		material.set_shader_parameter(&"impermeable",kit.garment==FlightKit.Garment.IMMERSION)
		suit.material_override = material
	if twill:
		for part in ["Equipo","Correaje","Proteccion","Mameluco","Campera"]:
			var mesh := rig.get_node_or_null(part) as MeshInstance3D
			if not mesh:
				continue
			var trim := ShaderMaterial.new()
			trim.shader = preload("res://shaders/equipo_trueno.gdshader")
			trim.set_shader_parameter(&"atlas",(mesh.mesh.surface_get_material(0) as StandardMaterial3D).albedo_texture)
			trim.set_shader_parameter(&"trama",TWILL)
			trim.set_shader_parameter(&"cuero",LEATHER)
			trim.set_shader_parameter(&"tono",Vector3.ONE if part=="Correaje" else kit.cloth)
			mesh.material_override = trim
	var parts := kit.parts()
	if rig.has_node("Mameluco"):
		parts[&"Mameluco"] = kit.garment in [FlightKit.Garment.FLIGHT_SUIT,FlightKit.Garment.GROUND]
		parts[&"Tiradores"] = parts[&"Mameluco"]
	elif rig.has_node("Campera") and kit.garment!=FlightKit.Garment.JACKET:
		issues.append("Mameluco")
	for part: StringName in parts:
		var node := rig.get_node_or_null(NodePath(part)) as MeshInstance3D
		var enabled: bool = true if parts[part] else false
		if not node:
			if enabled:
				issues.append(part)
			continue
		node.visible = enabled
		if enabled and part==&"Panuelo":
			var silk := ShaderMaterial.new()
			silk.shader = preload("res://shaders/panuelo.gdshader")
			silk.set_shader_parameter(&"trama",TWILL)
			silk.set_shader_parameter(&"tinte",kit.scarf_color)
			node.material_override = silk
		if enabled and parts[part] is Texture2D:
			# Conservar la curva de la manga y el calado del bordado.
			node.lod_bias = 8.
			var patch := StandardMaterial3D.new()
			patch.albedo_texture = parts[part]
			patch.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			patch.alpha_scissor_threshold = .47
			patch.cull_mode = BaseMaterial3D.CULL_DISABLED
			patch.roughness = .84
			if part==&"Pecho" and kit.garment==FlightKit.Garment.JACKET:
				patch.roughness = .46
				patch.metallic = .42
			node.material_override = patch
		if part==&"Casco" and enabled:
			finish_helmet(rig,kit.shell)
	for part in ["Cabello","Mechones","Manos","Visor"]:
		var node := rig.get_node_or_null(part) as MeshInstance3D
		if node:
			match part:
				"Manos":
					node.visible = not kit.gloves
				"Visor":
					node.visible = kit.helmet
				_:
					node.visible = not kit.helmet
	if kit.garment==FlightKit.Garment.JACKET and not rig.has_node("Campera"):
		issues.append("Campera")
	return issues
