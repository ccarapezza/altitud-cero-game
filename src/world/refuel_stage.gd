class_name RefuelStage
extends Node3D
## El avión y las mangueras usan metros locales. El contacto se decide en
## RefuelFlight. La animación interpola las dos puntas con los mismos ticks.
const DROGUE := preload("res://assets/models/canasta.glb")
const GREEN := Color("#54ff91")
const RED := Color("#ff4829")
const READY := Color("#ffc051")

@export var rotor_centers: PackedVector3Array
var flight: RefuelFlight
var wing: Wingman
var pilot: Aircraft
var camera: FlightCamera
var rotors: Array[MeshInstance3D] = []
var baskets: Array[Node3D] = []
var hoses: Array[MeshInstance3D] = []
var lights: Array[StandardMaterial3D] = []
var engine := AudioStreamPlayer.new()
var valve := AudioStreamPlayer.new()
var _last := RefuelFlight.Phase.JOIN
var _probe: MeshInstance3D
var _meters := 4.
var _leaving := 0.

func _ready() -> void:
	_meters = pilot.tuning.meters_per_unit
	scale = Vector3.ONE/_meters
	var coating := ShaderMaterial.new()
	coating.shader = preload("res://shaders/hercules.gdshader")
	for child in $Modelo.get_children():
		if child is MeshInstance3D and child.mesh.surface_get_name(0) == "Chapa":
			child.material_override = coating
	_registration()
	var disk := QuadMesh.new()
	disk.size = Vector2(4.12,4.12)
	var blades := ShaderMaterial.new()
	blades.shader = preload("res://shaders/helice.gdshader")
	for center in rotor_centers:
		var rotor := MeshInstance3D.new()
		rotor.position = center
		rotor.mesh = disk
		rotor.rotation.y = -PI/2.
		rotor.material_override = blades
		rotor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(rotor)
		rotors.append(rotor)
	_line(1.)
	_line(-1.)
	# En la vista interior se oculta la malla exterior completa. Mantener
	# únicamente la sonda del mismo GLB en el lugar que ocupa visto de afuera.
	if pilot.jet_exterior:
		var source := pilot.jet_exterior.get_node_or_null("Sonda") as MeshInstance3D
		if source:
			_probe = MeshInstance3D.new()
			_probe.mesh = source.mesh
			_probe.transform = pilot.jet_exterior.transform*source.transform
			_probe.hide()
			pilot.add_child(_probe)
	engine.stream = preload("res://assets/audio/helices.wav")
	engine.volume_db = -60.
	valve.volume_db = -7.
	add_child(engine)
	add_child(valve)
	engine.play()
	_pose(0.)
	reset_physics_interpolation()

func _registration() -> void:
	for side: int in [-1,1]:
		for i in 2:
			var label := Label3D.new()
			label.font = preload("res://assets/fonts/NotoSansMono-Medium.ttf")
			label.text = flight.profile.registration if i == 0 else "FUERZA AEREA ARGENTINA"
			label.font_size = 52
			label.outline_size = 0
			label.pixel_size = .014 if i==0 else .008
			label.modulate = Color("#e1d8be")
			label.shaded = true
			label.double_sided = false
			label.position = Vector3(-2.3,.11,side*1.961) if i==0 else Vector3(3.63,.93,side*1.751)
			label.rotation.x = -side*(.06 if i==0 else .48)
			label.rotation.z = 0.
			if side<0:
				label.rotate_object_local(Vector3.UP,PI)
			add_child(label)

