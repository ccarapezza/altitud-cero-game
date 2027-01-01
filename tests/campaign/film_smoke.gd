extends Node
## Contrato de los recursos de diálogo, la secuencia y la entrega de mandos.
const Actor := preload("res://src/world/hangar_actor.gd")
const Studio := preload("res://tests/personal/vestuario.gd")
var failures := 0
var game: Campaign

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	await _test()
	game.queue_free()
	await get_tree().process_frame
	# El visor tiene su propia cámara, escenario y voces. Cerrar la partida
	# antes de abrirlo y dejar al mezclador soltar la última toma al salir.
	_test_cycle()
	await _test_review()
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end:
		await get_tree().process_frame
	print("FilmSmoke: %d fallo(s)" % failures)
	get_tree().quit.call_deferred(0 if failures==0 else 1)

func _check(ok: bool, what: String) -> void:
	print("OK     " if ok else "FALLA  ",what)
	if not ok:
		failures += 1

func _channel() -> void:
	var bank := DialogueBank.new()
	var title := RadioCue.new()
	title.id = &"primera"
	title.track = &"prueba"
	title.text = "Una línea sin grabación"
	title.at = 1.
	title.minimum = 3.
	title.side = RadioCue.Side.RIGHT
	var second := title.duplicate() as RadioCue
	title.subtitle_breaks = PackedVector2Array([Vector2(.5,10)])
	second.id = &"segunda"
	second.at = 1.25
	bank.cues = [title,second]
	var schedule := bank.schedule(&"prueba")
	_check(schedule.size()==2 and schedule[1].start >= schedule[0].end+bank.gap,
		"dos voces en el mismo canal se separan incluso con tiempos superpuestos")
	var channel := FlightRadio.new()
	channel.bank = bank
	add_child(channel)
	channel.set_process(false)
	channel.play(&"prueba")
	channel._process(.9)
	_check(not channel.current,"el comienzo diferido respeta el silencio")
	channel._process(.3)
	_check(channel.key==title.id and not channel.voice.playing and not channel.portrait,
		"admite una línea sin audio ni retrato")
	_check(channel._caption=="Una línea" and channel._meter.visible,"primer subtítulo y nivel de radio")
	channel._process(1.5)
	_check(channel._caption=="sin grabación","cambia el subtítulo dentro de la misma intervención")
	channel._process(1.9)
	_check(channel.key==second.id,"avanza al siguiente texto sin consultar un reloj de audio")
	channel.play(&"ausente")
	_check(not channel.current and not channel.voice.playing and not channel._meter.visible,
		"cambiar de bloque libera voz, texto e indicador")
	channel.queue_free()

func _turns() -> void:
	var member := CrewMember.new()
	var consistent := true
	for rate: int in [24,60,120]:
		var motion := CrewMotion.new()
		var aim := Vector2.ZERO
		var goal := Vector2(.88,-.11)
		var peak := 0.
		var lag := 0.
		var samples := PackedFloat32Array()
		for tick in rate:
			var dt := 1./rate
			var before := aim
			aim = motion.turn(member,aim,goal,dt)
			var speed := before.distance_to(aim)/dt
			peak = maxf(peak,speed)
			lag = maxf(lag,aim.x-motion.torso.x)
			if tick+1 in [roundi(.1*rate),roundi(.4*rate),roundi(.8*rate)]:
				samples.append(speed)
			consistent = consistent and aim.x>=before.x and aim.x<=goal.x+.0001
		consistent = consistent and aim.is_equal_approx(goal) and peak<3.1 and lag>.12 \
				and samples[0]<.3 and samples[1]>1.6 and samples[2]<.15
	_check(consistent,"el giro acelera y frena sin rebote y el torso llega después a 24, 60 y 120 Hz")

func _phrasing() -> void:
	var member := CrewMember.new()
	var cue := RadioCue.new()
	cue.silent_duration = 2.
	# Dos frases de ensayo, la primera con un corte breve entre sílabas.
	cue.levels = "0000888800888888000000008888888800000000"
	var consistent := true
	for rate: int in [24,60,120]:
		var motion := CrewMotion.new()
		var breaths := 0
		var beats := 0
		for tick in 3*rate:
			var time := float(tick)/rate
			var air := motion.inhale
			var effort := motion.emphasis
			motion.progress = time/2.
			motion.sample(member,cue if time<2. else null,time<2.,0.,1./rate)
			if air<.5 and motion.inhale>=.5:
				breaths += 1
			if effort<.5 and motion.emphasis>=.5:
				beats += 1
				consistent = consistent and breaths==beats
		consistent = consistent and breaths==2 and beats==2 and absf(motion.emphasis)<.001 and motion.inhale<.001
	_check(consistent,"se prepara cada frase una sola vez, incluso sin sonido, a 24, 60 y 120 Hz")

## Comprobar el frente del GLB en reposo, debajo de ambas puntas del cuello.
## El primer paño que encuentra la cámara debe ser la vista de la campera.
func _lapels(actor: Actor) -> bool:
	var height := actor.rig.get_bone_global_rest(actor.rig.find_bone("upperarm_l")).origin.y
	var gear := actor.rig.get_node("Equipo") as MeshInstance3D
	var arrays := gear.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var detail: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	for x: float in [-.026,.026]:
		var origin := Vector3(x,height-.008,.30)
		var closest := -INF
		var fabric := -1
		for i in range(0,indices.size(),3):
			var a := indices[i]
			var hit: Variant = Geometry3D.ray_intersects_triangle(origin,Vector3.FORWARD,
					vertices[a],vertices[indices[i+1]],vertices[indices[i+2]])
			if hit!=null and hit.z>closest:
				closest = hit.z
				fabric = floori((detail[a].x+.25)*.5)
		if fabric!=16: # TAPETA en tools/servicio.py
			return false
	return true

