extends RefCounted
## Poses de contacto para las manos hm08. Los ángulos corrigen el reposo
## de la malla en el espacio de la palma, simétrico a ambos lados del cuerpo.
## PALM guarda elevación, giro sobre el canto y flexión final del pulgar.
## THUMB contiene tres ángulos de la raíz y la flexión de la segunda falange.
## Las otras cuatro filas van del índice al meñique. Medidas en radianes.
enum { PALM, THUMB, SPREAD, BASE, MIDDLE, TIP }
const PLANTED := [
	Vector3(-.105,.065,.03), Vector4(-.722,-.132,.23,.11),
	Vector4(.097,-.135,-.242,-.217), Vector4(-.265,-.25,-.245,-.318),
	Vector4(-.137,-.12,-.06,-.075), Vector4(-.098,-.11,-.095,-.10)]
const LOOSE := [
	Vector3(.002,.24,.155), Vector4(-.428,-.137,.376,.213),
	Vector4(.15,-.129,-.30,-.33), Vector4(-.127,-.283,-.391,-.552),
	Vector4(.197,.38,.52,.571), Vector4(.061,.11,.13,.154)]
const POINT := [
	Vector3(.024,.246,.19), Vector4(-.364,-.106,.38,.16),
	Vector4(.072,-.136,-.258,-.311), Vector4(.168,-.371,-.556,-.746),
	Vector4(-.115,.62,.85,.944), Vector4(-.05,.22,.32,.39)]
const HELMET := [
	Vector3(-.058,.032,.035), Vector4(-.211,-.14,.095,.08),
	Vector4(.077,-.105,-.203,-.169), Vector4(-.040,-.121,-.187,-.331),
	Vector4(.096,.178,.193,.225), Vector4(.03,.05,.088,.106)]
const GRIP := [
	Vector3(-.082,.075,.09), Vector4(-.313,-.16,.21,.115),
	Vector4(.107,-.17,-.255,-.263), Vector4(-.188,-.270,-.395,-.605),
	Vector4(.24,.364,.393,.427), Vector4(.11,.13,.18,.185)]

var _channels: Dictionary[Animation,PackedInt32Array] = {}
var _bones := PackedInt32Array()
var _pads := PackedVector3Array()
var _axes: Basis
var _side: float
var _helmet: bool

func _init(rig: Skeleton3D, side: String, axes: Basis, helmet: bool) -> void:
	_axes = axes
	_side = 1. if side=="l" else -1.
	_helmet = helmet
	for digit in ["thumb","index","middle","ring","pinky"]:
		for n in 3:
			_bones.append(rig.find_bone("%s_0%d_%s" % [digit,n+1,side]))
	# Centro de cada yema en la última falange. Escalar en función de
	# la longitud de esta mano y conservar el espacio de reposo del hueso.
	var wrist := rig.get_bone_global_rest(rig.find_bone("hand_"+side)).origin
	var span := wrist.distance_to(rig.get_bone_global_rest(_bones[6]).origin)
	for pad: Vector3 in [Vector3(0,-9,14),Vector3(-1,-10,12),Vector3(0,-8,12),
			Vector3(4,-9,14),Vector3(4,-7,9)]:
		pad.x *= _side
		_pads.append(axes*pad*(span/108.))

## Mezclar las 15 rotaciones locales retocadas en Blender sólo cuando la
## mano está libre. Los dedos apoyados y el agarre siguen la superficie.
func animate(rig: Skeleton3D, clip: Animation, phase: float, amount: float) -> void:
	if amount<=0. or not clip:
		return
	if not _channels.has(clip):
		var channels := PackedInt32Array()
		for bone in _bones:
			var path := NodePath("Skeleton3D:"+rig.get_bone_name(bone))
			channels.append(clip.find_track(path,Animation.TYPE_ROTATION_3D))
		_channels[clip] = channels
	var tracks := _channels[clip]
	for i in tracks.size():
		if tracks[i]<0:
			continue
		var joint := _bones[i]
		var target := clip.rotation_track_interpolate(tracks[i],clip.length*phase)
		if amount<1.:
			target = rig.get_bone_pose_rotation(joint).slerp(target,amount)
		rig.set_bone_pose_rotation(joint,target)