func _line(side: float) -> void:
	var end := flight.profile.socket_m
	end.z *= side
	var cylinder := CylinderMesh.new()
	cylinder.height = 1.
	cylinder.top_radius = .055
	cylinder.bottom_radius = .055
	cylinder.radial_segments = 9
	cylinder.rings = 42
	var rubber := ShaderMaterial.new()
	rubber.shader = preload("res://shaders/manguera.gdshader")
	var hose := MeshInstance3D.new()
	hose.mesh = cylinder
	hose.material_override = rubber
	hose.custom_aabb = AABB(Vector3(-34,-14,-6),Vector3(35,21,12))
	hose.position = end
	add_child(hose)
	hoses.append(hose)
	var basket := DROGUE.instantiate() as Node3D
	baskets.append(basket)
	add_child(basket)
	var lamp := StandardMaterial3D.new()
	lamp.emission_enabled = true
	lamp.emission_energy_multiplier = 3.6
	lights.append(lamp)
	for k in [-1.,0.,1.]:
		var lens := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = .106
		sphere.height = .212
		sphere.radial_segments = 12
		sphere.rings = 5
		lens.mesh = sphere
		lens.material_override = lamp
		lens.position = end+Vector3(-.032,.355,.237*k)
		add_child(lens)

func _exit_tree() -> void:
	engine.stop()
	valve.stop()
	if is_instance_valid(_probe) and is_instance_valid(pilot):
		_probe.queue_free()

func pause_audio(paused: bool) -> void:
	engine.stream_paused = paused
	valve.stream_paused = paused

func _physics_process(delta: float) -> void:
	if flight.phase == RefuelFlight.Phase.CLEAR:
		_leaving += delta
		if _leaving > 12. or position.distance_to(pilot.position)*_meters > 950.:
			queue_free()
			return
	_pose(delta)

func _pose(dt: float) -> void:
	var origin := flight.tanker_m()+Vector3.RIGHT*(_leaving*flight.profile.speed_mps)
	position = origin/_meters
	for i in 2:
		var side := 1. if i==0 else -1.
		var on := flight.coupled() if i==0 else wing.connected
		var ready := flight.phase in [RefuelFlight.Phase.FULL,RefuelFlight.Phase.DEPART,RefuelFlight.Phase.CLEAR] if i==0 else wing.loaded
		var center := flight.free_basket(side)-flight.tanker_m()
		var receiver: Node3D = pilot if i==0 else wing
		if on:
			center = receiver.position*_meters-origin+receiver.basis*flight.probe_m
		elif dt>0. and ((i==1 and wing.loaded) or (i==0 and flight.phase in [RefuelFlight.Phase.DEPART,RefuelFlight.Phase.RECOVER])):
			center = baskets[i].position.lerp(center,1.-exp(-dt*5.5))
		baskets[i].position = center
		var hose := hoses[i]
		hose.set_instance_shader_parameter(&"end_point",center-hose.position+Vector3.RIGHT*.67)
		hose.set_instance_shader_parameter(&"sway",(.14 if on else .23)*sin(flight.elapsed*1.21+side))
		var tint := RED if ready or (i==0 and flight.phase==RefuelFlight.Phase.RECOVER) else GREEN if on else READY
		if lights[i].emission != tint:
			lights[i].albedo_color = tint
			lights[i].emission = tint
	if flight.phase != _last:
		if flight.phase in [RefuelFlight.Phase.TRANSFER,RefuelFlight.Phase.DEPART,RefuelFlight.Phase.RECOVER]:
			var connect_now := flight.phase == RefuelFlight.Phase.TRANSFER
			valve.stream = preload("res://assets/audio/acople.wav") if connect_now else preload("res://assets/audio/desacople.wav")
			valve.play()
		_last = flight.phase

func _process(_delta: float) -> void:
	var age := flight.elapsed+_leaving
	for i in rotors.size():
		rotors[i].set_instance_shader_parameter(&"phase",i+age*(3.18+.071*i))
	if _probe:
		_probe.visible = camera.is_cockpit() and _leaving<=0.
	var dist := pilot.position.distance_to(position)*_meters
	engine.volume_db = -9.-52.*smoothstep(40.,660.,dist)-(5. if camera.is_cockpit() else 0.)-39.*smoothstep(6.,12.,_leaving)
	engine.pitch_scale = 1.+clampf((pilot.velocity.x*_meters-flight.profile.speed_mps)/345.,-.08,.13)
