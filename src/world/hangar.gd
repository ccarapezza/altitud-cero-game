extends FilmStage
## Decorado del plan de Río Gallegos, construido en metros por tools/hangar.py.
const CHART := preload("res://src/world/planning_chart.gd")
const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const Actor := preload("res://src/world/hangar_actor.gd")
const PEOPLE := {
	&"jefe":preload("res://assets/models/tripulacion/jefe.glb"),
	&"uno":preload("res://assets/models/tripulacion/uno.glb"),
	&"dos":preload("res://assets/models/tripulacion/dos.glb"),
	&"mecanico":preload("res://assets/models/personal_mecanico.glb")
}
const HELMET := preload("res://assets/models/casco.glb")
var crew: Dictionary[StringName, Actor] = {}
var _skin := ShaderMaterial.new()
var _age := 0.
var _look := &"jefe"

func prepare(mission: MissionDef, camera: Camera3D) -> void:
	var env := get_world_3d().environment.duplicate() as Environment
	env.ambient_light_color = Color("#aabed4")
	env.ambient_light_energy = .47
	env.ssao_enabled = true
	env.ssao_radius = .25
	env.ssao_intensity = 1.77
	env.ssao_light_affect = .42
	env.fog_density = .0039
	env.fog_light_color = Color("#8a9cab")
	env.fog_sun_scatter = .93
	camera.environment = env
	for i in 2:
		var plane := mission.airframe.exterior.instantiate() as JetExterior
		plane.power = 0.
		var occupant := plane.get_node_or_null("Piloto") as Node3D
		if occupant:
			occupant.hide()
		plane.reduce_motion = true
		plane.position = Vector3(0,2.,0) if i==0 else Vector3(-4,2.,-9)
		add_child(plane)
		if i==1:
			plane.set_numeral()
	var apron := MeshInstance3D.new()
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(940.,700.)
	apron.mesh = floor_plane
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://shaders/plataforma.gdshader")
	concrete.set_shader_parameter(&"surface",preload("res://assets/textures/rompiente.png"))
	apron.material_override = concrete
	add_child(apron)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-17.,67.,0.)
	sun.light_energy = 1.88
	sun.light_color = Color("#ffdcaf")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 58.
	sun.shadow_bias = .04
	add_child(sun)
	_sign(mission.unit.to_upper().replace(" ","  "),Vector3(-11.1,4.97,-14.97),0.,.0095)
	_sign(mission.station.to_upper().replace(" ","  "),Vector3(-17.4,5.62,-9.5),PI*.5,.011)
	_sign("02",Vector3(8.8,4.44,-15.48),0.,.023)
	_sign("01",Vector3(10.8,4.44,15.48),PI,.023)
	var bulb := StandardMaterial3D.new()
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.albedo_color = Color("#fff1cb")
	var fixture := CylinderMesh.new()
	fixture.top_radius = .29
	fixture.bottom_radius = .28
	fixture.height = .092
	fixture.material = bulb
	for x in [-16,-10,-4,2,8]:
		for z in [-10,-3,4,11]:
			var lamp := MeshInstance3D.new()
			lamp.mesh = fixture
			lamp.position = Vector3(x,7.13,z)
			add_child(lamp)
			if x in [-10,2] and z in [-10,4]:
				var light := OmniLight3D.new()
				light.light_color = Color("#ffe0b1")
				light.position = lamp.position - Vector3.UP*.32
				light.omni_range = 10.
				light.light_energy = 1.4
				light.omni_attenuation = .5
				add_child(light)
	_table(mission)
	_gather()

func _actor(id: StringName, x: float, z: float, turn: float) -> void:
	var actor := Actor.new()
	people.add_child(actor)
	actor.position = Vector3(x,0,z)
	actor.rotation.y = turn
	actor.setup(id,PEOPLE[id])
	crew[id] = actor

func _mechanic(place: Vector3) -> void:
	var figure := PEOPLE[&"mecanico"].instantiate() as Node3D
	people.add_child(figure)
	figure.position = Vector3(place.x,0,place.y)
	figure.rotation.y = place.z
	var face := figure.get_node("Cabeza") as MeshInstance3D
	face.material_override = _skin
	face.position = Vector3(0,1.608,.048)
	face.scale = Vector3.ONE*1.057
	figure.get_node("Pelo").reparent(face,false)
	face.rotation.x = .16

