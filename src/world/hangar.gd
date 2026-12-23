extends FilmStage
## Decorado del plan de Río Gallegos, construido en metros por tools/hangar.py.
const CHART := preload("res://src/world/planning_chart.gd")
const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const Actor := preload("res://src/world/hangar_actor.gd")
const DEFAULT_CAST := preload("res://data/campaign/trueno_reparto.tres")
const Mechanic := preload("res://src/world/hangar_mechanic.gd")
@onready var table: Node3D = $Mesa
const HELMET := preload("res://assets/models/casco.glb")
var crew: Dictionary[StringName, Actor] = {}
var _age := 0.
var mechanics: Array[Mechanic] = []
var apron_crew := Node3D.new()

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
		if mission.weapons():
			mission.weapons().install(plane,remaining_stores[i] if i < remaining_stores.size() else -1)
		if mission.roster:
			plane.assign(mission.roster.aircraft(i),true)
		elif i==1:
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
	# Dibujar el difusor en una sola pasada, con alfa 1. La pasada previa de
	# profundidad puede dejar puntos negros en las luces vistas de costado.
	bulb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fixture := CylinderMesh.new()
	fixture.radial_segments = 12
	fixture.rings = 0
	fixture.cap_top = false
	fixture.top_radius = .29
	fixture.bottom_radius = .28
	fixture.height = .092
	fixture.material = bulb
	for x in [-16,-10,-4,2,8]:
		for z in [-10,-3,4,11]:
			var lamp := MeshInstance3D.new()
			lamp.mesh = fixture
			lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://shaders/armarios.gdshader")
	steel.set_shader_parameter(&"pintura",preload("res://assets/textures/esmalte_casco.png"))
	$Estructura/Vestuario.material_override = steel
	for obj: String in ["Operaciones","Tablero","Jarro"]:
		get_node("Estructura/"+obj).reparent(table,false)
	_table(mission)
	_gather(mission.roster if mission.roster else DEFAULT_CAST)

func _actor(mark: CrewPlace, post: CrewAssignment) -> void:
	if not post or not post.member or not post.ground or not ResourceLoader.exists(post.member.body):
		push_warning("Falta el cuerpo o vestuario de %s" % mark.slot)
		return
	var actor := Actor.new()
	people.add_child(actor)
	actor.transform = mark.transform
	var compatible := actor.setup(post,mark)
	for part in actor.issues:
		push_warning("Falta %s para %s" % [part,mark.slot])
	if not compatible:
		actor.queue_free()
		return
	crew[mark.slot] = actor
	if mark.helmet and not post.ground.helmet:
		var helmet := HELMET.instantiate() as Node3D
		mark.helmet.add_child(helmet)
		actor.helmet = helmet
		CrewModel.finish_helmet(helmet,post.ground.shell)
		var contact := MeshInstance3D.new()
		var shape := PlaneMesh.new()
		shape.size = Vector2(.48,.50)
		contact.mesh = shape
		contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://shaders/apoyo_casco.gdshader")
		contact.material_override = shade
		contact.position.y = .0023
		mark.helmet.add_child(contact)
		actor.helmet_contact = contact

func _mechanic(task: Mechanic.Job, location: Vector3, start := 0., steps := 0, period := .5) -> void:
	var post := DEFAULT_CAST.aircraft(mechanics.size()%2)
	var actor := Mechanic.new()
	apron_crew.add_child(actor)
	actor.setup(load(post.member.body),task,location,mechanics.size(),start,steps,period)
	mechanics.append(actor)

func _gather(roster: CrewRoster) -> void:
	people = Node3D.new()
	people.name = "Personal"
	table.add_child(people)
	for mark in table.get_children():
		if mark is CrewPlace:
			_actor(mark,roster.at(mark.slot))
	add_child(apron_crew)
	people.visibility_changed.connect(_show_apron)
	_mechanic(Mechanic.Job.LADDER,Vector3(3.,-2.01,0.))
	_mechanic(Mechanic.Job.CART,Vector3(-4.87,4.29,-90.))
	_mechanic(Mechanic.Job.CROSS,Vector3(-5.,-6.38,91.),-.84,15,.54)
	_mechanic(Mechanic.Job.CROSS,Vector3(12.2,-7.,-86.),21.,27,.51)
	_mechanic(Mechanic.Job.CROSS,Vector3(11.2,12.57,-90.),15.65,24,.50)
	# Luz difusa de la hilera del fondo. Mantener suaves los contrastes detrás de las caras.
	var bounce := OmniLight3D.new()
	bounce.position = Vector3(6.7,3.,12.74)
	bounce.light_color = Color("#ffeed6")
	bounce.light_energy = 1.42
	bounce.omni_attenuation = 1.48
	bounce.omni_range = 5.15
	add_child(bounce)
	# Rebote de la lámpara sobre el papel y luz de cielo por el portón.
	for i in 2:
		var fill := OmniLight3D.new()
		fill.position = Vector3(5.55,2.17,6.2) if i==0 else Vector3(8.42,2.62,6.21)
		fill.light_color = Color("#ffe2c3" if i==0 else "#d4e7ff")
		fill.light_energy = .84 if i==0 else 2.34
		fill.omni_range = 4.83
		fill.omni_attenuation = 1.58
		table.add_child(fill)

