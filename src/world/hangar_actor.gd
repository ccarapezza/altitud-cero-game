extends "res://src/world/crew_rig.gd"
## Personal del hangar con el esqueleto game_engine de MPFB. Metros, frente +Z.
## Los huesos del GLB comparten los ejes del modelo en reposo.

const TWILL := CrewModel.TWILL
const Clip := preload("res://src/world/crew_clips.gd")
const Face := preload("res://src/world/hangar_face.gd")

var id: StringName
var member: CrewMember
var place: CrewPlace
var issues := PackedStringArray()
var face: MeshInstance3D
var expression: Face
var _mouth := -1
var _blink := -1
var _shadows: Dictionary[String, MeshInstance3D] = {}
var lean := 0.
var gaze := Vector2(0.,.30)
var motion := CrewMotion.new()
var _phase := 0.
var _breath_rate := 0.
var departure := 0.
# Centro de giro de la copa de 24,1 cm. La mano apoya en la parte alta.
const HELMET_CENTER := .121
const HELMET_WRIST := .151
var helmet: Node3D
var helmet_contact: MeshInstance3D
var _load: Clip
var _pickup := Transform3D.IDENTITY

func _validate_body(model: Node) -> bool:
	rig = model.get_node_or_null("Skeleton3D") as Skeleton3D
	if not rig:
		issues.append("Skeleton3D")
		return false
	for part in ["Piel","Uniforme","Ojos","Borceguis"]:
		var mesh := rig.get_node_or_null(part) as MeshInstance3D
		if not mesh or not mesh.mesh or mesh.mesh.get_surface_count()==0 or not mesh.get_active_material(0) is StandardMaterial3D:
			issues.append(part)
	for bone in ["spine_01","spine_02","spine_03","neck_01","head"]:
		if rig.find_bone(bone)<0:
			issues.append(bone)
	for side in ["l","r"]:
		for segment in ["clavicle","upperarm","lowerarm","hand","thigh","calf","foot","ball"]:
			if rig.find_bone(segment+"_"+side)<0:
				issues.append(segment+"_"+side)
		for finger in ["thumb","index","middle","ring","pinky"]:
			for n in 3:
				var joint := "%s_0%d_%s" % [finger,n+1,side]
				if rig.find_bone(joint)<0:
					issues.append(joint)
	return issues.is_empty()

func setup(post: CrewAssignment, mark: CrewPlace, base: PackedScene = null) -> bool:
	id = post.slot
	member = post.member
	place = mark
	var asset := base if base else load(member.body) as PackedScene
	if not asset:
		issues.append("Modelo")
		return false
	var model := asset.instantiate()
	add_child(model)
	if not _validate_body(model):
		return false
	_bind_body(place.on_helmet)
	if not mark.footprints.is_empty():
		walk = Walk.new(rig,mark.transform,mark.footprints,mark.left_first,mark.step_seconds)
		walk.arm_swing = member.arm_swing
		walk.weight_transfer = member.weight_transfer
		walk.forward_lean = member.forward_lean
	if place.helmet:
		_load = Clip.new(&"casco_l" if place.on_helmet else &"casco_r")
		_pickup = mark.transform.affine_inverse()*place.helmet.transform
	face = rig.get_node("Piel")
	_blink = face.find_blend_shape_by_name(&"Parpadeo")
	_mouth = face.find_blend_shape_by_name(&"Habla")
	var skin := face.get_active_material(0) as StandardMaterial3D
	var complexion := ShaderMaterial.new()
	var detailed := face.find_blend_shape_by_name(&"Boca_A")>=0 and rig.has_node("Dientes") \
			and rig.has_node("Cejas") and rig.has_node("Ojos")
	complexion.shader = preload("res://shaders/piel_trueno.gdshader") if detailed else preload("res://shaders/piel_hangar.gdshader")
	complexion.set_shader_parameter(&"albedo",skin.albedo_texture)
	complexion.set_shader_parameter(&"tono",skin.albedo_color)
	face.material_override = complexion
	if detailed:
		expression = Face.new(rig,member)
	else:
		complexion.set_shader_parameter(&"barba",member.beard)
		var eyes := rig.get_node("Ojos") as MeshInstance3D
		var cornea := eyes.get_active_material(0).duplicate() as StandardMaterial3D
		cornea.roughness = .23
		cornea.metallic_specular = .61
		eyes.material_override = cornea
	_suit = rig.get_node("Uniforme") as MeshInstance3D
	for side: String in ["l","r"]:
		var channel := _suit.find_blend_shape_by_name("Codo_"+side)
		if channel>=0:
			_folds[side] = channel
	issues = CrewModel.dress(rig,FlightKit.new() if base else post.ground)
	lean = place.lean
	_phase = member.phase
	_breath_rate = member.breath_rate
	for side in ["r","l"]:
		if place.on_helmet and side=="l":
			continue
		var patch := PlaneMesh.new()
		patch.size = Vector2(.34,.30)
		patch.center_offset.z = .08
		var shadow := MeshInstance3D.new()
		shadow.mesh = patch
		shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var shade := ShaderMaterial.new()
		shade.shader = preload("res://shaders/apoyo_mano.gdshader")
		shadow.material_override = shade
		add_child(shadow)
		_shadows[side] = shadow
	if _mouth<0:
		issues.append("Habla")
	if _blink<0:
		issues.append("Parpadeo")
	pose(gaze.x,gaze.y,0.,0.)
	return true

