@tool
extends EditorScenePostImport
## Conservar la caña flexible sin que la pantorrilla arrastre la suela.
## Los pesos coinciden con los del banco de animación en tools/marcha.py.

func _post_import(scene: Node) -> Object:
	var rig := scene.get_node("Skeleton3D") as Skeleton3D
	var boots := rig.get_node("Borceguis") as MeshInstance3D
	var binds := {}
	var rest := {}
	for i in boots.skin.get_bind_count():
		var bone := boots.skin.get_bind_name(i)
		binds[bone] = i
		rest[bone] = rig.get_bone_global_rest(rig.find_bone(bone)).origin
	var fixed := ImporterMesh.new()
	for i in boots.mesh.get_surface_count():
		var arrays := boots.mesh.surface_get_arrays(i)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
		var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
		var stride := indices.size()/points.size()
		weights.fill(0.)
		for j in points.size():
			var p := points[j]
			# Nivelar sólo los tacos de goma que sobresalen bajo el piso.
			points[j].y = maxf(p.y,0.)
			var s := "l" if p.x>0. else "r"
			var ankle: Vector3 = rest["foot_"+s]
			var toe: Vector3 = rest["ball_"+s]
			var top := clampf((p.y-ankle.y*.91)/.11,0.,1.)
			var end := clampf((p.z-toe.z+.036)/.066,0.,1.)
			var k := j*stride
			indices[k] = binds["calf_"+s]
			indices[k+1] = binds["foot_"+s]
			indices[k+2] = binds["ball_"+s]
			weights[k] = top
			weights[k+1] = (1.-top)*(1.-end)
			weights[k+2] = (1.-top)*end
		arrays[Mesh.ARRAY_VERTEX] = points
		arrays[Mesh.ARRAY_BONES] = indices
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		fixed.add_surface(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},boots.mesh.surface_get_material(i))
	fixed.generate_lods(60.,25.,[])
	boots.mesh = fixed.get_mesh()
	return scene
