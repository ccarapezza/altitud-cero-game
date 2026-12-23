class_name CampaignRun
extends Node3D
## Raíz de un intento. Al salir se liberan juntos los actores, sus señales y la radio.
signal finished(result: Dictionary)

var definition: MissionDef
var environment: SouthAtlantic
var player := Aircraft.new()
var controls := CampaignController.new()
var camera := FlightCamera.new()
var director := Sortie.new()
var radio := FlightRadio.new()
var hud := Hud.new()
var sound := FlightAudio.new()
var wingman := Wingman.new()
var merchant: Node3D
var tanker: RefuelStage
var _meter: float
var _weather := 0.
var _ship: DamageableShip
var _cooldown := 0.
var _failure: Dictionary
var _aftermath := 0.
var _cut := false
var _gun := AudioStreamPlayer.new()

func _ready() -> void:
	var frame := definition.airframe
	_meter = 1.0 / frame.flight.meters_per_unit
	environment.showcase.hide()
	environment.coast.visible = not definition.refuel
	environment.coast.position = Vector3.ZERO
	player.tuning = frame.flight
	if definition.fuel_multiplier != 1.:
		player.tuning = frame.flight.duplicate() as JetTuning
		player.tuning.fuel_burn *= definition.fuel_multiplier
	player.water = environment.water
	player.exterior = frame.exterior
	controls.tuning = player.tuning
	player.controller = controls
	player.add_child(controls)
	player.add_to_group(&"player")
	add_child(player)
	var altitude := definition.refuel.height_m if definition.refuel else definition.start_height
	var fuel := definition.refuel.initial_fuel if definition.refuel else frame.flight.fuel_start
	player.reset_state(Vector3.UP*altitude*_meter,Basis.IDENTITY,frame.flight.speed_start,frame.flight.throttle_cruise,fuel)
	camera.aircraft = player
	camera.tuning = player.tuning
	camera.close_chase = true
	camera.far = 5200
	add_child(camera)
	camera.make_current()
	merchant = definition.vessel.instantiate() as Node3D
	director.definition = definition
	merchant.position = director.contact_position()
	merchant.rotation.y = -PI*.5
	merchant.scale = Vector3.ONE*_meter
	add_child(merchant)
	_ship = merchant as DamageableShip
	if _ship:
		_ship.struck.connect(_on_strike)
		_gun.stream = preload("res://assets/audio/canon.wav")
		_gun.volume_db = -8.
		add_child(_gun)
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	wingman.leader = player
	wingman.sortie = director
	add_child(wingman)
	controls.sortie = director
	director.player = player
	director.departed.connect(_depart)
	director.rendezvous.connect(_meet)
	director.finished.connect(_end)
	director.transmission.connect(radio.play)
	add_child(director)
	hud.aircraft = player
	hud.camera = camera
	hud.sortie = director
	add_child(hud)
	radio.bank = director.lines
	if definition.roster:
		if player.jet_exterior:
			player.jet_exterior.assign(definition.roster.aircraft(0))
		if wingman.jet_exterior:
			wingman.jet_exterior.assign(definition.roster.aircraft(1))
	hud.add_child(radio)
	radio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sound)
	_process(0)

func _meet(flight: RefuelFlight) -> void:
	radio.clear()
	tanker = flight.profile.tanker.instantiate() as RefuelStage
	tanker.flight = flight
	tanker.pilot = player
	tanker.wing = wingman
	tanker.camera = camera
	camera.refueling = flight
	add_child(tanker)
	merchant.hide()

func _depart(offset: Vector2) -> void:
	camera.refueling = null
	merchant.position = director.contact_position()
	merchant.reset_physics_interpolation()
	merchant.show()
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	environment.coast.position = (Vector3(offset.x,0.,offset.y)+Vector3.RIGHT*(definition.report_at-18100.))*_meter
	environment.coast.show()
	environment.coast.reset_physics_interpolation()

func pause_audio(paused: bool) -> void:
	sound.pause_streams(paused)
	if is_instance_valid(tanker):
		tanker.pause_audio(paused)

func apply_settings(settings: Dictionary) -> void:
	controls.assisted = settings.assist
	controls.inverted = settings.invert
	hud.state.inverted = settings.invert
	hud.state.large_panel = settings.large
	radio.configure(settings)
	camera.reduce_motion = settings.reduced
	if player.jet_exterior:
		player.jet_exterior.reduce_motion = settings.reduced
	if wingman.jet_exterior:
		wingman.jet_exterior.reduce_motion = settings.reduced