func _show_apron() -> void:
	apron_crew.visible = people.visible
	for actor: Actor in crew.values():
		if actor.helmet:
			actor.helmet.visible = people.visible or actor.departure==0.
			actor.helmet_contact.visible = actor.helmet.visible and actor.departure<.94

func sample(time: float) -> void:
	_age = time
	for actor: Actor in crew.values():
		actor.depart(action_time if action==&"partir" else 0.)
		if actor.helmet:
			actor.helmet.visible = people.visible or actor.departure==0.
			actor.helmet_contact.visible = actor.helmet.visible and actor.departure<.94
	if not people.visible:
		return
	for mechanic in mechanics:
		mechanic.sample(time)

func perform(line: RadioCue, strength: float, progress: float, delta: float) -> void:
	if not people.visible and action!=&"partir":
		return
	var who := line.role.id if line and line.role else &""
	var t := _age
	var chart: Vector3 = $Mesa/Carta.position
	for id in crew:
		var body := crew[id]
		var motion := body.motion
		var speaking := who==id
		motion.attend(body.member,body.place,line,who,progress)
		var target := chart
		if (not motion.reading or motion.glancing) and crew.has(motion.subject):
			var listener := crew[motion.subject]
			var eyes := listener.expression.eye_position() if listener.expression else listener._joint("head")
			target = listener.transform*eyes
			if motion.glancing:
				# Mirar el sector de la carta que queda del lado del compañero.
				target = chart.lerp(target,.32)
				target.y = chart.y
		if body.expression:
			body.expression.reading = motion.reading
			body.expression.direct(line,speaking,motion.progress,delta)
		var local_target := body.transform.affine_inverse()*target
		var here := body.expression.eye_position() if body.expression else body._joint("head")
		if body.departure>0. and body.helmet:
			var ahead := Vector3(.1,1.43,3.4)
			var pickup := body._pickup.origin+Vector3.UP*.18
			# Los ojos buscan el casco, después el pasillo. La cabeza
			# anticipa el giro del primer paso y se estabiliza al caminar.
			var u := body.departure
			ahead.x += 2.4*sin(PI*smoothstep(.68,2.18,u))
			local_target = local_target.lerp(pickup,smoothstep(0.,.61,u)).lerp(
					ahead,smoothstep(.67,1.52,u))
		var focus := local_target-here
		# Reservar parte del recorrido para los ojos. El cuello no queda
		# clavado en el tope al mirar de costado ni copia el parpadeo.
		var yaw := clampf(.82*atan2(focus.x,focus.z),-.90,.90)
		var pitch := clampf(.84*-atan2(focus.y,Vector2(focus.x,focus.z).length()),-.15,.44)
		var phase := body.member.phase
		var level := strength if speaking else 0.
		var turn := motion.turn(body.member,body.gaze,Vector2(yaw,pitch),delta)
		var blink := 1.-smoothstep(.014,.093,absf(fposmod(t+phase,4.12)-1.1))
		if body.expression:
			blink = maxf(motion.turn_blink,body.expression.blink_at(t+phase*1.81))
		motion.sample(body.member,line,speaking,level,delta)
		body.pose(turn.x,turn.y,level,blink,t)
		if body.expression:
			body.expression.perform(local_target,line if speaking else null,
					progress,level,blink,delta)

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
	var wood := ShaderMaterial.new()
	wood.shader = preload("res://shaders/tablero.gdshader")
	wood.set_shader_parameter(&"madera",preload("res://assets/textures/tablero.png"))
	$Mesa/Tablero.material_override = wood
	var enamel := StandardMaterial3D.new()
	enamel.vertex_color_use_as_albedo = true
	enamel.roughness = .26
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED
	$Mesa/Jarro.material_override = enamel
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
	table.add_child(surface)