func _uniform(actor: Actor) -> bool:
	var suit := actor.rig.get_node("Uniforme") as MeshInstance3D
	var fabric := suit.material_override as ShaderMaterial
	var trim := actor.rig.get_node("Herrajes") as MeshInstance3D
	var metal := trim.get_active_material(0) as StandardMaterial3D
	if not fabric or fabric.shader!=preload("res://shaders/indumentaria.gdshader"):
		return false
	for layer in [&"tejido",&"pliegues",&"oclusion",&"cuero"]:
		if not fabric.get_shader_parameter(layer) is Texture2D:
			return false
	# La mitad superior del atlas contiene insignias. Nunca va sobre las mangas.
	var uv2: PackedVector2Array = suit.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	for uv in uv2:
		if uv.y<.5 or uv.x>.5:
			return false
	var skin := actor.face.material_override as ShaderMaterial
	var pilot := actor.place.helmet!=null
	if fabric.get_shader_parameter(&"servicio")!=(not pilot):
		return false
	if pilot:
		var scarf := actor.rig.get_node_or_null("Panuelo") as MeshInstance3D
		if not scarf or not scarf.visible or not (scarf.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2):
			return false
		var silk := scarf.material_override as ShaderMaterial
		if not silk or silk.shader!=preload("res://shaders/panuelo.gdshader") or silk.get_shader_parameter(&"trama")!=Actor.TWILL:
			return false
	else:
		var shoulder := actor.rig.get_node_or_null("Hombreras") as MeshInstance3D
		var wings := actor.rig.get_node_or_null("Pecho") as MeshInstance3D
		if not shoulder or not shoulder.visible or not wings or not wings.visible:
			return false
		var rank := shoulder.material_override as StandardMaterial3D
		var pilot_pin := wings.material_override as StandardMaterial3D
		if not rank or rank.albedo_texture!=preload("res://assets/textures/distintivos/brigadier.svg") \
				or not pilot_pin or pilot_pin.albedo_texture!=preload("res://assets/textures/distintivos/brevet.svg"):
			return false
	if suit.get_blend_shape_count()!=2 or actor._folds.size()!=2:
		return false
	if actor.expression:
		if skin.get_shader_parameter(&"matiz")!=actor.member.skin_detail or skin.get_shader_parameter(&"relieve")!=actor.member.skin_relief:
			return false
		for key in [&"matiz",&"relieve"]:
			var map := skin.get_shader_parameter(key) as Texture2D
			if not map or map.get_size()!=Vector2(512,768) or not map.get_image().has_mipmaps():
				return false
		if (actor.rig.get_node("Cejas") as MeshInstance3D).get_blend_shape_count()!=6:
			return false
		var gear := actor.rig.get_node("Equipo").material_override as ShaderMaterial
		if not gear or gear.shader!=preload("res://shaders/equipo_trueno.gdshader") \
				or not fabric.get_shader_parameter(&"con_sarga") \
				or gear.get_shader_parameter(&"trama")!=Actor.TWILL or fabric.get_shader_parameter(&"trama")!=Actor.TWILL:
			return false
		if not pilot and gear.get_shader_parameter(&"cuero")!=CrewModel.LEATHER:
			return false
		if actor.rig.has_node("Mechones"):
			var hair := actor.rig.get_node("Cabello").material_override as ShaderMaterial
			var locks := actor.rig.get_node("Mechones").material_override as ShaderMaterial
			if not hair or not is_equal_approx(hair.get_shader_parameter(&"canas"),actor.member.grey_temples) or hair.get_shader_parameter(&"tono_pelo")!=actor.member.hair_tint:
				return false
			if hair.shader!=preload("res://shaders/pelo_corto.gdshader") \
					or not locks or locks.shader!=preload("res://shaders/mechones.gdshader") \
					or not (actor.face.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV2):
				return false
		else:
			return false
	var shader := preload("res://shaders/piel_trueno.gdshader")
	return not uv2.is_empty() and metal.metallic>.6 \
			and actor.rig.get_bone_count()==53 and actor.face.get_blend_shape_count()==21 \
			and actor.expression and actor.issues.is_empty() and skin.shader==shader and skin.get_shader_parameter(&"albedo")!=null

func _helmet(root: Node3D, tone: Color) -> bool:
	var shell := root.get_node_or_null("Casco") as MeshInstance3D
	var lens := root.get_node_or_null("Visor") as MeshInstance3D
	if not shell or not lens or not shell.visible or not lens.visible:
		return false
	var finish := shell.material_override as ShaderMaterial
	var glass := lens.material_override as ShaderMaterial
	if not finish or finish.shader!=preload("res://shaders/casco.gdshader") \
			or not glass or glass.shader!=preload("res://shaders/visor_casco.gdshader"):
		return false
	var wear := finish.get_shader_parameter(&"esmalte") as Texture2D
	var size := shell.get_aabb().size
	var channels := Mesh.ARRAY_FORMAT_TEX_UV|Mesh.ARRAY_FORMAT_TEX_UV2|Mesh.ARRAY_FORMAT_COLOR
	return size.x>.24 and size.x<.27 and size.y>.23 and size.y<.25 \
			and (shell.mesh.surface_get_format(0)&channels)==channels \
			and wear and wear==glass.get_shader_parameter(&"roces") and wear.get_image().has_mipmaps() \
			and finish.get_shader_parameter(&"tinte")==tone

func _props(film: MissionFilm, crew: Dictionary) -> void:
	var board := film.stage.get_node("Mesa/Tablero") as MeshInstance3D
	var wood := board.material_override as ShaderMaterial
	var surface := board.get_aabb().end.y
	_check(absf(surface-1.06)<.001 and wood and wood.shader==preload("res://shaders/tablero.gdshader")
			and wood.get_shader_parameter(&"madera")==preload("res://assets/textures/tablero.png")
			and film.stage.has_node("Mesa/Jarro"),"la madera y el jarro siguen a la mesa a la altura de la carta")
	for id in [&"uno",&"dos"]:
		var pilot := crew[id] as Actor
		var shell := pilot.helmet.get_node("Casco") as MeshInstance3D
		var fitted := pilot.rig.get_node("Casco") as MeshInstance3D
		var kit := game.mission.roster.at(id).ground
		var gap := pilot.place.helmet.position.y+shell.get_aabb().position.y-surface
		_check(gap>=-.001 and gap<.003 and pilot.helmet_contact.visible and _helmet(pilot.helmet,kit.shell)
				and shell.get_aabb().size.distance_to(fitted.get_aabb().size)<.003,
				"el casco de %s apoya en el tablero y conserva la escala del equipo de vuelo" % id)

func _speech(actor: Actor, source: RadioCue) -> void:
	# Usar el reloj de una toma real sin reproducir sonido. El resultado
	# debe ser el mismo al saltar directamente a una marca o volver atrás.
	var tongue := actor.rig.get_node_or_null("Lengua") as MeshInstance3D
	var jaw := actor.rig.get_node("Dientes") as MeshInstance3D
	var cue := source.duplicate() as RadioCue
	if not tongue or not cue.audio:
		_check(false,"faltan la lengua o la toma de %s" % actor.id)
		return
	var lift := tongue.find_blend_shape_by_name("Boca_L")
	var drop := tongue.find_blend_shape_by_name("Mandibula")
	var pos := 3./7.*cue.audio.get_length()/cue.duration()
	var face := actor.expression
	cue.visemes = "..A.A.."
	face._speak(cue,pos,1.,1./30.)
	var linked := jaw.get_blend_shape_value(0)
	cue.visemes = "..ALA.."
	face._speak(cue,pos,1.,1./30.)
	var tracks := lift>=0 and drop>=0 and tongue.get_blend_shape_value(lift)>.45 \
			and is_equal_approx(tongue.get_blend_shape_value(drop),jaw.get_blend_shape_value(0))
	cue.visemes = "..AMA.."
	face._speak(cue,pos,1.,1./30.)
	var closed := is_zero_approx(jaw.get_blend_shape_value(0)) and is_zero_approx(tongue.get_blend_shape_value(lift))
	cue.visemes = "..A.A.."
	face._speak(cue,pos,1.,1./60.)
	var repeatable := linked>.28 and is_equal_approx(linked,jaw.get_blend_shape_value(0))
	cue.visemes = "A.....A"
	face._speak(cue,pos,0.,1./30.)
	_check(tracks and closed and repeatable and is_zero_approx(jaw.get_blend_shape_value(0)),
			"%s enlaza vocales, levanta la lengua en L, sella M y respeta el silencio" % actor.id)

