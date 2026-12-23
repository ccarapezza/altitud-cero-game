extends RefCounted
## Adaptación del ciclo de Blender a las marcas del escenario. El canal
## de altura determina la carga. La IK sólo corrige el alcance y el contacto.
const Clip := preload("res://src/world/crew_clips.gd")
const STEP := .64 # media zancada de la acción Marcha, en metros
const TRACK := .057 # semiancho en metros
var arm_swing := 1.
var weight_transfer := 1.
var forward_lean := 0.
var _cycle := Clip.new(&"paso")
var _pivot := Clip.new(&"giro")
var _stop := Clip.new(&"freno")
var phase := 0.
var _started := false
var _drive := PackedFloat32Array([0.])
var _roll := 0.
var _pelvis: int
var _waist: Vector3
var hips := Vector3.ZERO
var chest := Vector3(.045,0.,0.)
var head := Vector3.ZERO
var moving := 0.
var _rig: Skeleton3D
var _start: Transform3D
var _period: float
var _left_first: bool
var _prints: Array[Vector3] = []
var _centers: Array[Vector3] = []
var _legs: Array[Leg] = []

class Leg:
	var thigh: int
	var calf: int
	var boot: int
	var ball: int
	var foot_track: StringName
	var roll_track: StringName
	var toe: Vector3
	var heel: Vector3
	var origin: Vector3
	var flex: float
	var hip: Vector3
	var ankle: Vector3
	var upper: Vector3
	var lower: Vector3
	var reach: float
	var target: Vector3
	var rotation: Basis
	var upper_axes: Basis
	var lower_axes: Basis
	var pole: Vector3
	var limit: float

	func _init(rig: Skeleton3D, side: String) -> void:
		thigh = rig.find_bone("thigh_"+side)
		calf = rig.find_bone("calf_"+side)
		boot = rig.find_bone("foot_"+side)
		ball = rig.find_bone("ball_"+side)
		foot_track = "pie_"+side
		roll_track = "apoyo_"+side
		origin = rig.get_bone_global_rest(thigh).origin
		ankle = rig.get_bone_global_rest(boot).origin
		var knee := rig.get_bone_global_rest(calf).origin
		toe = rig.get_bone_global_rest(ball).origin-ankle
		heel = Vector3(0.,-ankle.y,-ankle.y*.53)
		upper = knee-origin
		lower = ankle-knee
		reach = upper.length()+lower.length()-.0003
		var normal := upper.cross(lower).normalized()
		pole = upper.slide((ankle-origin).normalized()).normalized()
		upper_axes = axes(upper,normal).transposed()
		lower_axes = axes(lower,normal).transposed()

	func axes(axis: Vector3, normal: Vector3) -> Basis:
		var z := axis.normalized()
		return Basis(normal,z.cross(normal),z)

	func place(at: Vector3, lift: float, roll: Vector3, center: Vector3, basis: Basis) -> void:
		var yaw := Basis(Vector3.UP,at.z+roll.z-center.z)
		var tilt := Basis(Vector3.RIGHT,roll.x)
		var pivot := toe if roll.x>0. else heel
		var relative := Vector3(at.x-center.x,ankle.y+lift,at.y-center.y)
		target = basis.transposed()*relative+yaw*(pivot-tilt*pivot)
		rotation = yaw*tilt
		flex = roll.y

	func solve(rig: Skeleton3D, pelvis: Basis, blend: float) -> void:
		var span := target-hip
		var ahead := Vector3(rotation.z.x,0.,rotation.z.z).normalized()
		var forward := pole.lerp(Vector3.BACK.lerp(ahead,.56),blend)
		var d := minf(reach,span.length())
		var along := (d*d+upper.length_squared()-lower.length_squared())/(2.*d)
		var out := sqrt(maxf(0.,upper.length_squared()-along*along))
		var axis := span.normalized()
		var shin := axis*along+forward.slide(axis).normalized()*out
		var normal := shin.cross(axis).normalized()
		var u := axes(shin,normal)*upper_axes
		var v := axes(axis*d-shin,normal)*lower_axes
		rig.set_bone_pose_rotation(thigh,(pelvis.transposed()*u).get_rotation_quaternion())
		rig.set_bone_pose_rotation(calf,(u.transposed()*v).get_rotation_quaternion())
		rig.set_bone_pose_rotation(boot,(v.transposed()*rotation).get_rotation_quaternion())
		rig.set_bone_pose_rotation(ball,Quaternion(Vector3.RIGHT,flex))

