extends Node3D
## Personal del hangar con el esqueleto game_engine de MPFB. Metros, frente +Z.
## Los huesos del GLB comparten los ejes del modelo en reposo.

var id: StringName
var rig: Skeleton3D
var face: MeshInstance3D
var lean := 0.
var gaze := Vector2(0.,.30)
var voice_level := 0.
var eyelids := 0.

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
	pose(gaze.x,gaze.y,0.,0.)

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

func _arm(side: String, wrist: Vector3, direction: Vector3, palm_up: Vector3, curl: float) -> void:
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
	var palm := _axes(direction,palm_up)*axes.transposed()
	var elbow := _axes(v,plane)*_axes(v0,rest_plane).transposed()
	var twist := _axes(v,palm*rest_plane)*_axes(v0,rest_plane).transposed()
	_turn(lower,elbow.slerp(twist,.68))
	_turn(hand,palm)
	_fingers(side,sign_x,axes,curl)

func _fingers(side: String, sign_x: float, axes: Basis, curl: float) -> void:
	# La mano izquierda del numeral descansa sobre el casco.
	var helmet := id==&"dos" and side=="l"
	var thumb := -.113 if helmet else -.52
	var thumb_rot := Quaternion(axes.z,thumb*sign_x)*Quaternion(axes.x,-.14)
	rig.set_bone_pose_rotation(rig.find_bone("thumb_01_"+side),thumb_rot)
	for i in 4:
		var finger: String = ["index","middle","ring","pinky"][i]
		var spread: float = [.084,-.045,-.141,-.2][i]*sign_x
		var align: float = [.061,.025,-.041,-.012][i] if not helmet else 0.
		for n in 3:
			var bone := rig.find_bone(finger+"_0"+str(1+n)+"_"+side)
			var amount: float = curl*[.65,.94,.46][n]
			var q := Quaternion(axes.x,amount)
			if n==0:
				q = Quaternion(axes.y,spread)*Quaternion(axes.x,-align)*q
			rig.set_bone_pose_rotation(bone,q)

func pose(yaw: float, pitch: float, voice: float, blink: float) -> void:
	gaze = Vector2(yaw,pitch)
	voice_level = voice
	eyelids = blink
	_turn("spine_01",Basis(Vector3.RIGHT,lean*.38))
	_turn("spine_02",Basis(Vector3.RIGHT,lean*.71))
	_turn("spine_03",Basis.from_euler(Vector3(lean,yaw*.075,0)))
	_turn("neck_01",Basis.from_euler(Vector3(lean*.7+pitch*.38,yaw*.46,0)))
	_turn("head",Basis.from_euler(Vector3(pitch,yaw,-.025*yaw)))
	face.set_blend_shape_value(0,voice)
	face.set_blend_shape_value(1,blink)
	var wrist_y := 1.0995 if id==&"uno" else 1.0988 if id==&"dos" else 1.0979
	_arm("r",Vector3(-.22,wrist_y,.394 if id==&"uno" else .426),Vector3(.21,-.072,1),Vector3.UP,-.19)
	if id==&"dos":
		_arm("l",Vector3(.526,1.3815,.183),Vector3(1,-.01,-.07),Vector3.UP,.08)
	elif id==&"jefe":
		_arm("l",Vector3(.238,wrist_y,.442),Vector3(-.18,-.072,1),Vector3.UP,-.19)
	else:
		_arm("l",Vector3(.18,wrist_y,.459),Vector3(-.15,-.072,1),Vector3.UP,-.19)
