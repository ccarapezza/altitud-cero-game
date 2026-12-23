extends FilmStage
## Dobles a escala en los planos sobre el mar. Los aviones jugables quedan
## en pausa y cada doble conserva la matrícula y las cargas del suyo.
var pair: Array[Node3D] = []
var _shore: Node3D

func prepare(mission: MissionDef, _camera: Camera3D) -> void:
	for i in (3 if mission.strike else 2):
		var plane := mission.airframe.exterior.instantiate() as JetExterior
		plane.reduce_motion = true
		plane.power = .54
		add_child(plane)
		if mission.weapons():
			mission.weapons().install(plane,remaining_stores[i] if i < remaining_stores.size() else -1)
		if mission.roster:
			plane.assign(mission.roster.aircraft(i))
		elif i==1:
			plane.set_numeral()
		pair.append(plane)

func _coast() -> void:
	_shore = Node3D.new()
	add_child(_shore)
	var island := preload("res://assets/models/costa.glb").instantiate() as Node3D
	island.rotation.y = PI-.21
	_shore.add_child(island)
	var smoke := ShaderMaterial.new()
	smoke.shader = preload("res://shaders/incendio.gdshader")
	smoke.set_shader_parameter(&"noise_map",preload("res://assets/textures/oleaje.png"))
	var plume := QuadMesh.new()
	plume.size = Vector2(71.,80.)
	plume.material = smoke
	# Ambos focos quedan dentro del relieve, a distinta altura de la ladera.
	for origin: Vector3 in [Vector3(-165.,44.,114.),Vector3(275.,39.,98.)]:
		var puff := CPUParticles3D.new()
		puff.mesh = plume
		puff.position = island.transform*origin
		puff.local_coords = true
		puff.amount = 32
		puff.lifetime = 12. if origin.x < 0. else 8.
		puff.preprocess = puff.lifetime
		puff.direction = Vector3(-.4,1.,-.18)
		puff.spread = 19.
		puff.initial_velocity_min = 12.
		puff.initial_velocity_max = 21.
		puff.gravity = Vector3(-3.6,.52,-1.5)
		puff.scale_amount_min = .46
		puff.scale_amount_max = 1.26
		puff.scale_amount_curve = Curve.new()
		puff.scale_amount_curve.add_point(Vector2(0.,.36))
		puff.scale_amount_curve.add_point(Vector2(.72,1.))
		puff.color_ramp = Gradient.new()
		puff.color_ramp.colors = PackedColorArray([Color(1.,1.,1.,.69),Color(1.,1.,1.,0.)])
		_shore.add_child(puff)

func sample(t: float) -> void:
	if action == &"costa" and not _shore:
		_coast()
	if _shore:
		_shore.visible = action == &"costa"
		_shore.position = Vector3(1950.-action_time*179.,0.,-985.)
	var turning := action == &"viraje"
	for i in pair.size():
		var plane := pair[i]
		var u := smoothstep(0.,4.7,action_time-.34*i) if turning else 0.
		var side := -1. if i == 1 else 1.
		var lateral := 0. if i==0 else side*(17.+.6*i)
		var stagger := 0.
		if i == 1:
			stagger = 10.+t*.62
		elif i == 2:
			stagger = 4.+t*.35 if action == &"costa" else -14.+t*.32
		var bank := -.05*sin(t*.68+i)-1.04*sin(PI*u)
		var course := Basis(Vector3.UP,.73*u)
		plane.position = Vector3(0.,74.,0.)+course*Vector3(stagger,i*3.+.4*sin(t+i),lateral)
		plane.basis = course*Basis(Vector3.BACK,.036*sin(PI*u))*Basis(Vector3.RIGHT,bank)