func _process(delta: float) -> void:
	if _cut:
		environment.water.advance(delta,_weather)
		_float_merchant()
		return
	# Al volver de una pausa o con audio muy atrasado, la pregunta tiene prioridad.
	if director.leg in [Sortie.Leg.CHOICE, Sortie.Leg.IDENTIFY] and not radio.key.is_empty():
		radio.clear()
	if director.leg == Sortie.Leg.RETURN and wingman.state == Wingman.State.FORMATION and wingman.position.distance_to(player.position) < 70.*_meter:
		director.on_station()
	var pose := player.view_transform()
	camera.observation_target = merchant if controls.observing and director.can_look() else null
	# El chubasco oscurece la cubierta al llegar. La espera da tiempo a que pase.
	var front_m := pose.origin.x / _meter - director.route_offset.x - definition.report_at
	var weather := smoothstep(-2700.,-200.,front_m)
	if director.leg in [Sortie.Leg.REFUEL, Sortie.Leg.IDENTIFY, Sortie.Leg.RETURN, Sortie.Leg.WAIT]:
		weather = 0.
	_weather = move_toward(_weather,weather,delta*.25)
	environment.squall(_weather)
	environment.track(player, delta)
	camera.sea_spray(delta, environment.water.clock, environment.spindrift)
	_float_merchant()
	sound.mix_flight(player, camera, delta, environment.surface_rush, not radio.key.is_empty(), _weather)

func _float_merchant() -> void:
	var hull := Vector2(merchant.position.x, merchant.position.z) / _meter
	var water := environment.water
	merchant.position.y = water.height_m(hull, 2) * _meter * .63
	merchant.rotation.x = (water.height_m(hull + Vector2(9.,0.),3) - water.height_m(hull - Vector2(9.,0.),3)) * .025

func _physics_process(delta: float) -> void:
	if not _ship or not definition.cannon or director.leg == Sortie.Leg.REFUEL:
		return
	# El parte se cierra al primer impacto. La ráfaga puede continuar hasta el corte.
	if not _failure.is_empty():
		_aftermath += delta
		if not _cut and (_aftermath >= .95 or _ship.destroyed or player.water_impact):
			_show_damage()
		if _ship.flooding >= 1. or (not _ship.destroyed and _aftermath > 4. and not _rounds_inbound()):
			_failure.sunk = _ship.destroyed
			process_mode = Node.PROCESS_MODE_DISABLED
			finished.emit(_failure)
			return
	if _cut or player.water_impact:
		return
	_cooldown -= delta
	if controls.firing and _cooldown <= 0. and not player.is_gloc():
		var tuning := definition.cannon
		_cooldown = tuning.cannon_cd
		var shot := Projectile.new()
		var direction := player.forward()
		shot.vessel = _ship
		shot.setup("cannon",player.position+direction*4.,direction*tuning.cannon_speed,
			null,tuning.cannon_damage,null,tuning)
		add_child(shot)
		shot.reset_physics_interpolation()
		_gun.play()
		EventBus.weapon_fired.emit(&"cannon")

func _rounds_inbound() -> bool:
	var radius := _ship.profile.length_m*.6*_meter
	for shot in get_children():
		if shot is Projectile:
			var end: Vector3 = shot.position + shot.vel * shot.remaining_seconds()
			var closest := Geometry3D.get_closest_point_to_segment(merchant.position,shot.position,end)
			if closest.distance_to(merchant.position) <= radius:
				return true
	return false

func _on_strike(_zone: int, _point: Vector3) -> void:
	director.hit_merchant()

func _show_damage() -> void:
	_cut = true
	sound.stop()
	for actor: Node in [player,wingman,camera]:
		actor.process_mode = Node.PROCESS_MODE_DISABLED
	player.hide()
	wingman.hide()
	hud.hide()
	camera.hide()
	environment.spray.clear(merchant.position)
	var view := Camera3D.new()
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.fov = 46.
	add_child(view)
	view.position = merchant.position + Vector3(-139,48,58)*_meter
	view.look_at(merchant.position+Vector3.UP*8.*_meter)
	view.make_current()
	_gun.stream = preload("res://assets/audio/impacto.ogg")
	_gun.volume_db = -9.
	_gun.play()
	environment.water.center_on(view.position)
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(-8000,0))

func _end(result: Dictionary) -> void:
	if result.outcome == &"fuego_amigo":
		_failure = result
		radio.clear()
		return
	process_mode = Node.PROCESS_MODE_DISABLED
	sound.stop()
	radio.voice.stop()
	if player.water_impact:
		hud.hide()
		wingman.hide()
		environment.begin_impact(player, camera)
		await environment.impact_finished
	finished.emit(result)
