extends FilmStage
## Decorado del plan de Río Gallegos, construido en metros por tools/hangar.py.
const Lighting := preload("res://src/world/hangar_light.gd")
const CHART := preload("res://src/world/planning_chart.gd")
const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const Actor := preload("res://src/world/hangar_actor.gd")
const DEFAULT_CAST := preload("res://data/campaign/trueno_reparto.tres")
const Mechanic := preload("res://src/world/hangar_mechanic.gd")
@onready var table: Node3D = $Mesa
const HELMET := preload("res://assets/models/casco.glb")
const LOOKS: Array[Shader] = [
	preload("res://shaders/cielo_hangar.gdshader"),
	preload("res://shaders/aeronave_hangar.gdshader"),preload("res://shaders/esmalte_aeronave.gdshader"),
	preload("res://shaders/plataforma.gdshader"),preload("res://shaders/polvo_hangar.gdshader"),
	preload("res://shaders/chapa_hangar.gdshader"),preload("res://shaders/pabellon.gdshader"),
	preload("res://shaders/armarios.gdshader"),preload("res://shaders/tablero.gdshader"),
	preload("res://shaders/carta.gdshader"),preload("res://shaders/piel_trueno.gdshader"),
	preload("res://shaders/indumentaria.gdshader"),preload("res://shaders/equipo_trueno.gdshader"),
	preload("res://shaders/panuelo.gdshader"),preload("res://shaders/ojos_hangar.gdshader"),
	preload("res://shaders/cejas.gdshader"),preload("res://shaders/pelo_corto.gdshader"),
	preload("res://shaders/bigote.gdshader"),preload("res://shaders/mechones.gdshader"),
	preload("res://shaders/casco.gdshader"),preload("res://shaders/visor_casco.gdshader"),
	preload("res://shaders/apoyo_mano.gdshader"),preload("res://shaders/apoyo_casco.gdshader")]
var crew: Dictionary[StringName, Actor] = {}
var _age := 0.
var mechanics: Array[Mechanic] = []
var apron_crew := Node3D.new()
var lighting := Lighting.new()

func _enter_tree() -> void:
	if not rehearsal:
		Lighting.open()

func _exit_tree() -> void:
	if not rehearsal:
		Lighting.close()

func _notification(what: int) -> void:
	# Un armado que se abandona a mitad de camino todavía no les dio un padre.
	if what == NOTIFICATION_PREDELETE:
		for loose: Node in [lighting.sun,apron_crew]:
			if is_instance_valid(loose) and not loose.get_parent():
				loose.free()

func prepare(mission: MissionDef, camera: Camera3D) -> void:
	for step in steps(mission,camera):
		step.call()

func steps(mission: MissionDef, camera: Camera3D) -> Array[Callable]:
	var paints := {}
	var list: Array[Callable] = [lighting.environment_for.bind(camera),
		_park.bind(mission,0,paints),_park.bind(mission,1,paints),_apron,
		lighting.rig.bind(self,table),_walls,
		_sign.bind(mission.unit.to_upper().replace(" ","  "),Vector3(-10.53,4.26,-14.922),0.,.0076),
		_sign.bind(mission.station.to_upper().replace(" ","  "),Vector3(-17.32,5.72,-4.02),PI*.5,.0094),
		_sign.bind("02",Vector3(8.68,4.24,-14.936),0.,.016),
		_sign.bind("01",Vector3(9.42,4.24,14.936),PI,.016),
		_lamps,_furniture,_table.bind(mission)]
	list.append_array(_gather(mission.roster if mission.roster else DEFAULT_CAST))
	return list

func looks() -> Array[Shader]:
	return LOOKS

func _park(mission: MissionDef, i: int, paints: Dictionary) -> void:
	var loadout := mission.weapons()
	var plane := mission.airframe.exterior.instantiate() as JetExterior
	plane.power = 0.
	_finish_paint(plane,paints)
	var occupant := plane.get_node_or_null("Piloto") as Node3D
	if occupant:
		occupant.hide()
	plane.reduce_motion = true
	plane.position = Vector3(0,2.,0) if i==0 else Vector3(-4,2.,-9)
	add_child(plane)
	if loadout:
		loadout.install(plane,remaining_stores[i] if i < remaining_stores.size() else -1)
	if mission.roster:
		plane.assign(mission.roster.aircraft(i),true)
	elif i==1:
		plane.set_numeral()
	if mission.airframe.id == &"a4b":
		_nose_gear(plane)

