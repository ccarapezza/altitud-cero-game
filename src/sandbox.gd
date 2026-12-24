extends Node3D
## Feel Sandbox — el primer paso del juego: avión + océano + cámara, sin combate.
## Objetivo: hacer que VOLAR enganche antes que nada (mecánica #1, skill tune-mechanic).
## Ensambla ambiente + océano + avión + cámara + referencias + HUD de debug.

const TUNING_PATH := "res://data/flight_tuning.tres"

var _director: MissionDirector
@export var standalone_training := false
@export var sea_pass := false
var _south: SouthAtlantic
var _pilot: Aircraft
var _view: FlightCamera
var _back_time := 0.0
var _sound: FlightAudio
var _hud: Hud


func _ready() -> void:
	# Los tunables se cargan por el autoload `Tuning` (así aparecen en el panel de desarrollo, F1) y se
	# inyectan a los sistemas, que los leen directo.
	var frame := preload("res://data/campaign/a4b.tres")
	var flight_path := frame.flight.resource_path if standalone_training else TUNING_PATH
	var flight_key := &"a4b" if standalone_training else &"flight"
	var tuning := Tuning.add(flight_key, "Vuelo", flight_path) as FlightTuning
	if tuning == null:
		tuning = frame.flight if standalone_training else FlightTuning.new()

	if standalone_training:
		_south = SouthAtlantic.new()
		add_child(_south)
		_south.coast.hide()
		_south.squall(0)
		_sound = FlightAudio.new()
		add_child(_sound)
	else:
		set_process(false)
		_build_environment()
		var ocean := Ocean.new()
		add_child(ocean)

	var route := "res://data/campaign/poligono.tres" if standalone_training else "res://data/mission_tuning.tres"
	var mission_key := &"poligono" if standalone_training else &"mission"
	var mission_tuning := Tuning.add(mission_key, "Misión", route) as MissionTuning
	if mission_tuning == null:
		mission_tuning = MissionTuning.new()

	# Boyas de referencia a lo largo de todo el corredor, hasta pasada la flota (sin ellas, al ras no hay
	# con qué juzgar altura ni velocidad).
	if not sea_pass:
		var refs := ReferenceField.new()
		refs.x_to = mission_tuning.target_dist + 600.0
		add_child(refs)

	var plane := Aircraft.new()
	if standalone_training:
		plane.exterior = frame.exterior
		if not sea_pass:
			plane.store_visual = preload("res://assets/models/practica.glb")
	plane.tuning = tuning
	if standalone_training:
		plane.water = _south.water
		EventBus.player_down.connect(_on_player_down)
	var pilot := PlayerController.new()      # quién maneja: el jugador (teclado / joystick)
	pilot.tuning = tuning
	plane.controller = pilot
	plane.add_child(pilot)
	plane.add_to_group(&"player")            # así lo encuentran las herramientas de debug, sin acoplarse
	add_child(plane)

	var cam := FlightCamera.new()
	_pilot = plane
	_view = cam
	cam.close_chase = standalone_training
	cam.aircraft = plane
	cam.tuning = tuning
	add_child(cam)

	var hud := Hud.new()
	_hud = hud
	hud.training = standalone_training
	hud.instruments_only = sea_pass
	if standalone_training:
		var preferences := Campaign.load_settings()
		hud.state.large_panel = preferences.large
		hud.state.inverted = preferences.invert
		pilot.inverted = preferences.invert
		pilot.assisted = preferences.assist
		cam.reduce_motion = preferences.reduced
		_south.reduce_motion = preferences.reduced
		if plane.jet_exterior:
			plane.jet_exterior.reduce_motion = preferences.reduced
	hud.aircraft = plane
	hud.camera = cam
	add_child(hud)
	if sea_pass:
		EventBus.player_respawned.connect(_begin_pass)
		_begin_pass()
		return

	# Combate (Fase 1: primer encuentro — firma/EMCON + un buque con AA + cañón).
	var combat := CombatSystem.new()
	combat.player = plane
	combat.tuning = Tuning.add(&"combat", "Combate", "res://data/combat_tuning.tres") as CombatTuning
	add_child(combat)
	hud.combat = combat

	# Estructura de misión en 3 actos (ingreso alto → picada → rasante) + escenario de prueba: el director
	# pone la flota, reinicia el intento y decide qué te pide el juego. Emite act_changed; la cámara y el HUD
	# reaccionan por su cuenta.
	var director := MissionDirector.new()
	director.player = plane
	director.combat = combat
	director.camera = cam
	director.tuning = mission_tuning
	add_child(director)
	hud.mission = director
	_director = director


func _begin_pass() -> void:
	var t := _pilot.tuning
	_pilot.reset_state(Vector3.UP * 5. / t.meters_per_unit, Basis.IDENTITY,
			t.speed_start, t.throttle_cruise, t.fuel_start)


func _on_player_down(_reason: StringName) -> void:
	if not _pilot.water_impact:
		return
	var panel_visible := _hud.visible
	_hud.hide()
	_sound.pause_streams(true)
	# El director encola su reinicio al recibir player_down. Dejarlo pendiente
	# mientras la cámara y el mar siguen activos.
	if _director:
		_director.process_mode = PROCESS_MODE_DISABLED
		_director.combat.process_mode = PROCESS_MODE_DISABLED
	_hud.process_mode = PROCESS_MODE_DISABLED
	_view.process_mode = PROCESS_MODE_DISABLED
	_south.begin_impact(_pilot, _view)
	await _south.impact_finished
	if sea_pass:
		_begin_pass()
	else:
		_director.process_mode = PROCESS_MODE_INHERIT
		_director.combat.process_mode = PROCESS_MODE_INHERIT
		_director.apply_pending_start()
	# El mar y las gotas también tienen que volver al inicio en este cuadro.
	_south.track(_pilot,0.)
	_view.sea_spray(0.,_south.water.clock,0.)
	_pilot.show()
	_view.process_mode = PROCESS_MODE_INHERIT
	_view.show()
	_view.make_current()
	_hud.process_mode = PROCESS_MODE_INHERIT
	_hud.visible = panel_visible
	_sound.pause_streams(false)


func _process(delta: float) -> void:
	if not _pilot.water_impact:
		_south.track(_pilot, delta)
		_view.sea_spray(delta, _south.water.clock, _south.spindrift)
		_sound.mix_flight(_pilot, _view, delta, _south.surface_rush)
	var back := Bindings.primary(&"toggle_help",true) as InputEventJoypadButton
	var holding := false
	for device in Input.get_connected_joypads():
		if back and Input.is_joy_button_pressed(device,back.button_index):
			holding = true
			break
	_back_time = _back_time + delta if holding else 0.0
	if _back_time >= 1.2:
		_back_time = 0.
		get_tree().change_scene_to_file.call_deferred("res://scenes/Campaign.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if standalone_training and event is InputEventKey and event.is_action_pressed(&"ui_cancel"):
		get_tree().change_scene_to_file.call_deferred("res://scenes/Campaign.tscn")
		return
	if event.is_action_pressed(&"restart_mission"):
		if _south and _south.impact:
			_south.finish_impact()
		elif sea_pass:
			_begin_pass()
		elif _director != null:
			_director.restart()


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME  # nubes que derivan
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.76)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.35  # que la niebla NO borre el cielo/nubes, solo difumine la distancia
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 40, 0)  # en ángulo: la sombra se desplaza con la altitud
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	add_child(sun)
