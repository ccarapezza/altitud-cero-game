extends Node
## Generar el retrato del oficial en Godot con el cuerpo que usa la campaña.
## godot --path . --audio-driver Dummy res://tools/Silueta.tscn
const CAST := preload("res://data/campaign/trueno_reparto.tres")
const Studio := preload("res://tests/personal/vestuario.gd")
const SIZE := 576

func _ready() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(SIZE,SIZE)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(viewport)
	var studio := Studio.new()
	viewport.add_child(studio)
	studio.display(CAST.at(&"jefe"))
	var actor := studio.figure
	# Bajar ambos brazos para que los hombros entren en la celda cuadrada.
	for side: String in ["l","r"]:
		var joint := actor.rig.find_bone("upperarm_"+side)
		actor.rig.set_bone_pose_rotation(joint,Quaternion(Vector3.FORWARD,.67 if side=="l" else -.67))
	var eyes := actor.rig.get_node("Ojos") as MeshInstance3D
	var center := eyes.get_aabb().get_center()
	var target := Vector3(0.,center.y-.081,.053)
	studio.camera.position = target+Vector3(-.385,.016,.91)
	studio.camera.look_at(target)
	var sheet := Image.create_empty(2*SIZE,2*SIZE,false,Image.FORMAT_RGBA8)
	var speech: Array[float] = [.0,.39,.88,.0]
	var eyelids := actor.face.find_blend_shape_by_name(&"Parpadeo")
	for pose in 4:
		var blink := 1. if pose==3 else 0.
		actor.face.set_blend_shape_value(eyelids,blink)
		actor.expression.perform(center+Vector3(.12,.0,1.4),null,.0,speech[pose],blink,1.)
		for i in 6:
			await RenderingServer.frame_post_draw
		var frame := viewport.get_texture().get_image()
		frame.convert(Image.FORMAT_RGBA8)
		var origin := Vector2i(pose%2,pose>>1)*SIZE
		sheet.blit_rect(frame,Rect2i(0,0,SIZE,SIZE),origin)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await get_tree().process_frame
	viewport.queue_free()
	await get_tree().process_frame
	var result := sheet.save_png("res://assets/textures/hangar/oficial.png")
	get_tree().quit(0 if result==OK else 1)