func depart(seconds: float) -> void:
	if not walk:
		return
	departure = maxf(0.,seconds-place.delay)
	transform = walk.sample(departure-(1.15 if helmet else .48))
	if helmet_contact:
		helmet_contact.transparency = smoothstep(.64,.94,departure)
	if helmet and departure==0.:
		helmet.transform = Transform3D.IDENTITY

func contact_shadows() -> void:
	for side in _shadows:
		var patch := _shadows[side]
		var wrist := _joint("hand_"+side)
		var above := wrist.y-place.right.y
		patch.visible = above<.078 and above>-.004 and departure<.86
		if not patch.visible:
			continue
		patch.position = Vector3(wrist.x,place.right.y-.038,wrist.z)
		var shade := patch.material_override as ShaderMaterial
		shade.set_shader_parameter(&"apoyo",1.-smoothstep(.002,.078,above))
		shade.set_shader_parameter(&"dedos",_hands[side].pads(rig,patch.position))

func _carry(side: String, wrist: Vector3, direction: Vector3, curl: float) -> void:
	# Se toma primero la copa y después se acuna el casco contra el costado.
	# Conservar el mismo punto de contacto durante toda la rotación.
	var s := 1. if side=="l" else -1.
	var take := smoothstep(.05,.68,departure)
	var turn := smoothstep(.71,1.63,departure)
	var raise := smoothstep(.66,1.,departure)
	var home := _pickup.origin+Vector3.UP*HELMET_CENTER
	var top := place.left if place.on_helmet else home+Vector3(-.094*s,HELMET_WRIST,.014)
	var angle := atan2(place.left_direction.x,place.left_direction.z) if place.on_helmet else -1.63
	var initial := Basis(Vector3.UP,angle)
	var cradle := Basis.from_euler(Vector3(.28,0.,-s*1.99))
	var rotation := initial.slerp(cradle,turn)*initial.transposed()
	var chest := _joint("spine_03")
	var center := home.lerp(Vector3(.286*s,chest.y-.043,.227),turn)
	# Al volcar el casco el visor sobresale por debajo de la copa.
	# Bajarlo al costado recién después de franquear el tablero.
	var clear := smoothstep(1.59,2.29,departure)
	center.y = lerpf(home.y+.144*raise,center.y,clear)
	# El peso de la copa retrasa la mano. Aplicar la oscilación a ambos
	# antes de calcular la muñeca para no perder la presa.
	center += walk.layer(_load,&"centro")*clear
	rotation = Basis.from_euler(walk.layer(_load,&"giro")*clear)*rotation
	var position_local := center+rotation*(top-home)
	var hand := wrist.lerp(position_local,take)
	if not place.on_helmet:
		hand.y += .111*pow(sin(PI*take),2.)+.088*sin(PI*take)
	var yaw := lerp_angle(atan2(direction.x,direction.z),angle,take)
	_arm(side,hand,Vector3(sin(yaw),0.,cos(yaw)),curl,0.,Vector3.ZERO,0.,take,rotation)
	var pose_local := Transform3D(rotation*_pickup.basis,center-rotation.y*HELMET_CENTER)
	helmet.transform = place.helmet.transform.affine_inverse()*transform*pose_local

func _gesture(side: String, wrist: Vector3, direction: Vector3, curl: float,
		release: float, angles: Vector3) -> void:
	if departure>0. and helmet and place.on_helmet==(side=="l"):
		_carry(side,wrist,direction,curl)
		return
	if departure>0.:
		# Retirar las yemas por encima del canto antes de dejar caer el brazo.
		var start := (.27 if helmet else .02)+(.077 if side=="l" else 0.)
		var withdraw := smoothstep(start,start+.61,departure)
		var lower := smoothstep(start+.35,start+1.08,departure)
		var close := Vector3(.273 if side=="l" else -.273,1.218,.073)
		wrist = wrist.lerp(close,withdraw).lerp(_swing(side),lower)
		angles.x += .21*withdraw
		_arm(side,wrist,direction,curl,release,angles,lower)
	else:
		_arm(side,wrist,direction,curl,release,angles)
		if not (place.on_helmet and side=="l"):
			var height := motion.right_hand.y if side=="r" else motion.left_hand.y
			_hands[side].animate(rig,motion.digits,motion.finger_phase,smoothstep(.024,.087,height))

