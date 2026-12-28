class_name FlightFittings
extends Node3D
var truck := Node3D.new()
var flaps: Array[Node3D] = []
var probe: MeshInstance3D

func fit(model: Node3D, frame: Airframe) -> void:
	model.add_child(self)
	add_child(truck)
	for point in frame.wheels_m:
		var pos := point+Vector3.UP*.31
		StageParts.box(truck,pos+Vector3.UP*.64,Vector3(.15,1.35,.16),Color("939994"))
		var tire := StageParts.box(truck,pos,Vector3.ONE,Color("1a2227"))
		var round_mesh := CylinderMesh.new()
		round_mesh.top_radius = .33
		round_mesh.bottom_radius = .33
		round_mesh.height = .22
		round_mesh.radial_segments = 12
		round_mesh.material = tire.mesh.material
		tire.mesh = round_mesh
		tire.rotation.x = PI*.5
	for side in [-1,1]:
		flaps.append(StageParts.box(self,Vector3(-1.75,-.23,side*2.23),Vector3(.6,.065,1.62),Color("677983")))
	var base := Vector3(6.4,-.03,0.)
	var axis := frame.probe_m-base
	probe = StageParts.box(model,base+axis*.5,Vector3(axis.length(),.1,.1),Color("95948a"))
	probe.rotation.z = atan2(axis.y,axis.x)
	probe.name = &"Sonda"
	probe.hide()

func pose(gear: float, extension: float) -> void:
	truck.visible = gear>.02
	truck.scale.y = maxf(.01,gear)
	for part in flaps:
		part.rotation.z = extension*.58
		part.position.y = -.23-.23*extension