func _tracks_lip(actor: Actor) -> bool:
	var hair := actor.rig.get_node_or_null("Bigote") as MeshInstance3D
	if not hair or hair.get_blend_shape_count()!=12:
		return false
	for i in hair.get_blend_shape_count():
		var key: StringName = hair.mesh.get_blend_shape_name(i)
		var lip := actor.face.find_blend_shape_by_name(key)
		if lip<0 or not is_equal_approx(hair.get_blend_shape_value(i),actor.face.get_blend_shape_value(lip)):
			return false
	return true

func _active(mesh: MeshInstance3D, prefix: String, seen: Dictionary) -> bool:
	var active := false
	for index in mesh.get_blend_shape_count():
		var key := String(mesh.mesh.get_blend_shape_name(index))
		if key.begins_with(prefix) and mesh.get_blend_shape_value(index)>.05:
			seen[key] = true
			active = true
	return active

func _tab() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	game._input(key)

func _supports(actor: Actor) -> bool:
	var r := actor._joint("hand_r")
	var l := actor._joint("hand_l")
	if absf(r.y-actor.place.right.y-actor.motion.right_hand.y)>.002:
		return false
	if actor.place.on_helmet:
		return l.distance_to(actor.place.left)<.001
	return absf(l.y-actor.place.left.y-actor.motion.left_hand.y)<.002

## Reconstruir la huella plana a partir del pivote que carga el peso.
## Al rodar sobre el talón o la punta, el tobillo sí tiene que desplazarse.
func _print_at(body: Actor, side: String) -> Vector3:
	var foot := "foot_"+side
	var ankle := body._rest(foot)
	var pose := body.transform*body.rig.get_bone_global_pose(body.rig.find_bone(foot))
	var toe := body._rest("ball_"+side)-ankle
	var pivot := toe if pose.basis.z.y<0. else Vector3(0.,-ankle.y,-ankle.y*.53)
	var yaw := atan2(pose.basis.z.x,pose.basis.z.z)
	return pose*pivot-Basis(Vector3.UP,yaw)*pivot-Vector3.UP*ankle.y

func _test_cycle() -> void:
	var bank := preload("res://data/personal/animaciones/hangar.tres")
	var supported := true
	for name in CrewMotion.GESTURES:
		supported = supported and bank.has_animation(name)
		if name!=&"apoyo":
			supported = supported and CrewMotion.HANDS.has_animation(name)
	var motion := CrewMotion.new()
	var cue := RadioCue.new()
	cue.gesture = &"paso"
	motion.progress = .5
	motion.sample(preload("res://data/personal/fichas/oficial.tres"),cue,true,0.,1./24.)
	_check(supported and motion.left_hand==Vector3.ZERO and motion.right_hand==Vector3.ZERO,
			"el diálogo reconoce sus gestos y descarta clips de otras tareas")
	var viewer := preload("res://tests/Marcha.tscn").instantiate()
	add_child(viewer)
	viewer.set_process(false)
	var lead := viewer.figures[1] as Actor
	var clip := (viewer.players[1] as AnimationPlayer).get_animation(&"marcha")
	var closed := clip.loop_mode==Animation.LOOP_LINEAR and is_equal_approx(clip.length,1.)
	for track in clip.get_track_count():
		var first: Variant = clip.track_get_key_value(track,0)
		var end: Variant = clip.track_get_key_value(track,clip.track_get_key_count(track)-1)
		if first is Quaternion:
			closed = closed and absf(first.dot(end))>.99999
		else:
			closed = closed and first.distance_to(end)<.0001
	_check(closed,"la acción de Blender cierra la zancada en un segundo sin repetir el contacto")
	var heights := PackedFloat32Array()
	var knees := PackedFloat32Array()
	var transfer := true
	var rolling := true
	var opposition := true
	var carry := true
	var hand := 0.
	for frame in 24:
		viewer.pose(frame)
		var ankle := "l" if frame<12 else "r"
		var pole := _print_at(lead,ankle)
		var side := 1. if frame<12 else -1.
		# La distancia del clip en el lugar tiene que coincidir con la de las rutas.
		pole.z += Actor.Walk.STEP*float(frame%12)/12.
		var mark := Vector3(side*Actor.Walk.TRACK,0.,Actor.Walk.STEP*.5)
		rolling = rolling and pole.distance_to(mark)<.001
		var calf := lead._joint("calf_"+ankle)
		var femur := calf-lead._joint("thigh_"+ankle)
		knees.append(rad_to_deg(femur.angle_to(lead._joint("foot_"+ankle)-calf)))
		var pelvis := lead._joint("pelvis")
		heights.append(pelvis.y)
		if frame%12==6:
			transfer = transfer and side*pelvis.x>.017 and side*pelvis.x<Actor.Walk.TRACK
		if frame%12==0:
			var thighs := lead._joint("thigh_l").z-lead._joint("thigh_r").z
			var shoulders := lead._joint("upperarm_l").z-lead._joint("upperarm_r").z
			opposition = opposition and side*thighs>.01 and side*shoulders<-.02
			hand = lead._joint("hand_"+ankle).z
		if frame%12==1:
			carry = carry and lead._joint("hand_"+ankle).z<hand-.01
	_check(rolling and opposition and carry,
			"los talones y las puntas conservan la huella, los hombros contrarrotan y la mano llega después")
	var load := true
	for i: int in [0,12]:
		var peak := maxf(knees[i+1],maxf(knees[i+2],knees[i+3]))
		load = load and peak>14. and peak<24. and peak>knees[i]+4. and knees[i+6]<peak-3.
		load = load and heights[i+3]>heights[i] and heights[i+6]>heights[i]+.02
	_check(load and transfer,"la rodilla amortigua, la pelvis recupera altura y el peso pasa al pie de apoyo")
	viewer.blocking = true
	viewer.pose(5.)
	var wrist := lead._joint("hand_r")
	viewer.pose(3.)
	_check(wrist.is_equal_approx(lead._joint("hand_r")) and viewer.frame==3,
			"en el visor las poses se sostienen tres cuadros sin interpolar")
	viewer.free()

