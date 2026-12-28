class_name NavalStage
extends Node3D
var route: NavalSortie
var lead := FlightFittings.new()
var second := FlightFittings.new()
var audio := AudioStreamPlayer.new()
var rumble := AudioStreamPlayer.new()
var two_clicks := -1.
var strip: Node3D

func build(director: NavalSortie) -> void:
	route = director
	var f := route.route.field
	strip = f.surface.instantiate()
	strip.scale = Vector3.ONE/route.player.tuning.meters_per_unit
	add_child(strip)
	strip.build(f)
	lead.fit(route.player.jet_exterior,route.definition.airframe)
	second.fit(route.wing.jet_exterior,route.definition.airframe)
	route.separated.connect(_depart)
	route.sound_event.connect(_sound)
	add_child(audio)
	audio.volume_db = -7.
	rumble.stream = preload("res://assets/audio/rociones.ogg")
	rumble.volume_db = -65
	rumble.pitch_scale = .58
	add_child(rumble)
	rumble.play()
	_process(0.)

func _sound(key: StringName) -> void:
	audio.pitch_scale = 1.
	match key:
		&"mark":
			audio.stream = preload("res://assets/audio/acople.wav")
			audio.pitch_scale = 1.65
		&"empty",&"contacts",&"sector":
			audio.stream = preload("res://assets/audio/llave.wav")
			audio.pitch_scale = .77 if key==&"empty" else 1.52
		&"signal":
			audio.stream = preload("res://assets/audio/llave.wav")
			two_clicks = .19
		&"touch": audio.stream = preload("res://assets/audio/acople.wav")
		_: audio.stream = preload("res://assets/audio/desacople.wav")
	audio.play()

func _process(dt: float) -> void:
	var p := route.player
	lead.pose(p.landing.gear,p.landing.extension)
	second.pose(route.wing.gear_ratio,.5*route.wing.gear_ratio)
	if two_clicks > 0.:
		two_clicks -= dt
		if two_clicks <= 0.:
			audio.play()
	var amount := smoothstep(0.,90.,p.speed_kn()) if p.landing.ground else route.weather*.55
	rumble.volume_db = linear_to_db(maxf(.0001,amount*.32))

func _depart(i: int) -> void:
	var model := route.player.jet_exterior if i==0 else route.wing.jet_exterior
	var part := model.get_node_or_null(route.definition.weapons().missile_mesh) as Node3D
	if not part:
		return
	var store := part.duplicate() as Node3D
	add_child(store)
	store.global_transform = part.global_transform
	var forward := model.global_basis.x.normalized()
	var start := store.position
	var path := create_tween()
	var speed := route.player.speed
	var m := route.player.tuning.meters_per_unit
	path.tween_method(func(t: float):
		store.position = start+forward*(speed*t+maxf(0.,t-.4)*t*24.)-Vector3.UP*minf(3.6,t*t*4.9)/m
	,0.,1.75,1.75)
	path.tween_callback(store.queue_free)