func pose(yaw: float, pitch: float, voice: float, blink: float, time := 0.) -> void:
	gaze = Vector2(yaw,pitch)
	# El reloj del plano también se detiene en pausa. Las manos permanecen
	# cargadas entre gestos, sin deslizarse al ritmo de la respiración.
	var cycle := time*_breath_rate+_phase+.16*sin(.74*time+_phase)
	var breath := .84*sin(cycle)+.16*sin(2.*cycle-.6)
	var shift := .008*breath-.005*member.hand_bias+motion.shoulders.z
	var right := motion.response.x
	var left := motion.response.y
	var reach := motion.response.z
	var nod := motion.response.w
	# Repartir el peso entre los brazos antes de resolver los codos.
	shift += .016*(left-right)+.018*motion.weight_shift
	var twist := .174*motion.torso.x+motion.shoulders.y
	var bend := lean+motion.shoulders.x+.012*breath+.042*reach+.037*(motion.torso.y-.16)+.012*nod+.13*absf(twist)
	# El esternón sube en la pausa. Al tomar la palabra avanza y el
	# hombro del brazo libre acompaña el gesto sobre la carta.
	var lift := motion.shoulder_lift
	var transfer := lift.x-lift.y
	# Al elevar un brazo, cargar el apoyo contrario hacia delante para
	# conservar la flexión del codo y el contacto de la palma con la mesa.
	bend += .032*motion.emphasis-.027*motion.inhale+.039*maxf(lift.x,lift.y)
	twist += .053*transfer+.022*motion.emphasis*member.hand_bias
	shift -= .028*transfer
	if departure>0.:
		var rise := smoothstep(.17,1.03,departure)
		twist = lerpf(twist,walk.chest.y,rise)
		shift = lerpf(shift,walk.chest.z,rise)
		bend = lerpf(bend,walk.chest.x,rise)
		if helmet:
			shift += (.018 if place.on_helmet else -.018)*walk.moving
		# Inclinar el hombro antes de recoger el casco.
		if helmet and not place.on_helmet:
			shift += .096*sin(PI*smoothstep(.04,1.2,departure))
	_spine(Vector3(bend,twist,shift),walk.moving if walk else 0.)
	if departure>0.:
		yaw += walk.head.y
		pitch += walk.head.x
	var raise := .017*breath-.009*reach+.041*motion.inhale
	var clavicle_l := raise+.022*left+.016*motion.fingers.y+.081*lift.y-.017*lift.x
	var clavicle_r := raise+.022*right+.016*motion.fingers.x+.081*lift.x-.017*lift.y
	rig.set_bone_pose_rotation(_indices[&"clavicle_l"],Quaternion(Vector3.BACK,clavicle_l))
	rig.set_bone_pose_rotation(_indices[&"clavicle_r"],Quaternion(Vector3.BACK,-clavicle_r))
	var tilt := motion.bank+(expression.tilt_angle if expression else 0.)
	if departure>0.:
		tilt += walk.head.z-.24*shift*walk.moving
	var neck := Vector3(bend*.61+pitch*.35+.026*nod,.46*yaw+.51*twist,.54*shift+.35*tilt)
	_turn("neck_01",Basis.from_euler(neck))
	_turn("head",Basis.from_euler(Vector3(pitch+.127*nod+.005*breath,yaw,.24*shift-.023*yaw+tilt)))
	if not expression and _mouth>=0:
		face.set_blend_shape_value(_mouth,voice)
	if _blink>=0:
		face.set_blend_shape_value(_blink,blink)
	# La mano que descarga el peso se arquea. Adelantar la otra apenas
	# al señalar la carta y dejar el pulgar quieto cuando sube el índice.
	var r := place.right+Vector3(.014*right,member.palm_offset,right*(.024*reach-.009))
	var arc := .44*motion.fingers.x+.77*motion.pointing
	var curl_r := clampf(place.finger_curl.x+arc+.18*motion.weight_shift,0.,2.)
	_gesture("r",r+motion.right_hand,place.right_direction.rotated(Vector3.UP,.047*right),
			curl_r,motion.release.x,motion.right_palm)
	if place.on_helmet:
		_gesture("l",place.left,place.left_direction,.18+.78*motion.fingers.y,0.,Vector3.ZERO)
	else:
		var l := place.left+Vector3(-.009*left,member.palm_offset,left*(.03*reach-.007))
		var curl_l := clampf(place.finger_curl.y+.37*motion.fingers.y-.21*motion.weight_shift,0.,2.)
		_gesture("l",l+motion.left_hand,place.left_direction.rotated(Vector3.UP,-.055*left),
				curl_l,motion.release.y,motion.left_palm)
	contact_shadows()