func pads(rig: Skeleton3D, origin: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	for i in _pads.size():
		result.append(rig.get_bone_global_pose(_bones[i*3+2])*_pads[i]-origin)
	return result

## Mantener el borde cubital y el pulgar apoyados al arquear los dedos.
## El casco tiene radio propio y toda la mano envuelve la superficie.
func pose(rig: Skeleton3D, direction: Vector3, curl: float, release: float,
		angles: Vector3, free: float, hold: float) -> Basis:
	var a := PLANTED
	var b := LOOSE
	if _helmet:
		a = HELMET
		b = GRIP
	elif curl>1.:
		a = LOOSE
		b = POINT
		curl -= 1.
	var palm: Vector3 = a[PALM].lerp(b[PALM],curl)
	var thumb: Vector4 = a[THUMB].lerp(b[THUMB],curl)
	var spread: Vector4 = a[SPREAD].lerp(b[SPREAD],curl)
	var base: Vector4 = a[BASE].lerp(b[BASE],curl)
	var middle: Vector4 = a[MIDDLE].lerp(b[MIDDLE],curl)
	var tip: Vector4 = a[TIP].lerp(b[TIP],curl)
	# Al retirar una mano, el pulgar descansa junto al índice y el
	# meñique se cierra más que el resto, sin formar un puño.
	thumb = thumb.lerp(Vector4(-.36,-.085,.18,.24),free)
	spread = spread.lerp(Vector4(.04,-.105,-.25,-.29),free)
	base = base.lerp(Vector4(-.14,-.21,-.26,-.33),free)
	middle = middle.lerp(Vector4(.41,.52,.61,.76),free)
	tip = tip.lerp(Vector4(.16,.24,.29,.32),free)
	if hold>0.:
		palm = palm.lerp(GRIP[PALM],hold)
		thumb = thumb.lerp(GRIP[THUMB],hold)
		spread = spread.lerp(GRIP[SPREAD],hold)
		base = base.lerp(GRIP[BASE],hold)
		middle = middle.lerp(GRIP[MIDDLE],hold)
		tip = tip.lerp(GRIP[TIP],hold)
	if not _helmet:
		# Durante el cambio de apoyo la punta sigue un arco. Compensar
		# la flecha para que el anular y el meñique no crucen la tabla.
		palm.x += .014*curl*(1.-curl)
	var x := _axes.x
	var y := _axes.y*_side
	var z := _axes.z*_side
	rig.set_bone_pose_rotation(_bones[0],Quaternion(z,thumb.x)*Quaternion(y,thumb.z)*Quaternion(x,thumb.y))
	rig.set_bone_pose_rotation(_bones[1],Quaternion(y,thumb.w))
	rig.set_bone_pose_rotation(_bones[2],Quaternion(x,palm.z))
	# Al marcar un acento, el índice se separa y el medio acompaña más tarde.
	var lift := Vector4(.19*release,.069*smoothstep(.26,1.,release),.012*release,0.)
	for i in 4:
		var bone := 3+i*3
		var knuckle := Quaternion(y,spread[i])*Quaternion(x,base[i]-lift[i])
		rig.set_bone_pose_rotation(_bones[bone],knuckle)
		rig.set_bone_pose_rotation(_bones[bone+1],Quaternion(x,middle[i]+.43*lift[i]))
		rig.set_bone_pose_rotation(_bones[bone+2],Quaternion(x,tip[i]+.14*lift[i]))
	var yaw := atan2(direction.x,direction.z)
	var frame := Vector3(-palm.x,yaw,-palm.y*_side)
	var palm_axes := Basis.from_euler(frame+angles)
	if free>0.:
		var down := Basis.from_euler(Vector3(1.32,0.,-_side*1.24))
		palm_axes = palm_axes.slerp(down,free)
	return palm_axes*_axes.transposed()
