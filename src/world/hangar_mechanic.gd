extends "res://src/world/crew_rig.gd"
## Personal de plataforma. Cada tarea usa el reloj del plano completo para
## conservar la posición aunque la cámara corte o se oculten los personajes.
enum Job { CART, LADDER, CROSS }
const Clip := preload("res://src/world/crew_clips.gd")
var _work: Clip
const APRON := preload("res://data/personal/equipo/tierra.tres")
var _task: Job
var _phase: float
var _start: float
var _end: float
var _anchor: Transform3D

func setup(body: PackedScene, job: Job, origin: Vector3, index: int,
		start: float, steps: int, period: float) -> void:
	_task = job
	_phase = index*1.83
	_anchor = Transform3D(Basis(Vector3.UP,deg_to_rad(origin.z)),Vector3(origin.x,0.,origin.y))
	_start = start
	_end = start+period*steps
	# Reutilizar las mallas ya cargadas con el reparto. En el fondo se
	# prescinde de las insignias, equipo de vuelo y animación facial.
	var model := body.instantiate()
	rig = model.get_node("Skeleton3D")
	var kit := APRON.duplicate() as FlightKit
	kit.cloth *= .82+.24*cos(_phase)
	CrewModel.dress(rig,kit)
	for mesh in rig.get_children():
		if mesh is MeshInstance3D:
			if not mesh.visible or mesh.name in [&"Dientes",&"Lengua",&"Mechones",&"Herrajes",&"Cejas",&"Tiradores"]:
				mesh.free()
			else:
				mesh.lod_bias = .2
	add_child(model)
	_bind_body()
	if job!=Job.CROSS:
		_work = Clip.new(&"carro" if job==Job.CART else &"escalera")
	if steps>0:
		var width := .064+.013*cos(_phase)
		var prints := PackedVector3Array()
		for i in steps:
			var span := .55*minf(i+.67,steps-1.33)
			var pt := _anchor*Vector3(width if i%2==0 else -width,0.,span)
			prints.append(Vector3(pt.x,pt.z,origin.z))
		walk = Walk.new(rig,_anchor,prints,true,period)
		walk.arm_swing = .81+.19*cos(_phase)
		walk.weight_transfer = .93+.14*sin(_phase)
		walk.forward_lean = 1.+cos(_phase)
	sample(0.)

func _service(time: float) -> void:
	# La mirada inicia cada tarea. Los apoyos se mantienen aunque cambie
	# el largo del antebrazo o se salte de plano.
	var p := fposmod(time/(5.3 if _task==Job.CART else 6.1),1.)
	var spine := _work.at(&"pecho",p)
	var head := _work.at(&"cabeza",p)
	_spine(spine,0.)
	_turn("neck_01",Basis.from_euler(spine.lerp(head,.53)))
	_turn("head",Basis.from_euler(head))
	var palm := Vector3(-1.04 if _task==Job.LADDER else 0.,0.,0.)
	for side in ["l","r"]:
		var wrist := _work.at("mano_"+side,p)
		_arm(side,wrist,Vector3.BACK,.81,0.,palm)

func sample(time: float) -> void:
	var t := time+_phase
	if _work:
		transform = _anchor
		_service(t)
		return
	if not walk:
		transform = _anchor
	var active := 0.
	var inspect := smoothstep(-.4,.85,sin(.77*t))
	var reach := smoothstep(-.45,.77,sin(t*1.07+.44*sin(t*.53)))
	var lean := .06+.048*inspect
	var spine := Vector3(lean,.09*sin(t*.85),.034*cos(t*1.28))
	var yaw := .37*sin(t*.71)
	var pitch := .19+.21*inspect
	if walk:
		transform = walk.sample(time-_start)
		active = smoothstep(_start-.25,_start+.59,time)*(1.-smoothstep(_end-.6,_end,time))
		spine = spine.lerp(walk.chest,active)
		yaw = yaw*(1.-.6*active)+walk.head.y
		pitch += walk.head.x-.24*active
	_spine(spine,active)
	_turn("neck_01",Basis.from_euler(Vector3(.5*(spine.x+pitch),yaw*.56,.016*inspect)))
	_turn("head",Basis.from_euler(Vector3(pitch,yaw,.035*sin(t))))
	for side in ["r","l"]:
		var s := -1. if side=="r" else 1.
		var target := Vector3(.11*s,1.17,.31)
		var weight := (1.-active)*(.28+.62*reach if s<0. else .45*inspect)
		var palm := Vector3(0.,0.,-s*1.34)
		_arm(side,_swing(side).lerp(target,weight),Vector3.BACK,.8,0.,palm,1.-weight)
