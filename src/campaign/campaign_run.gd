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
var _meter: float
var _weather := 0.

func _ready() -> void:
	var frame := definition.airframe
	_meter = 1.0 / frame.flight.meters_per_unit
	environment.showcase.hide()
	environment.coast.show()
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
	player.reset_state(Vector3.UP*definition.start_height*_meter,Basis.IDENTITY,
			frame.flight.speed_start,frame.flight.throttle_cruise,frame.flight.fuel_start)
	camera.aircraft = player
	camera.tuning = player.tuning
	camera.close_chase = true
	camera.far = 5200
	add_child(camera)
	camera.make_current()
	merchant = definition.vessel.instantiate() as Node3D
	merchant.position = Vector3(definition.vessel_at,0,218)*_meter
	merchant.rotation.y = -PI*.5
	merchant.scale = Vector3.ONE*_meter
	add_child(merchant)
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	wingman.leader = player
	wingman.sortie = director
	add_child(wingman)
	director.definition = definition
	director.player = player
	director.finished.connect(_end)
	director.transmission.connect(radio.play)
	add_child(director)
	hud.aircraft = player
	hud.camera = camera
	hud.sortie = director
	add_child(hud)
	radio.bank = definition.dialogue
	hud.add_child(radio)
	radio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sound)
	_process(0)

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
	# Al volver de una pausa o con audio muy atrasado, la pregunta tiene prioridad.
	if director.leg in [Sortie.Leg.CHOICE, Sortie.Leg.IDENTIFY] and not radio.key.is_empty():
		radio.clear()
	if director.leg == Sortie.Leg.RETURN and wingman.state == Wingman.State.FORMATION and wingman.position.distance_to(player.position) < 70.*_meter:
		director.on_station()
	var pose := player.view_transform()
	camera.observation_target = merchant if controls.observing and director.can_look() else null
	# El chubasco oscurece la cubierta al llegar. La espera da tiempo a que pase.
	var front_m := pose.origin.x / _meter - definition.report_at
	var weather := smoothstep(-2700.,-200.,front_m)
	if director.leg in [Sortie.Leg.IDENTIFY, Sortie.Leg.RETURN, Sortie.Leg.WAIT]:
		weather = 0.
	_weather = move_toward(_weather,weather,delta*.25)
	environment.squall(_weather)
	environment.track(player, delta)
	var hull := Vector2(merchant.position.x, merchant.position.z) / _meter
	var water := environment.water
	camera.sea_spray(delta, water.clock, environment.spindrift)
	merchant.position.y = water.height_m(hull, 2) * _meter * .63
	merchant.rotation.x = (water.height_m(hull + Vector2(9.,0.),3) - water.height_m(hull - Vector2(9.,0.),3)) * .025
	sound.mix_flight(player, camera, delta, environment.surface_rush, not radio.key.is_empty(), _weather)

func _end(result: Dictionary) -> void:
	process_mode = Node.PROCESS_MODE_DISABLED
	sound.stop()
	radio.voice.stop()
	if player.water_impact:
		hud.hide()
		wingman.hide()
		environment.begin_impact(player, camera)
		await environment.impact_finished
	finished.emit(result)