## Barrer también el final de las rutas, que queda fuera del plano de salida.
func _paths(actors: Dictionary) -> void:
	for rate in [24,60,120]:
		var secure := true
		var attached := true
		for body: Actor in actors.values():
			var duration := body.place.step_seconds*body.place.footprints.size()
			var anchors := {}
			for i in ceili(duration*rate)+1:
				body.transform = body.walk.sample(float(i)/rate)
				body.boot_contact()
				var patch := body.transform*body._floor_patch.position
				attached = attached and is_equal_approx(patch.y,.002)
				var grounded := false
				for side in ["l","r"]:
					var foot := _print_at(body,side)
					if absf(foot.y)>.00001:
						anchors.erase(side)
						continue
					grounded = true
					if anchors.has(side):
						secure = secure and foot.distance_to(anchors[side])<.001
					else:
						anchors[side] = foot
				secure = secure and grounded
			var rest := body.transform
			var leg := body._joint("calf_l")
			body.transform = body.walk.sample(duration+1.)
			secure = secure and rest.is_equal_approx(body.transform) and leg.is_equal_approx(body._joint("calf_l"))
			body.transform = body.walk.sample(0.)
		_check(secure,"huellas estables durante el giro y después de detenerse a %d Hz" % rate)
		_check(attached,"la sombra de cada par de botas sigue el piso durante todo el giro a %d Hz" % rate)

func _departure(review: Node, film: MissionFilm) -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_S
	review._input(key)
	var actors: Dictionary = film.stage.get("crew")
	var extras: Array = film.stage.get("mechanics")
	var before := {}
	for extra in extras:
		before[extra] = extra.transform*extra._joint("hand_r")
	var stepping := {}
	var free_hands := {}
	var flexion := {}
	var helmets := {}
	var anchors := {}
	var stable := true
	var support := true
	var board := true
	# Extensión del tablero en X,Z, en las coordenadas de Mesa (tools/hangar.py).
	var surface := Rect2(4.58,5.21,3.64,2.18)
	for i in 156:
		film._process(1./30.)
		for body: Actor in actors.values():
			var grounded := 0
			for side: String in ["l","r"]:
				var foot := _print_at(body,side)
				var tag := String(body.id)+side
				support = support and foot.y>-.0001
				if absf(foot.y)<.0001:
					grounded += 1
					if anchors.has(tag):
						support = support and foot.distance_to(anchors[tag])<.001
					else:
						anchors[tag] = foot
				else:
					anchors.erase(tag)
				if foot.y>.027:
					stepping[tag] = true
			support = support and grounded>0
			if not body.helmet or body.departure<.72:
				continue
			if body.walk.moving>.9:
				var free := "r" if body.place.on_helmet else "l"
				var bone := body.rig.find_bone("ring_02_"+free)
				var bend := body.rig.get_bone_pose_rotation(bone)
				if not free_hands.has(body.id):
					free_hands[body.id] = bend
				if bend.angle_to(free_hands[body.id])>.12:
					flexion[body.id] = true
			var hand := "hand_l" if body.place.on_helmet else "hand_r"
			var wrist := body.transform*body._joint(hand)
			var shell := body.place.helmet.transform*body.helmet.transform
			var grip := shell.affine_inverse()*wrist
			if not helmets.has(body.id):
				helmets[body.id] = grip
			stable = stable and grip.distance_to(helmets[body.id])<.002
			if surface.has_point(Vector2(wrist.x,wrist.z)):
				board = board and wrist.y>1.09
			var center := shell*Vector3(0.,Actor.HELMET_CENTER,0.)
			if surface.has_point(Vector2(center.x,center.z)):
				board = board and center.y>1.06+Actor.HELMET_CENTER
			if body.departure>1.:
				board = board and not body.helmet_contact.visible
	var lead := actors[&"uno"] as Actor
	var wing := actors[&"dos"] as Actor
	var chief := actors[&"jefe"] as Actor
	_check(support and stepping.size()==6 and lead.position.x<4. and wing.position.z<6.9
			and chief.position.z<4.65,"S muestra la salida, alternan los pies sin patinar y Operaciones se aparta")
	_check(stable and board and helmets.size()==2,"los dos cascos despejan la mesa y acompañan a la mano que los levantó")
	_check(flexion.size()==2,"los dos pilotos flexionan los dedos de la mano libre al caminar")
	var animated := extras.size()==5
	for extra in extras:
		animated = animated and before[extra].distance_to(extra.transform*extra._joint("hand_r"))>.005
	_check(animated,"los cinco mecánicos trabajan o caminan durante la salida")
	film.set_paused(true)
	var position_before := lead.transform
	var helmet_before := lead.helmet.global_transform
	film.toggle_portraits()
	film._process(.35)
	var hidden: bool = not lead.helmet.is_visible_in_tree() and not extras[0].is_visible_in_tree()
	film.toggle_portraits()
	_check(hidden and lead.transform==position_before and lead.helmet.global_transform==helmet_before,
			"la pausa y Tab conservan el paso y ocultan también los cascos en el aire")
	key.keycode = KEY_1
	review._input(key)
	_check(lead.transform==lead.place.transform and lead.helmet.transform==Transform3D.IDENTITY
			and lead.helmet_contact.visible and is_zero_approx(lead.helmet_contact.transparency)
			and lead._joint("foot_r").is_equal_approx(lead._rest("foot_r")),
			"volver al comienzo devuelve los personajes y cascos a sus marcas")
	_paths(actors)

func _test_reduced_plan() -> void:
	game._play_film(game.mission.briefing)
	var crew: Dictionary = game.film.stage.get("crew")
	var chief := crew[&"jefe"] as Actor
	var wrist := chief._joint("hand_r")
	var shoulder := chief._joint("upperarm_l")
	for i in 52:
		await get_tree().process_frame
	_check(game.film.radio.key==&"previa" and wrist.is_equal_approx(chief._joint("hand_r"))
			and shoulder.is_equal_approx(chief._joint("upperarm_l")),
			"reducir movimiento conserva la postura durante el diálogo del hangar")
	for i in 115:
		await get_tree().process_frame
	var lead := crew[&"uno"] as Actor
	_check(game.film.radio.key==&"partes" and not _active(lead.face,"",{})
			and not _active(lead.rig.get_node("Ojos"),"",{}) and not _active(lead.rig.get_node("Dientes"),"",{}),
			"reducir movimiento mantiene en reposo los ojos, la boca y la mandíbula de Uno")
	game._finish_film()

func _test_portraits(film: MissionFilm) -> void:
	var radio := film.radio
	var cam := film.camera.transform
	var voice := radio.voice.stream
	var progress := radio.progress()
	var people := (film.stage as FilmStage).people
	_tab()
	await get_tree().process_frame
	_check(film.paused and film.portraits_only and not people.visible and cam!=film.camera.transform
			and radio.voice.stream==voice and radio.voice.stream_paused and radio.progress()==progress,
			"Tab durante la pausa cambia el plano sin reiniciar la frase")
	_check(radio.portrait and radio._photo.visible and not radio._screen
			and radio.portrait.sheet==preload("res://assets/textures/hangar/oficial.png")
			and radio._photo.material.shader==preload("res://shaders/retrato_hangar.gdshader"),
			"Operaciones usa su silueta sin señal de cinta ni ventana 3D")
	_tab()
	_check(not film.portraits_only and people.visible and cam.is_equal_approx(film.camera.transform)
			and not radio.portrait and not radio._photo.visible,"Tab recupera el elenco y el plano original")

