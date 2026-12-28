extends FilmStage
## Decorados rápidos en metros. Las tomas, intervenciones y cortes están
## en recursos de campaña. La misma base recibe la carga del regreso.
@export_enum("Mesa","Travesía","Regreso","Puente") var set_id := 0
@export var contact_scene: PackedScene = preload("res://scenes/NavalContact.tscn")
@export var actor_scene: PackedScene = preload("res://scenes/NavalCrew.tscn")
@export var scout_scene: PackedScene = preload("res://scenes/Neptune.tscn")
var scout: Node3D
var actors: Array[Node3D] = []
var planes: Array[JetExterior] = []
var chart: Node3D
var light: DirectionalLight3D
var line: Node3D
var fx: AudioStreamPlayer

func prepare(mission: MissionDef, _camera: Camera3D) -> void:
	if set_id!=1:
		var world := WorldEnvironment.new()
		world.environment = Environment.new()
		world.environment.background_mode = Environment.BG_COLOR
		world.environment.background_color = Color("8b9eaa")
		world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		world.environment.ambient_light_color = Color("b5cddd")
		world.environment.ambient_light_energy = .74
		add_child(world)
		light = DirectionalLight3D.new()
		light.rotation_degrees = Vector3(-52,-32,0)
		light.shadow_enabled = true
		add_child(light)
	if set_id==3:
		_bridge()
		return
	if set_id!=1:
		_base()
	for i in 2:
		var plane := mission.airframe.exterior.instantiate() as JetExterior
		add_child(plane)
		plane.assign(mission.roster.aircraft(i),set_id!=1)
		mission.weapons().install(plane)
		if i < remaining_stores.size():
			mission.weapons().show_missile(plane,remaining_stores[i]>0)
		plane.position = Vector3(-1.-i*10.,2.08,-8.-i*12.)
		plane.power = 0.
		planes.append(plane)
		if set_id!=1:
			var kit := FlightFittings.new()
			kit.fit(plane,mission.airframe)
			kit.pose(1.,0.)
		else:
			plane.visible = i==0 or not detached
			plane.position = Vector3(-i*20.,18.+i*1.6,-i*26.)
			plane.power = .73

func _base() -> void:
	StageParts.box(self,Vector3(0,-.1,0),Vector3(150,.2,135),Color("4a5250"))
	for i in range(-6,7):
		StageParts.box(self,Vector3(i*5,4,-29),Vector3(.27,8,.37),Color("363e47"))
		StageParts.box(self,Vector3(i*5,3,-29.3),Vector3(5,6,.18),Color("57636a"))
		StageParts.box(self,Vector3(i*5,6.8,-29),Vector3(4.65,1.4,.17),Color("93a9ae"),true)
		StageParts.box(self,Vector3(i*5,5,-28.9),Vector3(4.9,.38,.06),Color("d1a354"))
		StageParts.box(self,Vector3(-5,0,i*5),Vector3(37,.012,.08),Color("808175"))
	StageParts.block_letter(self,Vector3(0,4,-28.7),"AVIACIÓN NAVAL    /    RÍO GRANDE",.014,Color.WHITE)
	StageParts.box(self,Vector3(0,.92,0),Vector3(2.9,.1,1.53),Color("835939"))
	for side in [-1,1]:
		StageParts.box(self,Vector3(side, .46,0),Vector3(.12,.92,1.1),Color("474640"))
	chart = StageParts.box(self,Vector3(0,.985,0),Vector3(1.7,.02,1.1),Color("a2b6ae"))
	for i in range(-5,6):
		StageParts.box(self,Vector3(.14*i,1.,0),Vector3(.005,.005,1.06),Color("476574"))
	StageParts.box(self,Vector3(0,1.008,0),Vector3(1.4,.009,.018),Color("943126")).rotation.y = .43
	var contact := contact_scene.instantiate() as Node3D
	contact.position = Vector3(.6,1.02,-.28)
	contact.rotation.y = .43
	contact.scale = Vector3.ONE*.0017
	add_child(contact)
	_person(Vector3(-1.32,0,-.95),.65,Color("455643"))
	_person(Vector3(.8,0,-1.),-.48,Color("545d45"))
	_person(Vector3(1.59,0,.09),-1.65,Color("373e43"))
	if set_id==0:
		scout = scout_scene.instantiate()
		add_child(scout)
		scout.position = Vector3(1280,80,0)
		# La plataforma queda fuera del encuadre del explorador.
		StageParts.box(self,Vector3(1280,-.32,0),Vector3(8500,.2,8500),Color("3a515c"))
		# Puesto del explorador en otro sector del decorado.
		StageParts.box(self,Vector3(25,1.4,-.36),Vector3(4,4,.3),Color("344045"))
		StageParts.box(self,Vector3(25,1.35,0),Vector3(1.2,1.16,.4),Color("242b2b"))
		var scope := StageParts.box(self,Vector3(25,1.35,.235),Vector3(.96,.92,.05),Color("22453d"),true)
		for i in range(-3,4):
			StageParts.box(scope,Vector3(i*.13,0,.03),Vector3(.003,.9,.003),Color("4c8060"),true)
		line = StageParts.box(scope,Vector3(0,0,.035),Vector3(.007,.85,.01),Color("8feda8"),true)
		StageParts.box(scope,Vector3(.19,.24,.04),Vector3(.062,.035,.01),Color("c2fcb1"),true)
		StageParts.block_letter(self,Vector3(25,.72,.25),"2-P-112",.002,Color.WHITE)