func _apron() -> void:
	var apron := MeshInstance3D.new()
	var floor_plane := PlaneMesh.new()
	floor_plane.size = Vector2(940.,700.)
	apron.mesh = floor_plane
	var concrete := ShaderMaterial.new()
	concrete.shader = preload("res://shaders/plataforma.gdshader")
	concrete.set_shader_parameter(&"surface",preload("res://assets/textures/pavimento.png"))
	apron.material_override = concrete
	add_child(apron)

func _lamps() -> void:
	var bulb := StandardMaterial3D.new()
	bulb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb.albedo_color = Color(1.75,1.57,1.32)
	bulb.emission_enabled = true
	bulb.emission = Color("#ffedc7")
	bulb.emission_energy_multiplier = 4.
	# Dibujar el difusor en una sola pasada, con alfa 1. La pasada previa de
	# profundidad puede dejar puntos negros en las luces vistas de costado.
	bulb.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var fixture := CylinderMesh.new()
	$Estructura/Tubos.material_override = bulb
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
				light.light_energy = 2.55
				light.light_volumetric_fog_energy = .34
				light.omni_attenuation = .5
				add_child(light)

func _furniture() -> void:
	var steel := ShaderMaterial.new()
	steel.shader = preload("res://shaders/armarios.gdshader")
	steel.set_shader_parameter(&"pintura",preload("res://assets/textures/esmalte_casco.png"))
	$Estructura/Vestuario.material_override = steel
	for obj: String in ["Operaciones","Tablero","Jarro"]:
		get_node("Estructura/"+obj).reparent(table,false)

func _nose_gear(plane: JetExterior) -> void:
	# Las tapas pertenecen al decorado (gear en tools/hangar.py).
	# La identificación cambia con el avión estacionado en ese puesto.
	var digits := QuadMesh.new()
	digits.size = Vector2(.217,.152)
	digits.material = plane.door_numbers()
	if not digits.material:
		return
	for side in [-1.,1.]:
		var decal := MeshInstance3D.new()
		decal.mesh = digits
		decal.extra_cull_margin = .15
		decal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		decal.position = Vector3(3.19,-.766,.158*side)
		decal.rotation.y = PI if side<0 else 0.
		plane.add_child(decal)

func _walls() -> void:
	var groups := [&"Galpon",&"Trenes",&"Utillaje",&"Banderolas",&"Plataforma",&"Playa"]
	for i in groups.size():
		var coat := ShaderMaterial.new()
		coat.shader = preload("res://shaders/chapa_hangar.gdshader")
		coat.set_shader_parameter(&"superficie",preload("res://assets/textures/pavimento.png"))
		coat.set_shader_parameter(&"familia",i)
		($Estructura.get_node(NodePath(groups[i])) as MeshInstance3D).material_override = coat
	var fabric := ShaderMaterial.new()
	fabric.shader = preload("res://shaders/pabellon.gdshader")
	fabric.set_shader_parameter(&"hilo",CrewModel.TWILL)
	$Estructura/Bandera.material_override = fabric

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

func _gather(roster: CrewRoster) -> Array[Callable]:
	var list: Array[Callable] = [_company]
	for mark in table.get_children():
		if mark is CrewPlace:
			list.append(_actor.bind(mark,roster.at(mark.slot)))
	list.append_array([func() -> void: add_child(apron_crew),
		_mechanic.bind(Mechanic.Job.LADDER,Vector3(3.,-2.01,0.)),
		_mechanic.bind(Mechanic.Job.CART,Vector3(-4.87,4.29,-90.)),
		_mechanic.bind(Mechanic.Job.CROSS,Vector3(-5.,-6.38,91.),-.84,15,.54),
		_mechanic.bind(Mechanic.Job.CROSS,Vector3(12.2,-7.,-86.),21.,27,.51),
		_mechanic.bind(Mechanic.Job.CROSS,Vector3(11.2,12.57,-90.),15.65,24,.50)])
	return list

func _company() -> void:
	people = Node3D.new()
	people.name = "Personal"
	table.add_child(people)
	people.visibility_changed.connect(_show_apron)