func _cast_check(review: Node, original: MissionFilm) -> void:
	var mission: MissionDef = review.get("mission")
	var roster := mission.roster
	var key := InputEventKey.new()
	key.pressed = true
	var pilot := roster.at(&"uno")
	var wing := roster.at(&"dos")
	var ground := original.stage.get("crew") as Dictionary
	var first := ground[&"uno"] as Actor
	var second := ground[&"dos"] as Actor
	var chief := ground[&"jefe"] as Actor
	_check(_lapels(chief),"la campera cubre la camisa a ambos lados de la corbata")
	var mats := {}
	var bumps := {}
	for actor: Actor in [first,second,chief]:
		mats[actor.member.skin_detail] = true
		bumps[actor.member.skin_relief] = true
	_check(mats.size()==3 and bumps.size()==3,"cada rostro usa su propio matiz y relieve")
	var identity := roster.at(&"torre").member
	_check(roster.issues(mission.dialogue).is_empty() and identity.body.is_empty() and identity.avatar!=null,
			"reparto válido y Torre por radio sin cargar un cuerpo")
	var old := mission.duplicate() as MissionDef
	old.roster = null
	_check(old.cast_dialogue()==mission.dialogue,"se conserva el banco de las misiones sin reparto")
	var rig := first.rig
	var peer := second.rig
	var shared := pilot.ground
	var independent := shared.duplicate() as FlightKit
	independent.cloth = Vector3(.52,.41,.36)
	independent.right_arm = null
	independent.left_arm = preload("res://assets/textures/distintivos/bandera.svg")
	independent.harness = false
	CrewModel.dress(peer,shared)
	CrewModel.dress(rig,independent)
	var cloth := peer.get_node("Uniforme").material_override as ShaderMaterial
	var other := rig.get_node("Uniforme").material_override as ShaderMaterial
	_check(cloth!=other and cloth.get_shader_parameter(&"tono")==shared.cloth
			and other.get_shader_parameter(&"tono")==independent.cloth
			and not rig.get_node("MangaDerecha").visible and rig.get_node("MangaIzquierda").visible
			and not rig.get_node("Correaje").visible and not rig.get_node("Hebillas").visible
			and peer.get_node("Correaje").visible and peer.get_node("MangaDerecha").visible
			and not peer.get_node("MangaIzquierda").visible and peer.get_node("Pecho").visible,
			"color, correaje y distintivos se separan incluso partiendo del mismo conjunto")
	CrewModel.dress(rig,shared)
	CrewModel.dress(peer,wing.ground)
	var example := Actor.new()
	var dummy := Node3D.new()
	_check(not example._validate_body(dummy) and example.issues.has("Skeleton3D"),
			"un modelo sin esqueleto se rechaza antes de intentar la postura")
	dummy.free()
	example.free()
	var missing := CrewModel.dress(chief.rig,shared)
	_check(missing.has("Correaje") and missing.has("Mameluco"),"diagnóstico de una pieza incompatible")
	CrewModel.dress(chief.rig,roster.at(&"jefe").ground)
	var blink := false
	var feet := true
	for n in 120:
		var t := n/30.
		first.pose(.2,.3,.0,.0,t)
		second.pose(-.2,.2,.0,.0,t)
		blink = blink or absf(first.expression.blink_at(t+first.member.phase*1.81)
				-second.expression.blink_at(t+second.member.phase*1.81))>.7
		for actor: Actor in [first,second]:
			for bone in ["foot_l","foot_r"]:
				feet = feet and actor._rest(bone).is_equal_approx(actor._joint(bone))
	_check(blink and feet,"los pilotos no parpadean a coro y conservan los apoyos de los pies")
	var inspection := true
	for code in [KEY_7,KEY_8,KEY_9]:
		key.keycode = code
		review._input(key)
		review._process(0.)
		var suite := review.get("suite") as Studio
		var mannequin := suite.figure.rig
		_speech(suite.figure,original.radio.bank.cues[0])
		inspection = inspection and original.paused and suite.camera.current and not original.stage.visible
		key.keycode = KEY_F
		review._input(key)
		review._process(0.)
		var eyes := mannequin.get_node("Ojos") as MeshInstance3D
		inspection = inspection and suite.camera.position.z<.85 and absf(suite.camera.position.y-eyes.get_aabb().get_center().y)<.05
		key.keycode = KEY_U
		review._input(key)
		review._process(0.)
		# La cámara acaba de moverse. Medir en su espacio local antes de
		# que el renderizador actualice la proyección del próximo cuadro.
		var to_camera := suite.camera.transform.affine_inverse()*suite.figure.transform
		var left := to_camera*suite.figure._joint("upperarm_l")
		var right := to_camera*suite.figure._joint("upperarm_r")
		var scale_at_eye := tan(deg_to_rad(suite.camera.fov*.5))
		for p: Vector3 in [left,right,to_camera*suite.figure._joint("neck_01")]:
			inspection = inspection and maxf(absf(p.x),absf(p.y)) < -p.z*scale_at_eye
		inspection = inspection and absf(left.x-right.x) > -.43*(left.z+right.z)*scale_at_eye
		key.keycode = KEY_R
		review._input(key)
		review._process(0.)
		inspection = inspection and suite.camera.position.z>4.
		if code!=KEY_9:
			for i in 4:
				key.keycode = KEY_C
				review._input(key)
				var ready := i==0
				var sealed := i in [1,2]
				for part in ["Chaleco","Guantes","Casco","Visor","Mascara"]:
					inspection = inspection and mannequin.get_node(part).visible==ready
				if ready:
					inspection = inspection and _helmet(mannequin,suite.variants[suite.index].shell)
				inspection = inspection and mannequin.get_node("Manos").visible!=ready \
						and mannequin.get_node("Cabello").visible!=ready \
						and mannequin.get_node("Proteccion").visible==sealed \
						and mannequin.get_node("Mameluco").visible!=sealed \
						and mannequin.get_node("Panuelo").visible==suite.variants[suite.index].scarf
		else:
			inspection = inspection and mannequin.get_node("Campera").visible
	_check(inspection,"el visor alterna los conjuntos de ambos pilotos y la campera del oficial")
	var original_mesa := original.stage.get_node("Mesa/Carta").global_position as Vector3
	key.keycode = KEY_0
	review._input(key)
	var movie := review.get("film") as MissionFilm
	var copy := review.get("mission") as MissionDef
	var alt := copy.roster
	var cross := movie.stage.get("crew") as Dictionary
	var changed := alt.issues(copy.dialogue).is_empty() and copy.dialogue==mission.dialogue
	for i in mission.dialogue.cues.size():
		var source := mission.dialogue.cues[i]
		var cast := movie.radio.bank.cues[i]
		var post := alt.at(source.role.id)
		changed = changed and source.text==cast.text and source.gesture==cast.gesture \
				and source.focus==cast.focus and source.partner_window==cast.partner_window \
				and source.chart_window==cast.chart_window and cast.role.badge==source.role.badge \
				and cast.role.voice==post.member.voice and absf(cast.duration()-source.duration())<.018
		if post.aircraft>=0:
			changed = changed and source.role.voice!=cast.role.voice and cast.audio!=source.audio \
					and cast.role.cutout==post.member.portrait and cast.role.avatar==post.member.avatar \
					and cast.role.location.ends_with(post.registration) and cast.levels.length()>0
		if not source.gesture.is_empty():
			changed = changed and not cast.visemes.is_empty() and cast.visemes.length()==cast.levels.length()
	_check(changed and alt.aircraft(1).member.identity==pilot.member.identity and alt.aircraft(0).member.identity==wing.member.identity,
			"intercambiar pilotos conserva el guion, reasigna las 17 tomas, retratos e indicativos")
	var offset: Vector3 = movie.stage.get_node("Mesa/Carta").global_position-original_mesa
	var moves: bool = offset.length()>.5 and movie.stage.get_node("Mesa/Operaciones").global_position.is_equal_approx(offset)
	for actor: Actor in cross.values():
		moves = moves and actor.transform==actor.place.transform and actor.member==alt.at(actor.id).member and _uniform(actor)
	var track := movie.radio.bank.schedule(&"pareja")
	var spoken := {}
	for entry in track:
		for i in 61:
			movie.stage.sample(i*.05)
			movie.stage.perform(entry.cue,.55,i/60.,.05)
			for actor: Actor in cross.values():
				moves = moves and _supports(actor)
				if _active(actor.face,"Boca_",{}):
					spoken[actor.member.identity] = true
	_check(moves and spoken.has_all([pilot.member.identity,wing.member.identity]),
			"mesa desplazada, nuevo reparto, mismos gestos y contacto con el tablero y el casco")
	var role := alt.aircraft(1)
	var take := role.member.takes
	role.member.takes = null
	var silent := copy.cast_dialogue().schedule(&"pareja")[1].cue
	_check(not silent.audio and silent.visemes.is_empty() and not alt.issues(copy.dialogue).is_empty()
			and is_equal_approx(silent.duration(),mission.dialogue.schedule(&"pareja")[1].cue.duration()),
			"una toma ausente queda indicada y jamás se reproduce con una voz ajena")
	role.member.takes = take
	role.callsign = "Prueba"
	var replaced := copy.cast_dialogue().schedule(&"pareja")[1].cue
	_check(replaced.role.badge=="Prueba" and mission.dialogue.schedule(&"pareja")[1].cue.role.badge=="Dos"
			and replaced.role.voice==pilot.member.voice and replaced.role.location.ends_with(wing.registration),
			"otro indicativo y otro avión no cambian la identidad ni la salida original")
	movie.stop()

