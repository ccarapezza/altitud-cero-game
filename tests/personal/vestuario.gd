extends Node3D
## Estudio de cuerpo entero. La cámara tiene su propio entorno.
const Actor := preload("res://src/world/hangar_actor.gd")
const VARIANTS := [preload("res://data/personal/equipo/inmersion.tres"),
		preload("res://data/personal/equipo/naranja.tres")]
var camera := Camera3D.new()
var figure: Actor
var mark := CrewPlace.new()
var variants: Array[FlightKit] = []
var index := 0
var subject: CrewAssignment

func _ready() -> void:
	add_child(camera)
	add_child(mark)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#192732")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cfd6e1")
	env.ambient_light_energy = .66
	env.ssao_enabled = true
	env.ssao_radius = .2
	env.ssao_intensity = 2.15
	camera.environment = env
	camera.fov = 32.
	_light(Vector3(-26,39,0),Color("#ffe8cb"),1.92)
	_light(Vector3(-16,-52,0),Color("#d0e4fa"),.56)
	_light(Vector3(-47,-149,0),Color("#f5edde"),2.15)

func _light(angle: Vector3, tint: Color, energy: float) -> void:
	var light := DirectionalLight3D.new()
	light.rotation_degrees = angle
	light.light_color = tint
	light.light_energy = energy
	add_child(light)

func display(post: CrewAssignment) -> void:
	subject = post
	variants.assign([post.ground])
	if post.flight:
		variants.append(post.flight)
		variants.append_array(VARIANTS)
	if figure:
		figure.free()
	figure = Actor.new()
	add_child(figure)
	figure.setup(post,mark)
	figure.rig.reset_bone_poses()
	for mesh in figure.get_children():
		if mesh is MeshInstance3D:
			mesh.hide()
	for mesh in figure.rig.get_children():
		if mesh is MeshInstance3D:
			for channel in mesh.get_blend_shape_count():
				mesh.set_blend_shape_value(channel,0.)
	index = 0
	camera.make_current()

func cycle() -> void:
	index = (index+1)%variants.size()
	var missing := CrewModel.dress(figure.rig,variants[index])
	if not missing.is_empty():
		push_error("Faltan piezas en %s · %s" % [subject.slot,missing])

func frame(angle: Vector2, zoom: float, height: float) -> void:
	var orbit := Basis(Vector3.UP,angle.x)*Basis(Vector3.RIGHT,angle.y)
	camera.transform = Transform3D(orbit,Vector3.UP*height+orbit.z*4.12*zoom)