func _init(rig: Skeleton3D, start: Transform3D, steps: PackedVector3Array, left_first: bool, period: float) -> void:
	_rig = rig
	_pelvis = rig.find_bone("pelvis")
	_waist = rig.get_bone_global_rest(_pelvis).origin
	_start = start
	_period = period
	_left_first = left_first
	var angle := start.basis.get_euler().y
	_centers.append(Vector3(start.origin.x,start.origin.z,angle))
	for i in 2:
		var leg := Leg.new(rig,"l" if left_first==(i==0) else "r")
		_legs.append(leg)
		var foot := start*leg.ankle
		_prints.append(Vector3(foot.x,foot.z,angle))
	for step in steps:
		# Desenrollar el ángulo del rumbo antes de interpolar el giro.
		angle += wrapf(deg_to_rad(step.z)-angle,-PI,PI)
		var foot := Vector3(step.x,step.y,angle)
		var delta := foot-_prints[-1]
		var advance := Vector2(delta.x,delta.y).dot(Vector2(sin(angle),cos(angle)))
		_drive.append(clampf(advance/STEP,0.,1.))
		_centers.append((_prints.back()+foot)*.5)
		_prints.append(foot)

func layer(clip: Clip, channel: StringName) -> Vector3:
	return clip.at(channel,phase)*moving

func reset() -> void:
	_started = false
	moving = 0.
	hips = Vector3.ZERO
	chest = Vector3(.045,0.,0.)
	head = Vector3.ZERO
	_rig.reset_bone_pose(_pelvis)
	for leg in _legs:
		for joint in [leg.thigh,leg.calf,leg.boot,leg.ball]:
			_rig.reset_bone_pose(joint)

## Redondear el cambio de pierna de apoyo antes de que se bloquee la rodilla.
func _lower(a: float, b: float, width: float) -> float:
	var edge := maxf(0.,width-absf(a-b))
	return minf(a,b)-.25*edge*edge/maxf(width,.00001)

func arm(side: String, length: float) -> Vector3:
	var relaxed := Vector3(.089 if side=="l" else -.089,-length+.039,.044)
	var swing := _cycle.at("mano_"+side,phase)*(length/.514)
	# Variar el arco sin acortar el brazo al aproximarlo al costado.
	var amount := lerpf(.42,1.,_roll)*arm_swing
	var span := lerpf(length-.018,swing.length(),amount)
	swing.z = lerpf(.036,swing.z,amount)
	swing.y = -sqrt(maxf(0.,span*span-swing.x*swing.x-swing.z*swing.z))
	return relaxed.lerp(swing,moving)

func palm(side: String) -> Vector3:
	return layer(_cycle,"palma_"+side)*arm_swing

func _step(leg: Leg, index: int, t: float, free: bool, center: Vector3, basis: Basis) -> void:
	var at := _prints[index if free else index+1]
	var roll := _cycle.at(leg.roll_track,phase)
	roll.x *= _roll
	roll.y *= _roll
	# La puntera se abre al dar el primer paso. Conservar su rumbo mientras
	# carga, incluso cuando se reduce la amplitud del paso siguiente.
	if index==0 and not free:
		roll.z = 0.
	var lift := 0.
	if free:
		var next := _prints[index+2]
		var data := _cycle.at(leg.foot_track,phase)
		# Quitar el avance del cuerpo del ciclo en el lugar. La posición
		# del pie de apoyo queda en el mundo, incluso al girar la cintura.
		var travel := clampf((data.z/STEP+.5+t)*.5,0.,1.)
		if index<2:
			roll.z *= travel
		at = at.lerp(next,travel)
		at += Vector3(basis.x.x,basis.x.z,0.)*(data.x-signf(data.x)*TRACK)
		var path := next-_prints[index]
		lift = data.y*lerpf(.67,1.,clampf(Vector2(path.x,path.y).length()/(2.*STEP),0.,1.))
	leg.place(at,lift,roll,center,basis)