func _test_review() -> void:
	var review := preload("res://tests/Personal.tscn").instantiate()
	add_child(review)
	var film := review.get("film") as MissionFilm
	if not film:
		_check(false,"carga del visor de personajes")
		review.queue_free()
		return
	var key := InputEventKey.new()
	key.pressed = true
	for code in [KEY_3,KEY_5,KEY_SPACE,KEY_V]:
		key.keycode = code
		review._input(key)
	await get_tree().process_frame
	_check(film.paused and film.radio.key==&"partes" and film.camera_shot()==film.sequence.shots[0].reverse
			and not review.get("candidate"),"el visor permite ir a Uno con 5 y alternar el modelo en pausa")
	var lead := film.stage.get("crew")[&"uno"] as Actor
	var volume := film.radio.voice.volume_db
	for code in [KEY_M,KEY_H]:
		key.keycode = code
		review._input(key)
	_check((film.radio.voice.volume_db<=-80.)!=(volume<=-80.) and not review.get("signals").visible
			and film.paused and lead.gaze.y>.27,"el visor conserva la mirada a la carta al alternar voz y subtítulos")
	for code in [KEY_M,KEY_H]:
		key.keycode = code
		review._input(key)
	_check(is_equal_approx(volume,film.radio.voice.volume_db) and review.get("signals").visible,
			"el visor recupera la voz y el texto sin cambiar la toma")
	var front := film.camera.position
	for code in [KEY_V,KEY_TAB,KEY_6,KEY_SPACE]:
		key.keycode = code
		review._input(key)
	review._process(0.)
	_check(film.paused and not film.portraits_only and review.get("nape")
			and front.distance_to(film.camera.position)>.9,"el 6 muestra la nuca de Uno desde el lado opuesto")
	key.keycode = KEY_5
	review._input(key)
	review._process(0.)
	_check(not review.get("nape") and film.camera.position.distance_to(front)<.01,
			"el 5 recupera el contraplano original")
	_departure(review,film)
	_cast_check(review,film)
	review.queue_free()