func _show_apron() -> void:
	apron_crew.visible = people.visible
	for actor: Actor in crew.values():
		if actor.helmet:
			actor.helmet.visible = people.visible or actor.departure==0.
			actor.helmet_contact.visible = actor.helmet.visible and actor.departure<.94

func change_light(cue: StringName) -> void:
	lighting.change(cue,$Estructura/Banderolas.material_override)

func sample(time: float) -> void:
	_age = time
	lighting.dust.set_shader_parameter(&"tiempo",time)
	for actor: Actor in crew.values():
		actor.depart(action_time if action==&"partir" else 0.)
		if actor.helmet:
			actor.helmet.visible = people.visible or actor.departure==0.
			actor.helmet_contact.visible = actor.helmet.visible and actor.departure<.94
	if not people.visible:
		return
	for actor: Actor in crew.values():
		actor.boot_contact()
	for mechanic in mechanics:
		mechanic.sample(time)
		mechanic.boot_contact()

func perform(line: RadioCue, strength: float, progress: float, delta: float) -> void:
	if not people.visible and action!=&"partir":
		return
	var who := line.role.id if line and line.role else &""
	# Resolver el destinatario antes de recorrer el reparto. Si hay varios
	# oyentes, sólo responde el compañero al que se dirige el orador.
	var addressed: StringName
	if line and line.gesture==&"acordar" and crew.has(who):
		var mark := crew[who].place
		addressed = mark.confidant if line.focus==RadioCue.Focus.PARTNER else mark.listener
	var t := _age
	var chart: Vector3 = $Mesa/Carta.position
	for id in crew:
		var body := crew[id]
		var motion := body.motion
		var speaking := who==id
		motion.answering = id==addressed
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
			body.expression.direct(line,speaking,motion.progress,delta,motion.answering)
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
	signboard.shaded = true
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
	chart.size = Vector2i(2304,1344)
	chart.disable_3d = true
	chart.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(chart)
	chart.canvas_transform = Transform2D.IDENTITY.scaled(Vector2.ONE*1.5)
	chart.add_child(CHART.new(mission))
	var surface := MeshInstance3D.new()
	var paper := PlaneMesh.new()
	paper.size = Vector2(2.45,1.43)
	paper.subdivide_width = 90
	paper.subdivide_depth = 58
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/carta.gdshader")
	mat.set_shader_parameter(&"carta",chart.get_texture())
	mat.set_shader_parameter(&"papel",preload("res://assets/textures/pavimento.png"))
	paper.material = mat
	surface.mesh = paper
	# El tablero termina a 1,06 m. La carta pasa bajo las yemas al señalar.
	surface.position = Vector3(6.56,1.0605,6.26)
	surface.rotation.y = -.044
	table.add_child(surface)

# Las superficies pintadas se preparan antes del primer plano. Una variante
# por material de origen, compartida por todos los aviones estacionados.
func _finish_paint(plane: JetExterior, paints: Dictionary) -> void:
	for obj in plane.get_children():
		var piece := obj as MeshInstance3D
		if not piece or not piece.mesh is ArrayMesh or piece.material_override:
			continue
		for i in piece.mesh.get_surface_count():
			var finish := (piece.mesh as ArrayMesh).surface_get_name(i)
			if finish not in ["Camuflaje","Esmalte","Aluminio","AceroPavonado","Caucho"]:
				continue
			var source := piece.get_active_material(i) as StandardMaterial3D
			if not source:
				continue
			if not paints.has(source):
				var coat := ShaderMaterial.new()
				if finish=="Camuflaje":
					if not source.albedo_texture or not source.ao_texture or not source.normal_texture:
						continue
					coat.shader = preload("res://shaders/aeronave_hangar.gdshader")
					coat.set_shader_parameter(&"pintura",source.albedo_texture)
					coat.set_shader_parameter(&"metal",source.ao_texture)
					coat.set_shader_parameter(&"normal",source.normal_texture)
				else:
					coat.shader = preload("res://shaders/esmalte_aeronave.gdshader")
					coat.set_shader_parameter(&"metal",source.metallic)
					coat.set_shader_parameter(&"rugosidad",source.roughness)
				coat.set_shader_parameter(&"superficie",preload("res://assets/textures/pavimento.png"))
				paints[source] = coat
			piece.set_surface_override_material(i,paints[source])
