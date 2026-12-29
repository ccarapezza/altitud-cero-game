extends Node
## Vistas del inventario de arte. El visor HTML usa una sola hoja por modelo
## para que también funcione desde el explorador de archivos, sin servidor.
const OUTPUT := "res://docs/estudio/modelos/"
const SIZE := Vector2i(960,600)
const SIDE := 4
const ACTOR := preload("res://src/world/hangar_actor.gd")
const MECHANIC := preload("res://src/world/hangar_mechanic.gd")
const ROSTER := preload("res://data/campaign/trueno_1982_reparto.tres")
const SCENES := {
	"a4b":"A4B", "sue":"SuperEtendard", "formosa":"ships/Formosa", "neptune":"Neptune",
	"ficha":"NavalContact", "naval":"NavalCrew", "brp":"weapons/BRP", "ter":"weapons/TER",
	"ensayo":"weapons/LabStore", "tren":"SuperEtendard"
}
var view := SubViewport.new()
var cam := Camera3D.new()
var errors := 0

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("Usá el motor con salida gráfica para renderizar las vistas.")
		get_tree().quit(1)
		return
	view.size = SIZE
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	view.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("cbddea")
	env.ambient_light_energy = .76
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	cam.environment = env
	_light(Vector3(-33,27,0),Color("ffefd8"),1.75)
	_light(Vector3(-29,-60,0),Color("c7e3ff"),.84)
	_light(Vector3(-36,153,0),Color("dfefff"),1.7)
	_render.call_deferred()

func _light(angle: Vector3, tone: Color, strength: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_energy = strength
	light.light_color = tone
	view.add_child(light)

func _render() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var jobs := {}
	for folder in ["assets/models","assets/models/tripulacion","tests/personal"]:
		var prefix := "" if folder=="assets/models" else "elenco-" if folder.ends_with("tripulacion") else "prueba-"
		for file in DirAccess.get_files_at("res://"+folder):
			if file.ends_with(".glb"):
				jobs[prefix+file.get_basename()] = "res://"+folder+"/"+file
	for key: String in SCENES:
		jobs[key] = "res://scenes/"+SCENES[key]+".tscn"
	jobs["paracaidas"] = ""
	jobs["buque-lab"] = ""
	jobs["mecanicos"] = ""
	var only := OS.get_cmdline_user_args()
	for key: String in jobs:
		if only.is_empty() or only.has(key):
			await _capture(key,jobs[key])
	get_tree().quit(1 if errors else 0)

func _model(id: String, path: String) -> Node3D:
	if id=="mecanicos":
		var mechanic := MECHANIC.new()
		view.add_child(mechanic)
		mechanic.setup(load(ROSTER.aircraft(0).member.body),MECHANIC.Job.CROSS,Vector3.ZERO,0,0.,0,.5)
		mechanic.rig.reset_bone_poses()
		return mechanic
	if id.begins_with("elenco-") or id.begins_with("prueba-"):
		var figure := ACTOR.new()
		view.add_child(figure)
		var mark := CrewPlace.new()
		figure.add_child(mark)
		var base := load(path) as PackedScene if id.begins_with("prueba-") else null
		if not figure.setup(ROSTER.at(id.get_slice("-",1)),mark,base):
			push_error(str(figure.issues))
			errors += 1
		figure.rig.reset_bone_poses()
		for node in figure.get_children():
			if node is MeshInstance3D:
				node.hide()
		return figure
	if id=="paracaidas":
		var chute := BrakeChute.new()
		view.add_child(chute)
		chute.unfold(1.)
		return chute
	if id=="buque-lab":
		var ship := EnemyShip.new()
		view.add_child(ship)
		ship.setup(Vector3.ZERO,null,null,preload("res://data/combat_tuning.tres"))
		ship.get_child(-1).hide()
		return ship
	var body := (load(path) as PackedScene).instantiate() as Node3D
	view.add_child(body)
	if body is JetExterior:
		body.power = 0.
		body.reduce_motion = true
		body.exhaust.hide()
	if id=="tren":
		var fittings := FlightFittings.new()
		fittings.fit(body,preload("res://data/campaign/sue.tres"))
		fittings.pose(1.,1.)
		fittings.probe.show()
	if id=="casco":
		CrewModel.finish_helmet(body,Color("d9d8d1"))
	if id=="kc130":
		var coating := ShaderMaterial.new()
		coating.shader = preload("res://shaders/hercules.gdshader")
		for part in body.get_children():
			if part is MeshInstance3D and part.mesh.surface_get_name(0)=="Chapa":
				part.material_override = coating
	return body

func _points(node: Node3D, pts: PackedVector3Array) -> void:
	if not node.visible:
		return
	if node is MeshInstance3D and node.mesh:
		# Usar los vértices para que las alas no dejen grandes márgenes al girar.
		for i in node.mesh.get_surface_count():
			var vertices: PackedVector3Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			pts.append_array(node.global_transform*vertices)
	for child in node.get_children():
		if child is Node3D:
			_points(child,pts)

func _frame(pts: PackedVector3Array, yaw: float, pitch: float) -> void:
	var axes := Basis(Vector3.UP,yaw)*Basis(Vector3.RIGHT,-pitch)
	var points := Transform3D(axes.transposed(),Vector3.ZERO)*pts
	var bounds := AABB(points[0],Vector3.ZERO)
	for p in points:
		bounds = bounds.expand(p)
	var span := maxf(bounds.size.y,bounds.size.x*SIZE.y/SIZE.x)
	var distance := span+bounds.size.z
	cam.size = 1.13*span
	cam.near = span*.02
	cam.far = distance*2.5
	cam.transform = Transform3D(axes,axes*(bounds.get_center()+distance*Vector3.BACK))

func _capture(id: String, path: String) -> void:
	var body := _model(id,path)
	body.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	var pts := PackedVector3Array()
	_points(body,pts)
	if pts.is_empty():
		push_error("Sin geometría visible en "+id)
		errors += 1
		body.free()
		return
	var person := id.begins_with("elenco-") or id.begins_with("prueba-") or id.begins_with("personal_") or id.begins_with("radio_") or id in ["naval","mecanicos"]
	var angle := 15. if person else 31.
	var elevation := 4. if person else 18.
	if id in ["a4b","sue","kc130","neptune"]:
		elevation = 22.
	if id=="tren":
		elevation = -15.
	if id in ["formosa","ficha","mercante","ter","brp"]:
		angle = 23.
	if id in ["costa","hangar"]:
		elevation = 34.
	var atlas := Image.create_empty(SIZE.x*SIDE,SIZE.y*SIDE,false,Image.FORMAT_RGBA8)
	for i in SIDE*SIDE:
		_frame(pts,deg_to_rad(angle)+TAU*i/(SIDE*SIDE),deg_to_rad(elevation))
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
		await RenderingServer.frame_post_draw
		var image := view.get_texture().get_image()
		image.convert(Image.FORMAT_RGBA8)
		atlas.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(i%SIDE,floori(i/float(SIDE)))*SIZE)
		if i==0:
			image.resize(384,240,Image.INTERPOLATE_LANCZOS)
			if image.save_webp(OUTPUT+id+".webp",true,.92)!=OK:
				errors += 1
	if atlas.save_webp(OUTPUT+id+"-giro.webp",true,.91)!=OK:
		errors += 1
	print("Vistas de ",id)
	body.free()