func _gather() -> void:
	people = Node3D.new()
	people.name = "Personal"
	add_child(people)
	_skin.shader = preload("res://shaders/rostro.gdshader")
	_skin.set_shader_parameter(&"rostro",preload("res://assets/textures/personal.png"))
	_actor(&"jefe",6.21,4.895,.07)
	_actor(&"uno",7.18,7.63,-2.68)
	_actor(&"dos",5.74,7.63,2.66)
	for mark in [Vector3(5.26,1.062,7.189), Vector3(7.942,1.062,7.145)]:
		var helmet := HELMET.instantiate() as Node3D
		add_child(helmet)
		helmet.position = mark
		helmet.rotation.y = 2.52 if mark.x<6. else -2.19
	for place in [Vector3(1.36,-2.53,-1.6),Vector3(-5.,4.65,2.2),Vector3(-5.3,-4.6,1.38),
			Vector3(7.8,-8.,-1.1),Vector3(14.,6.,1.65)]:
		_mechanic(place)
	# Rebote de la lámpara sobre el papel y luz de cielo por el portón.
	for i in 2:
		var fill := OmniLight3D.new()
		fill.position = Vector3(5.55,2.17,6.2) if i==0 else Vector3(8.42,2.62,6.21)
		fill.light_color = Color("#ffe2c3" if i==0 else "#d4e7ff")
		fill.light_energy = .84 if i==0 else 2.34
		fill.omni_range = 4.83
		fill.omni_attenuation = 1.58
		add_child(fill)

func sample(time: float) -> void:
	_age = time

func perform(line: RadioCue, strength: float, progress: float, delta: float) -> void:
	var who := line.role.id if line and line.role else &""
	if crew.has(who):
		_look = who
	var map := line and line.track==&"carta"
	var talk := line and line.track==&"pareja"
	var t := _age
	var factor := 1. - exp(-delta*6.)
	for id in crew:
		var body := crew[id]
		var other := _look if _look!=id else (&"uno" if id!=&"uno" else &"dos" if talk else &"jefe")
		var target := crew[other].position + Vector3.UP*1.62
		var glance := fmod(t+(.7 if id==&"uno" else 3.2),7.4)
		if map or (id!=&"jefe" and _look==&"jefe" and glance>5.6):
			target = Vector3(6.45,1.08,6.3)
		var focus := body.to_local(to_global(target))-Vector3(0,1.61,body.lean*.53)
		var yaw := clampf(atan2(focus.x,focus.z),-.97,.97)
		var pitch := clampf(-atan2(focus.y,Vector2(focus.x,focus.z).length()),-.19,.48)
		var phase := body.position.x*3.5
		var level := strength if who==id else 0.
		yaw = lerpf(body.gaze.x,yaw+.016*sin(1.38*t+phase),factor)
		pitch = lerpf(body.gaze.y,pitch+.013*sin(2.23*t+phase),factor)
		var blink := 1.-smoothstep(.014,.093,absf(fposmod(t+body.position.x*1.7,4.12)-1.1))
		var gesture := line.gesture if who==id else &""
		body.pose(yaw,pitch,level,blink,t,gesture,progress)

func _sign(text: String, pos: Vector3, yaw: float, scale_m: float) -> void:
	var signboard := Label3D.new()
	signboard.font = HEAD
	signboard.font_size = 120
	signboard.outline_size = 0
	signboard.pixel_size = scale_m
	signboard.position = pos
	signboard.rotation.y = yaw
	signboard.text = text
	signboard.modulate = Color("#e6d6a7")
	add_child(signboard)

func _table(mission: MissionDef) -> void:
	var chart := SubViewport.new()
	chart.size = Vector2i(1536,896)
	chart.disable_3d = true
	chart.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(chart)
	chart.add_child(CHART.new(mission))
	var surface := MeshInstance3D.new()
	var paper := PlaneMesh.new()
	paper.size = Vector2(2.45,1.43)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = chart.get_texture()
	mat.emission_enabled = true
	mat.emission_texture = chart.get_texture()
	mat.albedo_color = Color(.51,.51,.51)
	mat.metallic_specular = 0.
	mat.emission = Color.BLACK
	mat.emission_energy_multiplier = .35
	paper.material = mat
	surface.mesh = paper
	# El tablero termina a 1,06 m. La carta pasa bajo las yemas al señalar.
	surface.position = Vector3(6.56,1.0605,6.26)
	surface.rotation.y = -.044
	add_child(surface)