func _test() -> void:
	_channel()
	_turns()
	_phrasing()
	game = preload("res://scenes/Campaign.tscn").instantiate()
	game.missions[0] = preload("res://data/campaign/observacion.tres")
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	game._apply()
	var bank := game.mission.dialogue
	var valid := true
	var roles := {}
	var ids := {}
	for cue in bank.cues:
		valid = valid and not ids.has(cue.id) and not cue.text.is_empty() and cue.audio != null and not cue.audio.has_loop()
		valid = valid and cue.role != null and not cue.role.id.is_empty() and not cue.levels.is_empty()
		valid = valid and (cue.visemes.is_empty() or cue.visemes.length()==cue.levels.length())
		ids[cue.id] = true
		roles[cue.role] = true
	_check(valid and ids.size()==24 and roles.size()==4,"24 tomas, cuatro identidades y audios de una sola reproducción")
	game.choose(&"brief")
	game.choose(&"plan")
	while game._plan_requested:
		await get_tree().process_frame
	var film := game.film
	for i in 32:
		await get_tree().process_frame
	var cam := film.camera.transform
	var time := film.elapsed
	var crew: Dictionary = film.stage.get("crew")
	for id in crew:
		_check(_uniform(crew[id]),"piel, vestuario, herrajes y esqueleto de "+String(id))
	_props(film,crew)
	var rig := (crew[&"jefe"] as Actor).rig
	var head := rig.find_bone("head")
	var pose := rig.get_bone_global_pose(head)
	var left := rig.get_bone_global_pose(rig.find_bone("hand_l")).origin
	var right := rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	_check(absf(left.y-1.098)<.002 and absf(right.y-1.098)<.002 and left.x-right.x>.38,
		"Operaciones apoya las dos manos a la altura de la mesa")
	_check(not film.ambience.playing and not film.ambience.stream,"el hangar no reproduce la turbina")
	var parked := 0
	for child in film.stage.get_children():
		if child is JetExterior and child.get_node("Puesto").visible and not child.get_node("Piloto").visible:
			parked += 1
	_check(parked==2 and crew.size()==3 and crew.has(&"uno") and crew.has(&"dos"),
		"tres personas en la mesa y dos aviones sin tripulantes en el hangar")
	_check(film.camera.current and film.radio.in_person and film.radio.key==&"previa"
			and not film.radio.portrait and not film.radio._photo.visible and not film.radio._screen,
			"conversación en persona sin retrato de radio")
	film.set_paused(true)
	for i in 8:
		await get_tree().process_frame
	_check(time==film.elapsed and cam==film.camera.transform and film.radio.voice.stream_paused
			and pose.is_equal_approx(rig.get_bone_global_pose(head))
			and right.is_equal_approx(rig.get_bone_global_pose(rig.find_bone("hand_r")).origin),
			"la pausa conserva cámara, poses y audio del plan")
	await _test_portraits(film)
	film.set_paused(false)
	var spoken := {}
	var mouths := {}
	var lead := crew[&"uno"] as Actor
	var suit := lead.rig.get_node("Uniforme") as MeshInstance3D
	var left_fold := suit.find_blend_shape_by_name(&"Codo_l")
	var right_fold := suit.find_blend_shape_by_name(&"Codo_r")
	var low := Vector2.ONE
	var high := Vector2.ZERO
	var closing := lead.face.find_blend_shape_by_name(&"Parpadeo")
	var arc := lead.face.find_blend_shape_by_name(&"Arco")
	var closed := false
	var curved := false
	var lips := {}
	var facial := {}
	var listening := {}
	var waiting := false
	var glance := false
	var contact := false
	var sealed := true
	var eyes := lead.rig.get_node("Ojos") as MeshInstance3D
	var up := eyes.find_blend_shape_by_name(&"OjoArriba")
	var press := lead.face.find_blend_shape_by_name(&"Boca_M")
	var jaw := lead.rig.get_node("Dientes") as MeshInstance3D
	var reverse := false
	var shots := {}
	var acts := false
	var in_person := true
	var cutouts := {}
	var wrists := {}
	var gestures := {}
	var raised := {}
	var returned := {}
	var chief := crew[&"jefe"] as Actor
	var wing := crew[&"dos"] as Actor
	var follows_lip := not chief.rig.has_node("Bigote")
	var addresses := {}
	var to_partner := false
	var acknowledges := false
	var reads_chart := false
	var looks_back := false
	var fingertip := false
	var thumb_down := true
	var max_spread := 0.
	var relaxes := false
	var supports := true
	var bending := false
	var flexing := false
	var chest := rig.find_bone("spine_03")
	var finger := rig.find_bone("index_01_r")
	var start_chest := rig.get_bone_global_pose(chest).basis
	var start_finger := rig.get_bone_pose_rotation(finger)
	for actor: Actor in crew.values():
		wrists[actor.id] = actor._joint("hand_r")
	for i in 1250:
		if not game.film:
			break
		shots[film.shot_index] = true
		follows_lip = follows_lip and _tracks_lip(wing)
		if film.radio.key==&"orden":
			addresses[chief.motion.subject] = true
			var pads := chief._hands["r"].pads(chief.rig,chief._shadows["r"].position)
			fingertip = fingertip or pads[1].y-pads[3].y>.005
			thumb_down = thumb_down and pads[0].y>.002 and pads[0].y<.015
		elif film.radio.key==&"coordinacion":
			# El índice se separa del resto mientras la mano sigue en el aire.
			if lead.motion.right_hand.y>.09:
				var index := lead.rig.get_bone_pose_rotation(lead.rig.find_bone("index_02_r"))
				var ring := lead.rig.get_bone_pose_rotation(lead.rig.find_bone("ring_02_r"))
				var spread := index.angle_to(ring)
				max_spread = maxf(max_spread,spread)
				relaxes = relaxes or (max_spread>.65 and spread<max_spread*.5)
			reads_chart = reads_chart or (lead.motion.glancing and lead.gaze.y>.26 and not wing.motion.reading)
			looks_back = looks_back or (reads_chart and not lead.motion.reading and lead.gaze.x>.78 and lead.gaze.y<.1)
		elif film.radio.key==&"listos":
			to_partner = to_partner or lead.motion.subject==wing.id
		elif film.radio.key==&"conforme":
			acknowledges = acknowledges or wing.motion.fingers.y>.52
		if closing>=0 and arc>=0:
			var blink := lead.face.get_blend_shape_value(closing)
			var bend := lead.face.get_blend_shape_value(arc)
			closed = closed or (blink>.99 and bend<.04)
			curved = curved or (bend>.8 and is_equal_approx(bend,4.*blink*(1.-blink)))
		if left_fold>=0 and right_fold>=0 and film.shot_index<4:
			var folds := Vector2(suit.get_blend_shape_value(left_fold),suit.get_blend_shape_value(right_fold))
			low = low.min(folds)
			high = high.max(folds)
		for actor: Actor in crew.values():
			if film.shot_index<4:
				supports = supports and _supports(actor)
				var side := "l" if actor==chief else "r"
				var height := actor._joint("hand_"+side).y-1.099
				if height>.125 and film.radio.current and film.radio.current.role.id==actor.id:
					raised[actor.id] = true
				if height<.002 and raised.has(actor.id):
					returned[actor.id] = true
			if actor._joint("hand_r").distance_to(wrists[actor.id])>.009:
				gestures[actor.id] = true
		bending = bending or start_chest.z.distance_to(rig.get_bone_global_pose(chest).basis.z)>.014
		flexing = flexing or start_finger.angle_to(rig.get_bone_pose_rotation(finger))>.065
		if film.radio.key==&"previa":
			_active(lead.face,"Presion",listening)
			_active(lead.face,"ParpadoInferior",listening)
		elif film.radio.key==&"partes":
			glance = glance or (up>=0 and eyes.get_blend_shape_value(up)>.36 and lead.gaze.y>.27)
			_active(lead.face,"Mejillas",facial)
			_active(lead.face,"Alzar",facial)
			_active(lead.rig.get_node("Cejas"),"Duda",facial)
			if press>=0 and lead.face.get_blend_shape_value(press)>.82:
				contact = true
				sealed = sealed and is_zero_approx(jaw.get_blend_shape_value(0))
		elif film.shot_index==0 and not film.radio.current and spoken.has(&"partes"):
			waiting = waiting or _active(lead.face,"Duda",{})
		if film.radio.current:
			if film.radio.key==&"partes" and film.radio.progress()>.2 and not reverse:
				var question := film.camera_shot()
				_tab()
				var cutaway := film.camera_shot()
				_tab()
				reverse = question==film.sequence.shots[0].reverse and cutaway==film.sequence.shots[0].cutaway \
						and film.camera_shot()==question
			if not spoken.has(film.radio.key):
				_tab()
				var image := film.radio.portrait
				if image and image.sheet and image.sheet==film.radio.current.role.cutout:
					cutouts[film.radio.key] = true
				_tab()
			spoken[film.radio.key] = true
			in_person = in_person and crew.has(film.radio.current.role.id) and not film.radio.portrait
			acts = acts or not pose.is_equal_approx(rig.get_bone_global_pose(head))
			if film.radio.current.role.id==&"uno":
				if _active(lead.face,"Boca_",facial):
					mouths[lead.id] = true
					lips[film.radio.key] = true
				_active(lead.rig.get_node("Cejas"),"Pregunta",facial)
				_active(lead.rig.get_node("Dientes"),"Mandibula",facial)
				_active(lead.rig.get_node("Ojos"),"Ojo",facial)
			for actor: Actor in crew.values():
				if _active(actor.face,"Boca_",{}):
					mouths[actor.id] = true
		await get_tree().process_frame
	_check(shots.size()==5 and spoken.size()==8 and acts and in_person,
		"cinco planos, ocho parlamentos presenciales y movimiento de los actores")
	_check(follows_lip and mouths.has(&"jefe"),
			"el oficial afeitado articula su orden y el bigote de Dos acompaña las doce formas del labio")
	_check(addresses.has_all([&"uno",&"dos"]) and to_partner and acknowledges,
			"Operaciones busca a los dos pilotos, Dos aprieta el casco y Uno le da la salida")
	_check(reads_chart and looks_back,"Uno consulta la carta y vuelve a Dos mientras el numeral sigue escuchándolo")
	_check(fingertip and thumb_down,"al enfatizar la orden Operaciones levanta el índice y mantiene apoyado el pulgar")
	_check(relaxes,"Uno señala a Dos y relaja los dedos antes de volver a la mesa")
	_check(mouths.size()==3,"los tres personajes articulan sus líneas en la mesa")
	_check(curved and closed,"los párpados de Uno describen el arco intermedio y llegan a cerrarse")
	_check(listening.has_all(["Presion","ParpadoInferior"]) and glance,
			"Uno reacciona al escuchar y levanta los ojos antes que la cabeza")
	_check(contact and sealed,"la mandíbula cierra al juntar los labios en M o P")
	_check(waiting and facial.has_all(["Mejillas","Alzar","Duda"]),
			"la pregunta mueve mejillas, ceja y párpados y la expresión continúa durante la pausa")
	_check(high.x-low.x>.3 and high.y-low.y>.05,
			"cada manga de Uno responde al movimiento de su codo")
	_check(reverse,"la pregunta corta a Uno y Tab recupera el contraplano al volver a 3D")
	_check(lips.has_all([&"partes",&"coordinacion",&"listos"]) and facial.has_all([
			"Boca_A","Boca_E","Boca_I","Boca_O","Boca_U","Boca_M","Boca_L","Boca_F","Boca_S"]),
			"Uno pronuncia las tres líneas del hangar con nueve formas de boca")
	_check(facial.has_all(["Pregunta","Mandibula"]) and ("OjoIzq" in facial or "OjoDer" in facial),
			"Uno acompaña la voz con cejas, mandíbula y movimientos de los ojos")
	_check(gestures.size()==3 and bending and flexing,"los tres gesticulan y Operaciones articula tronco y dedos")
	_check(supports and returned.size()==3,"los tres levantan una mano al hablar y recuperan el apoyo, Dos mantiene la otra en el casco")
	_check(cutouts.size()==8,"las ocho líneas tienen retrato de tierra")
	_check(game.run!=null and game.run.camera.current and not game.film and game.south.visible,
			"el plan termina solo y entrega el control una vez")
	if game.run:
		var pilot_plane := game.run.player
		var lead_mesh := pilot_plane.jet_exterior.get_node("Piloto") as MeshInstance3D
		var wing_mesh := game.run.wingman.jet_exterior.get_node("Piloto") as MeshInstance3D
		var lead_paint := lead_mesh.get_surface_override_material(0) as StandardMaterial3D
		var wing_paint := wing_mesh.get_surface_override_material(0) as StandardMaterial3D
		_check(lead_paint!=null and wing_paint!=null and lead_paint.albedo_color!=wing_paint.albedo_color
				and lead_mesh.get_surface_override_material(1)!=wing_mesh.get_surface_override_material(1)
				and lead_mesh.mesh==wing_mesh.mesh,"dobles ligeros de cabina con ropa y cascos independientes")
		_check(pilot_plane.jet_exterior.get_node("Piloto").visible,"el piloto ocupa la cabina al iniciar el vuelo")
		var director := game.run.director
		pilot_plane.reset_state(Vector3.UP*20.,Basis.IDENTITY,45.,.5,.75)
		var x := director.definition.passage_at+10.
		var stable := director.definition.passage_stable_s
		var can_cut := director._passage_ready(x,stable*.75)
		pilot_plane.intent.roll = .4
		can_cut = can_cut or director._passage_ready(x,stable)
		pilot_plane.intent.roll = 0.
		can_cut = can_cut or director._passage_ready(x,stable*.75)
		_check(not can_cut and director._passage_ready(x,stable*.3), "el cruce exige un tramo estable después de maniobrar")
		_check(not director._passage_ready(director.definition.report_at,stable), "no hay corte al llegar al contacto")
		director._practice(director.definition.descent_at,.01)
		_check(director.lesson != null and director.lesson.task == FlightLesson.Task.LOW_PASS,
			"al retomar más adelante se descartan las prácticas vencidas")
		var radio := game.run.radio
		radio.play(&"llamada")
		var tower := radio.portrait
		tower.speak(.42,.84,false)
		_check(tower.sheet==preload("res://assets/textures/torre.png") and tower.pose==2
				and radio._photo.visible and radio._photo.material.shader==preload("res://shaders/senal.gdshader"),
				"Torre recupera su hoja original y abre la boca con la señal de voz")
		radio.play(&"motor")
		_check(radio.portrait.sheet==preload("res://assets/textures/numeral.png"),"Dos tiene una hoja propia")
		radio.play(&"mercante")
		var pilot := radio.portrait
		pilot.speak(1.,.8,false)
		_check(pilot.sheet==preload("res://assets/textures/piloto.png") and pilot.masked
				and pilot.pose==2 and not radio._screen, "el guía enmascarado mira los instrumentos sin renderizar otro mundo")
		pilot.speak(1.52,.5,false)
		_check(pilot.pose==3,"el piloto parpadea")
		game.settings.reduced = true
		game.settings.voice = false
		game._apply()
		_check(pilot.pose==0 and radio._signal.get_shader_parameter(&"motion")==0.
				and radio.subtitles and radio.voice.volume_db<=-70.,
			"movimiento reducido congela la cinta y la cara, el silencio conserva el texto")
		game.settings.faces = false
		game._apply()
		_check(not radio.portrait and not radio._photo.visible and not radio._screen,
			"al ocultar los retratos desaparece la señal VHS")
		await _test_reduced_plan()
		game._play_film(game.mission.passage)
		var fixed := game.film.camera.transform
		_tab()
		_check(not game.film.portraits_only,"Tab no cambia el cruce en vuelo")
		for i in 18:
			await get_tree().process_frame
		_check(fixed==game.film.camera.transform, "el cruce admite plano fijo")
		game._finish_film()
		game._dispose()
		var copy := game.mission.duplicate() as MissionDef
		copy.dialogue = null
		copy.briefing = null
		copy.passage = null
		copy.lessons = []
		game.mission = copy
		game._play_film(copy.briefing)
		game.run.radio.play(&"llamada")
		await get_tree().process_frame
		_check(game.run.camera.current and not game.film and not game.run.radio.current and not game.run.director.lesson,
			"una salida sin secuencias, prácticas ni banco se puede volar")
		game._dispose()
	game.music.stop()
	game.click.stop()
