extends Node3D
## Personal del hangar con el esqueleto game_engine de MPFB. Metros, frente +Z.
## Los huesos del GLB comparten los ejes del modelo en reposo.

var id: StringName
var rig: Skeleton3D
var face: MeshInstance3D
var _shadows: Dictionary[String, MeshInstance3D] = {}
var lean := 0.
var gaze := Vector2(0.,.30)
var _phase := 0.
var _breath_rate := 0.

func setup(role: StringName, asset: PackedScene) -> void:
	id = role
	var model := asset.instantiate()
	add_child(model)
	rig = model.get_node("Skeleton3D")
	face = rig.get_node("Piel")
	var skin := face.get_active_material(0) as StandardMaterial3D
	var complexion := ShaderMaterial.new()
	complexion.shader = preload("res://shaders/piel_hangar.gdshader")
	complexion.set_shader_parameter(&"albedo",skin.albedo_texture)
	complexion.set_shader_parameter(&"tono",skin.albedo_color)
	complexion.set_shader_parameter(&"barba",.81 if id==&"jefe" else .62 if id==&"uno" else .37)
	face.material_override = complexion
	var eyes := rig.get_node("Ojos") as MeshInstance3D
	var cornea := eyes.get_active_material(0).duplicate() as StandardMaterial3D
	cornea.roughness = .23
	cornea.metallic_specular = .61
	eyes.material_override = cornea
	var suit := rig.get_node("Uniforme") as MeshInstance3D
	var fabric := suit.get_active_material(0) as StandardMaterial3D
	if fabric.ao_texture and fabric.normal_texture:
		var material := ShaderMaterial.new()
		material.shader = preload("res://shaders/indumentaria.gdshader")
		material.set_shader_parameter(&"tejido",fabric.albedo_texture)
		material.set_shader_parameter(&"pliegues",fabric.normal_texture)
		material.set_shader_parameter(&"oclusion",fabric.ao_texture)
		suit.material_override = material
	lean = .27 if id==&"jefe" else .19 if id==&"uno" else .135
	_phase = .3 if id==&"jefe" else 2.7 if id==&"uno" else 4.4
	_breath_rate = 1.36 if id==&"jefe" else 1.64 if id==&"uno" else 1.48
	for side in ["r","l"]:
		if id==&"dos" and side=="l":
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
	pose(gaze.x,gaze.y,0.,0.)

func contact_shadows() -> void:
	for side in _shadows:
		var patch := _shadows[side]
		var wrist := _joint("hand_"+side)
		patch.position = Vector3(wrist.x,1.061,wrist.z)
		var tips := PackedVector3Array()
		for digit in ["thumb","index","middle","ring","pinky"]:
			tips.append(_joint(digit+"_03_"+side)-patch.position)
		var shade := patch.material_override as ShaderMaterial
		shade.set_shader_parameter(&"dedos",tips)

func _rest(bone: String) -> Vector3:
	return rig.get_bone_global_rest(rig.find_bone(bone)).origin

func _joint(bone: String) -> Vector3:
	return rig.get_bone_global_pose(rig.find_bone(bone)).origin

func _turn(bone: String, orientation: Basis) -> void:
	var i := rig.find_bone(bone)
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
	rig.set_bone_pose_rotation(i,(parent.transposed()*orientation).orthonormalized().get_rotation_quaternion())

func _axes(forward: Vector3, up: Vector3) -> Basis:
	var z := forward.normalized()
	var x := up.cross(z).normalized()
	return Basis(x,z.cross(x),z)

func _arm(side: String, wrist: Vector3, direction: Vector3, curl: float, release: float) -> void:
	# IK de dos segmentos. El codo sale hacia el costado sin alargar el brazo.
	var upper := "upperarm_"+side
	var lower := "lowerarm_"+side
	var hand := "hand_"+side
	var sign_x := 1. if side=="l" else -1.
	var u0 := _rest(lower)-_rest(upper)
	var v0 := _rest(hand)-_rest(lower)
	var shoulder := _joint(upper)
	var span := wrist-shoulder
	var d := minf(span.length(),u0.length()+v0.length()-.003)
	var along := (d*d+u0.length_squared()-v0.length_squared())/(2.*d)
	var out := sqrt(maxf(0.,u0.length_squared()-along*along))
	var reach := span.normalized()
	var pole := Vector3(.36*sign_x,-1.,-.54)
	var u := reach*along+pole.slide(reach).normalized()*out
	var v := reach*d-u
	var plane := u.cross(v)
	var rest_plane := u0.cross(v0)
	_turn(upper,_axes(u,plane)*_axes(u0,rest_plane).transposed())
	var fingers := _rest("middle_01_"+side)-_rest(hand)
	var across := (_rest("pinky_01_"+side)-_rest("index_01_"+side))*sign_x
	var axes := _axes(fingers,fingers.cross(across))
	var palm := _axes(direction,Vector3.UP)*axes.transposed()
	var elbow := _axes(v,plane)*_axes(v0,rest_plane).transposed()
	var twist := _axes(v,palm*rest_plane)*_axes(v0,rest_plane).transposed()
	_turn(lower,elbow.slerp(twist,.68))
	_turn(hand,palm)
	_fingers(side,sign_x,axes,curl,release)

