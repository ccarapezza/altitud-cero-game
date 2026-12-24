extends Node3D
## Postura común de los personajes de la mesa y los mecánicos.
## Ejes del esqueleto game_engine de MPFB, en metros y mirando hacia +Z.

const Hand := preload("res://src/world/crew_hand.gd")
const CYCLE := preload("res://data/personal/animaciones/marcha.tres")
const Walk := preload("res://src/world/crew_walk.gd")
var rig: Skeleton3D
var _suit: MeshInstance3D
var _folds: Dictionary[String, int] = {}
var _indices: Dictionary[StringName, int] = {}
var _rest_points: Dictionary[StringName, Vector3] = {}
var _hands: Dictionary[String, Hand] = {}
var walk: Walk

var _on_helmet := false
var _floor_shadow: ShaderMaterial
var _floor_patch: MeshInstance3D

func boot_contact() -> void:
	if not _floor_shadow:
		_floor_patch = MeshInstance3D.new()
		var patch := PlaneMesh.new()
		patch.size = Vector2(1.62,1.84)
		_floor_patch.mesh = patch
		_floor_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_floor_shadow = ShaderMaterial.new()
		_floor_shadow.shader = preload("res://shaders/apoyo_botas.gdshader")
		_floor_patch.material_override = _floor_shadow
		add_child(_floor_patch)
	# La raíz baja con la pelvis en cada apoyo. Mantener la sombra en el
	# suelo aunque cambie la altura local del tobillo.
	_floor_patch.position.y = .002-position.y
	# Separar el contacto del talón del metatarso para el despegue del pie.
	var anchors := PackedVector3Array()
	for key: String in ["foot_l","ball_l","foot_r","ball_r"]:
		var point := _joint(key)
		point.y += position.y-_rest(key).y
		anchors.append(point)
	_floor_shadow.set_shader_parameter(&"pie",anchors)

func _bind_body(on_helmet := false) -> void:
	_on_helmet = on_helmet
	for i in rig.get_bone_count():
		var key := rig.get_bone_name(i)
		_indices[key] = i
		_rest_points[key] = rig.get_bone_global_rest(i).origin
	for side in ["l","r"]:
		var fingers := _rest("middle_01_"+side)-_rest("hand_"+side)
		var across := _rest("pinky_01_"+side)-_rest("index_01_"+side)
		var axes := _axes(fingers,fingers.cross(across if side=="l" else -across))
		_hands[side] = Hand.new(rig,side,axes,_on_helmet and side=="l")

func _rest(bone: String) -> Vector3:
	return _rest_points[bone]

func _joint(bone: String) -> Vector3:
	return rig.get_bone_global_pose(_indices[bone]).origin

func _turn(bone: String, orientation: Basis) -> void:
	var i := _indices[bone]
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(i)).basis
	rig.set_bone_pose_rotation(i,(parent.transposed()*orientation).orthonormalized().get_rotation_quaternion())

func _axes(forward: Vector3, up: Vector3) -> Basis:
	var z := forward.normalized()
	var x := up.cross(z).normalized()
	return Basis(x,z.cross(x),z)

func _arm(side: String, wrist: Vector3, direction: Vector3, curl: float, release: float,
		angles := Vector3.ZERO, free := 0., hold := 0., carry := Basis.IDENTITY) -> void:
	# IK de dos segmentos. El codo sale hacia el costado sin alargar el brazo.
	var upper := "upperarm_"+side
	var lower := "lowerarm_"+side
	var hand := "hand_"+side
	var sign_x := 1. if side=="l" else -1.
	var u0 := _rest(lower)-_rest(upper)
	var v0 := _rest(hand)-_rest(lower)
	var shoulder := _joint(upper)
	var span := wrist-shoulder
	# Reserva de 0,8 mm para definir el plano del codo aun con el brazo extendido.
	var d := minf(span.length(),u0.length()+v0.length()-.0008)
	var along := (d*d+u0.length_squared()-v0.length_squared())/(2.*d)
	var out := sqrt(maxf(0.,u0.length_squared()-along*along))
	var reach := span.normalized()
	var pole := Vector3((.57+.14*curl)*sign_x,-1.,-.54)
	if _on_helmet and side=="l":
		pole = Vector3(.32,-.79,-.84)
	pole = pole.lerp(Vector3(.26*sign_x,-.47,-1.),free)
	pole = pole.lerp(Vector3(.86*sign_x,-.79,-1.24),hold)
	var u := reach*along+pole.slide(reach).normalized()*out
	var v := reach*d-u
	# Usar la flexión ya resuelta por la IK. Al estirar el brazo se
	# sueltan los pliegues interiores y la muñeca sigue sobre la mesa.
	if _folds.has(side):
		var flex := smoothstep(deg_to_rad(14.),deg_to_rad(62.),u.angle_to(v))
		_suit.set_blend_shape_value(_folds[side],flex)
	var plane := u.cross(v)
	var rest_plane := u0.cross(v0)
	_turn(upper,_axes(u,plane)*_axes(u0,rest_plane).transposed())
	var palm := carry*_hands[side].pose(rig,direction,curl,release,angles,free,hold)
	if walk and free>0.:
		_hands[side].animate(rig,CYCLE.get_animation(&"marcha"),walk.phase,free*walk.moving)
		palm = Basis.from_euler(walk.palm(side)*free)*palm
	var elbow := _axes(v,plane)*_axes(v0,rest_plane).transposed()
	var twist := _axes(v,palm*rest_plane)*_axes(v0,rest_plane).transposed()
	_turn(lower,elbow.slerp(twist,.68))
	_turn(hand,palm)

## Retarget del arco de muñeca según la longitud del brazo.
func _swing(side: String) -> Vector3:
	var a := _rest("upperarm_"+side)
	var b := _rest("lowerarm_"+side)
	var length := a.distance_to(b)+b.distance_to(_rest("hand_"+side))
	var offset := Vector3(.089 if side=="l" else -.089,-length+.039,.044)
	if walk:
		offset = walk.arm(side,length)
	return _joint("upperarm_"+side)+offset

func _spine(chest: Vector3, blend: float) -> void:
	var waist := walk.hips if walk else Vector3.ZERO
	var low := chest*Vector3(.38,.24,.54)
	var mid := chest*Vector3(.71,.59,.87)
	_turn("spine_01",Basis.from_euler(low.lerp(waist.lerp(chest,.38),blend)))
	_turn("spine_02",Basis.from_euler(mid.lerp(waist.lerp(chest,.71),blend)))
	_turn("spine_03",Basis.from_euler(chest))