func _person(at: Vector3, yaw: float, uniform: Color) -> void:
	var person := actor_scene.instantiate() as Node3D
	if "uniform" in person:
		person.set("uniform",uniform)
	add_child(person)
	person.position = at
	person.rotation.y = yaw
	actors.append(person)

func _bridge() -> void:
	StageParts.box(self,Vector3(0,-.05,0),Vector3(13,.1,10),Color("293e48"))
	StageParts.box(self,Vector3(0,1.6,-16),Vector3(51,19,.4),Color("97acb6"),true)
	StageParts.box(self,Vector3(0,.59,-12),Vector3(50,1.,15),Color("34515d"))
	StageParts.box(self,Vector3(0,.65,-2.9),Vector3(13,1.3,.28),Color("566565"))
	StageParts.box(self,Vector3(0,2.81,-3.16),Vector3(13,.43,.43),Color("35454b"))
	# Gotas sobre el parabrisas del puente.
	for i in 64:
		var drop := Vector3(-4.+fposmod(i*2.76,8.),1.31+fposmod(i*.649,1.26),-2.97)
		StageParts.box(self,drop,Vector3(.008,.024+.006*(i%9),.007),Color("b6c9cc"),true).rotation.z = -.27
	for i in range(-4,5):
		StageParts.box(self,Vector3(i*1.6,1.96,-3),Vector3(.12,1.6,.16),Color("293c44")).rotation.x = -.14
	var desk := StageParts.box(self,Vector3(0,.64,-2),Vector3(7,1.25,.62),Color("354443"))
	for i in range(-5,6):
		StageParts.box(desk,Vector3(i*.6,.69,.11),Vector3(.47,.11,.24),Color("172629")).rotation.x = -.31
		StageParts.box(desk,Vector3(i*.6,.76,.152),Vector3(.29,.05,.055),Color("c48346"),true)
	_person(Vector3(-1.,0,-1.04),2.9,Color("293446"))
	_person(Vector3(.71,0,-.86),3.5,Color("384659"))
	line = StageParts.box(self,Vector3(3,1.46,-8),Vector3(3,.044,.04),Color("f8f3de"),true)
	line.rotation.z = .13
	fx = AudioStreamPlayer.new()
	fx.stream = preload("res://assets/audio/impacto.ogg")
	fx.volume_db = -13
	add_child(fx)

func change_light(cue: StringName) -> void:
	if cue==&"strike":
		line.hide()
		fx.play()
		light.light_color = Color("f59166")
		light.light_energy = .34
	elif cue==&"help":
		light.light_color = Color("c49572")
		light.light_energy = .52
	elif cue==&"failure":
		line.get_parent().hide()

func sample(time: float) -> void:
	for i in actors.size():
		actors[i].rotation.z = .017*sin(time*1.5+i)
	if set_id==0:
		scout.rotation.x = .064*sin(time*.9)
		scout.position.x = 1280.+minf(7.,time*1.45)
		line.rotation.z = time*.86
		actors[2].rotation.y = -1.65+.24*sin(time*.9)
		if actors[0].has_method("tap"):
			actors[0].tap(action_time-11. if action==&"brief" else -1.)
		if action==&"brief":
			actors[0].rotation.x = .13*smoothstep(0.,1.4,action_time)
			actors[1].rotation.y = -.48-.34*smoothstep(2.,4.,action_time)
	if set_id==1:
		for i in planes.size():
			planes[i].rotation.z = .02*sin(time+i)
			planes[i].rotation.x = .1*sin(time*.4+i)
	if set_id==3:
		line.position.x = 4.-.68*time
		if action==&"trail":
			actors[1].rotation.y = 3.5-.94*smoothstep(2.4,4.3,action_time)
		if action==&"strike":
			actors[0].position.y = -.65*smoothstep(0.,.54,action_time)
			actors[1].rotation.z = -.28*sin(minf(PI,action_time*4.))
		if action==&"help":
			actors[1].rotation.y = lerpf(3.5,4.65,smoothstep(0.,2.,action_time))
			actors[0].position.y = -.65+.65*smoothstep(1.,3.5,action_time)
			actors[1].rotation.z = -.35*sin(minf(PI,action_time*.86))