func _fingers(side: String, sign_x: float, axes: Basis, curl: float, release: float) -> void:
	# La mano izquierda del numeral descansa sobre el casco.
	var helmet := id==&"dos" and side=="l"
	var thumb := -.113 if helmet else -.52
	var thumb_rot := Quaternion(axes.z,thumb*sign_x)*Quaternion(axes.x,-.14)
	rig.set_bone_pose_rotation(rig.find_bone("thumb_01_"+side),thumb_rot)
	for i in 4:
		var finger: String = ["index","middle","ring","pinky"][i]
		var spread: float = [.084,-.045,-.141,-.2][i]*sign_x
		var align: float = [.061,.025,-.041,-.012][i] if not helmet else 0.
		# El índice se despega primero. El canto de la palma sigue en contacto.
		var lift := smoothstep(.11*i,1.,release)*(.18-.047*i)
		for n in 3:
			var bone := rig.find_bone(finger+"_0"+str(1+n)+"_"+side)
			var amount: float = curl*[.65,.94,.46][n]
			amount += lift*[-1.,.53,.26][n]
			var q := Quaternion(axes.x,amount)
			if n==0:
				q = Quaternion(axes.y,spread)*Quaternion(axes.x,-align)*q
			rig.set_bone_pose_rotation(bone,q)

## Preparación, acento y reposo en el tiempo normalizado de la frase.
func _beat(p: float, start: float, peak: float, end: float) -> float:
	return smoothstep(start,peak,p)*(1.-smoothstep(peak,end,p))

func pose(yaw: float, pitch: float, voice: float, blink: float, time := 0.,
		gesture: StringName = &"", progress := 0.) -> void:
	gaze = Vector2(yaw,pitch)
	# El reloj del plano también se detiene en pausa. Las manos permanecen
	# cargadas entre gestos, sin deslizarse al ritmo de la respiración.
	var cycle := time*_breath_rate+_phase+.16*sin(.74*time+_phase)
	var breath := .84*sin(cycle)+.16*sin(2.*cycle-.6)
	var shift := .017*sin(.73*time+_phase)+.009*sin(1.17*time+2.*_phase)
	var right := 0.
	var left := 0.
	var reach := 0.
	var nod := 0.
	var p := progress
	match gesture:
		&"convocar":
			right = _beat(p,.04,.26,.71)
			nod = .48*_beat(p,.19,.29,.44)
		&"preguntar":
			left = .72*_beat(p,.09,.51,.96)
			nod = -.53*_beat(p,.28,.72,.98)
		&"indicar":
			right = _beat(p,.39,.67,.99)
			reach = _beat(p,.45,.76,1.)
		&"recorrer":
			left = _beat(p,.08,.42,.92)
			reach = .76*_beat(p,.15,.59,.94)
		&"orientar":
			right = _beat(p,.01,.24,.56)
			left = .63*_beat(p,.56,.74,.98)
		&"recalcar":
			right = .87*_beat(p,.17,.35,.67)
			left = .72*_beat(p,.69,.82,.99)
			nod = .79*_beat(p,.68,.84,.98)
		&"asentir":
			nod = _beat(p,.03,.22,.47)-.22*_beat(p,.3,.53,.71)
			right = .65*_beat(p,.12,.49,.95)
			left = .42*_beat(p,.31,.62,.96)
	# Repartir el peso entre los brazos antes de resolver los codos.
	shift += .022*(left-right)
	var bend := lean+.013*breath+.044*reach+.040*(pitch-.16)+.016*nod
	_turn("spine_01",Basis.from_euler(Vector3(bend*.38,yaw*.022,shift*.62)))
	_turn("spine_02",Basis.from_euler(Vector3(bend*.71,yaw*.045,shift*.87)))
	_turn("spine_03",Basis.from_euler(Vector3(bend,yaw*.082,shift)))
	var raise := .019*breath
	rig.set_bone_pose_rotation(rig.find_bone("clavicle_l"),Quaternion(Vector3.BACK,raise+.022*left))
	rig.set_bone_pose_rotation(rig.find_bone("clavicle_r"),Quaternion(Vector3.BACK,-raise-.022*right))
	pitch += .116*nod
	_turn("neck_01",Basis.from_euler(Vector3(bend*.7+pitch*.38,yaw*.46,shift*.64)))
	_turn("head",Basis.from_euler(Vector3(pitch,yaw,shift*.33-.025*yaw)))
	face.set_blend_shape_value(0,voice)
	face.set_blend_shape_value(1,blink)
	var wrist_y := 1.0995 if id==&"uno" else 1.0988 if id==&"dos" else 1.0979
	var r := Vector3(-.22,wrist_y,.394 if id==&"uno" else .426)
	r += Vector3(.021*right,0.,right*(.033*reach-.006))
	var tip := .43*_beat(fposmod(time+_phase*2.,8.7),1.2,1.55,2.16)
	_arm("r",r,Vector3(.21,-.072,1).rotated(Vector3.UP,.115*right),-.19,maxf(right,tip))
	if id==&"dos":
		_arm("l",Vector3(.526,1.3815,.183),Vector3(1,-.01,-.07),.08,left)
	else:
		var l := Vector3(.238,wrist_y,.442) if id==&"jefe" else Vector3(.18,wrist_y,.439)
		l += Vector3(-.018*left,0.,left*(.034*reach-.009))
		var direction := Vector3(-.18 if id==&"jefe" else -.15,-.072,1)
		_arm("l",l,direction.rotated(Vector3.UP,-.092*left),-.19,left)
	contact_shadows()
