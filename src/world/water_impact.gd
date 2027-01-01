class_name WaterImpact
extends Node3D
## Plano de impacto en el marco horizontal de la trayectoria. El origen es el
## primer contacto con la ola. Dentro de este nodo todas las distancias son metros.

const DURATION := 2.8
const SHARDS := 48
const SPRAY_COUNT := 1280

var camera := Camera3D.new()
var heading := Basis.IDENTITY
var age := 0.
var seconds := 0.
var _reduced := false
var _power := 1.
var _dive := 0.
var _center := Vector3.ZERO
var _water: OceanSurface
var _plume := ShaderMaterial.new()
var _pieces: Array[Fragment] = []
var _chips := MultiMesh.new()

class Fragment:
	var mesh: Node3D
	var initial: Transform3D
	var launch: Vector3
	var spin: Vector3
	var drag: float

	func _init(node: Node3D, velocity: Vector3, rotation: Vector3, resistance: float) -> void:
		mesh = node
		initial = mesh.transform
		launch = velocity
		spin = rotation
		drag = resistance

	func move(t: float) -> void:
		var travel := (1.-exp(-drag*t))/drag
		var offset := launch*travel + Vector3.DOWN*(4.905*t*t)
		var turn := Basis(spin.normalized(),spin.length()*travel)
		mesh.transform = Transform3D(turn*initial.basis,initial.origin+offset)

func begin(player: Aircraft, reduced: bool) -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_reduced = reduced
	_water = player.water
	var meters := player.tuning.meters_per_unit
	var velocity := player.velocity * meters
	_power = lerpf(.58,1.15,smoothstep(55.,245.,velocity.length()))
	_dive = clampf(-velocity.normalized().y,0.,1.)
	var course := velocity.slide(Vector3.UP)
	if course.length_squared() < .01:
		course = Vector3.RIGHT
	course = course.normalized()
	heading = Basis(course,Vector3.UP,course.cross(Vector3.UP))
	transform = Transform3D(heading.scaled(Vector3.ONE/meters),player.contact_m/meters)
	var pose := Transform3D(heading.transposed()*player.orient,
			heading.transposed()*(player.position*meters-player.contact_m))
	_center = pose.origin
	_break_up(player.jet_exterior,pose)
	_splash()
	add_child(camera)
	camera.far = 5200.
	camera.make_current()
	var sound := AudioStreamPlayer.new()
	sound.stream = preload("res://assets/audio/impacto.ogg")
	sound.volume_db = -2.
	add_child(sound)
	sound.play()
	advance(0.)

func _break_up(model: JetExterior, pose: Transform3D) -> void:
	# Las mallas comparten materiales y geometría con el avión de vuelo.
	# Cambiar los pivotes para que cada pieza gire sobre su propio centro.
	var body := Node3D.new()
	body.transform = pose
	add_child(body)
	var forward := (1.-.8*_dive)*_power
	_pieces.append(Fragment.new(body,Vector3(58.*forward,-10.-26.*_dive,0.),
			Vector3(1.2,.25,-2.3),4.1))
	for source: MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		if not source.visible or source == model.exhaust:
			continue
		# Los soportes y las cargas pueden estar en escenas anidadas. Se
		# mantienen en metros locales y se omiten los que ya se soltaron.
		var local := source.transform
		var parent := source.get_parent_node_3d()
		while parent and parent!=model and parent.visible:
			local = parent.transform * local
			parent = parent.get_parent_node_3d()
		if parent!=model:
			continue
		var part := MeshInstance3D.new()
		part.name = source.name
		part.mesh = source.mesh
		part.material_override = source.material_override
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		part.transform = local
		var name_part := String(source.name)
		var launch: Vector3
		var spin: Vector3
		var side := -1. if name_part.ends_with("Babor") else 1.
		if pose.basis.z.z < 0.:
			side = -side
		if name_part.begins_with("Ala") or name_part.begins_with("Aleron"):
			launch = Vector3(29.*forward,11.+side*2.,side*16.)
			spin = Vector3(-side*9.,2.4,4.*side)
		elif name_part.begins_with("Estabilizador") or name_part.begins_with("Elevador"):
			launch = Vector3(12.*forward,12.-side*3.,side*20.)
			spin = Vector3(14.,side*5.,-8.)
		elif name_part in ["Deriva","Timon"]:
			launch = Vector3(7.*forward,17.,-8.)
			spin = Vector3(-4.,5.,7.5)
		elif source.get_parent()!=model:
			side = signf((pose.basis * (local * source.mesh.get_aabb().get_center())).z)
			launch = Vector3(44.*forward,-3.-8.*_dive,side*6.)
			spin = Vector3(-2.*side,1.2,-3.)
		else:
			body.add_child(part)
			continue
		var pivot := Node3D.new()
		var center := part.transform * part.mesh.get_aabb().get_center()
		pivot.transform = pose.translated_local(center)
		part.position -= center
		add_child(pivot)
		pivot.add_child(part)
		launch.y *= _power
		_pieces.append(Fragment.new(pivot,launch,spin,1.1))

	_scatter()