func sample(seconds: float) -> Transform3D:
	var count := _centers.size()-1
	if seconds<=0. or count==0:
		if _started:
			reset()
		return _start
	_started = true
	var clock := minf(seconds/_period,count)
	var index := mini(floori(clock),count-1)
	var t := clock-index
	var left := _left_first==(index%2==0)
	phase = t*.5+(.5 if left else 0.)
	var center := _centers[index].cubic_interpolate(_centers[index+1],
			_centers[1 if index==0 else index-1],
			_centers[count-1 if index==count-1 else index+2],t)
	var basis := Basis(Vector3.UP,center.z)
	moving = smoothstep(0.,.85,clock)*(1.-smoothstep(count-.86,count,clock))
	# Al retroceder o pivotar en el lugar se apoya casi toda la suela.
	# Interpolar entre contactos para no cambiar de ángulo al relevar el pie.
	var drive := lerpf(_drive[index],_drive[index+1],smoothstep(0.,1.,t))
	_roll = moving*drive
	var offset := _cycle.at(&"cadera",phase)*moving
	offset.x *= weight_transfer
	offset.y *= lerpf(.44,1.,drive*drive)
	hips = _cycle.at(&"cintura",phase)*moving
	chest = Vector3(.045,0.,0.).lerp(_cycle.at(&"pecho",phase),moving)
	chest.x += deg_to_rad(forward_lean)*moving
	chest.y *= lerpf(.55,1.,drive)*arm_swing
	head = (_cycle.at(&"cabeza",phase)-Vector3(.032,0.,0.))*moving
	# El cuello busca el nuevo rumbo antes que los hombros. En la última
	# pisada el torso sobrepasa su reposo y vuelve sin mover la suela.
	var turn := clampf((_centers[index+1].z-_centers[index].z)/.66,-1.,1.)
	var mirror := Vector3(absf(turn),turn,turn)
	chest += _pivot.at(&"pecho",t)*mirror
	head += _pivot.at(&"cabeza",t)*mirror
	if index==count-1:
		var brake := Vector3(1.,1.,1.) if left else Vector3(1.,-1.,-1.)
		chest += _stop.at(&"pecho",t)*brake
		head += _stop.at(&"cabeza",t)*brake
	var pelvis := Basis.from_euler(hips)
	_rig.set_bone_pose_rotation(_pelvis,pelvis.get_rotation_quaternion())
	var origin := Vector3(center.x,0.,center.y)+basis*Vector3(offset.x,0.,offset.z)
	center.x = origin.x
	center.y = origin.z
	for i in 2:
		var leg := _legs[(index+i)%2]
		_step(leg,index,t,i==0,center,basis)
		leg.hip = _waist+pelvis*(leg.origin-_waist)
		var spread := Vector2(leg.target.x-leg.hip.x,leg.target.z-leg.hip.z)
		leg.limit = leg.target.y-leg.hip.y+sqrt(maxf(.0,leg.reach*leg.reach-spread.length_squared()))
	var limit := _lower(_legs[0].limit,_legs[1].limit,.009*moving)
	origin.y = _lower(offset.y,limit-.001*moving,.01*moving)
	for leg in _legs:
		leg.target.y -= origin.y
		leg.solve(_rig,pelvis,smoothstep(0.,.5,clock))
	return Transform3D(basis,origin)