## Los dos lotes propios de la toma, sin avión, cámara ni sonido. Ver EffectWarmup.
func rehearse() -> void:
	camera.free()
	_scatter()
	_splash()

func _scatter() -> void:
	# Astillas secundarias en una única llamada de dibujo.
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#596263")
	metal.metallic = .62
	metal.roughness = .41
	var plate := BoxMesh.new()
	plate.size = Vector3(.52,.056,.24)
	plate.material = metal
	_chips.transform_format = MultiMesh.TRANSFORM_3D
	_chips.mesh = plate
	_chips.instance_count = SHARDS
	var fragments := MultiMeshInstance3D.new()
	fragments.multimesh = _chips
	fragments.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(fragments)

func _splash() -> void:
	var fan := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.use_custom_data = true
	batch.mesh = QuadMesh.new()
	batch.instance_count = SPRAY_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 1982
	for i in SPRAY_COUNT:
		batch.set_instance_transform(i,Transform3D.IDENTITY)
		batch.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),float(i)/SPRAY_COUNT))
	fan.multimesh = batch
	fan.custom_aabb = AABB(Vector3(-50.,-12.,-50.),Vector3(120.,80.,100.))
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plume.shader = preload("res://shaders/impacto.gdshader")
	_plume.set_shader_parameter(&"foam",preload("res://assets/textures/rompiente.png"))
	_plume.set_shader_parameter(&"power",_power)
	_plume.set_shader_parameter(&"dive",_dive)
	fan.material_override = _plume
	add_child(fan)

func advance(delta: float) -> void:
	age += delta
	# Ralentizar sólo el primer golpe. La simulación y el audio no cambian de escala.
	seconds = age - .44*(1.-exp(-age*1.7))
	_plume.set_shader_parameter(&"seconds",seconds)
	for piece in _pieces:
		piece.move(seconds)
	var travel := (1.-exp(-1.4*seconds))/1.4
	_chips.visible_instance_count = SHARDS if seconds > .035 else 0
	for i in SHARDS:
		var angle := i*2.39996
		var axis := Vector3(sin(angle),.5,cos(angle)).normalized()
		var speed := Vector3(12.+24.*axis.x,7.+float(i%17),axis.z*32.)*_power
		var p := speed*travel + Vector3.DOWN*(4.905*seconds*seconds)
		var rotation := Basis(axis,angle+travel*(19.+float(i%13)))
		_chips.set_instance_transform(i,Transform3D(rotation.scaled(Vector3.ONE*(.38+.19*(i%7))),p))
	_frame()

func _frame() -> void:
	var pull := 1. if _reduced else 1.-exp(-age*1.6)
	var retreat := _center * (1.-pull)
	var rise := maxf(0.,_power-1.)*23. + 8.*_dive + 14.*smoothstep(.18,.95,_dive)
	var eye := Vector3(-10.,5.,12.).lerp(Vector3(-12.,19.,52.+rise),pull) + retreat
	var focus := Vector3.UP*.35 + retreat + Vector3(9.-5.*_dive,7.5+rise*.24,0.)*pull
	if not _reduced:
		var kick := exp(-age*7.)*.38
		eye += Vector3(sin(age*45.),sin(age*62.),0.)*kick
		# Si el golpe fue en un seno, la ola de atrás puede tapar la cámara.
		var point := (transform * eye) * _water.meters
		var height := _water.height_m(Vector2(point.x,point.z))
		eye.y += maxf(0.,height+1.5-point.y)
	camera.position = eye
	camera.basis = Basis.looking_at(focus-eye)
	camera.fov = 41. + pull*5.
