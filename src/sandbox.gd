extends Node3D
## Feel Sandbox — el primer paso del juego: avión + océano + cámara, sin combate.
## Objetivo: hacer que VOLAR enganche antes que nada (mecánica #1, skill tune-mechanic).
## Ensambla ambiente + océano + avión + cámara + referencias + HUD de debug.

const TUNING_PATH := "res://data/flight_tuning.tres"

var _director: MissionDirector


func _ready() -> void:
	# Los tunables se cargan por el autoload `Tuning` (así aparecen en el panel de desarrollo, F1) y se
	# inyectan a los sistemas, que los leen directo.
	var tuning: FlightTuning = Tuning.add(&"flight", "Vuelo", TUNING_PATH) as FlightTuning
	if tuning == null:
		tuning = FlightTuning.new()

	_build_environment()

	var ocean := Ocean.new()
	add_child(ocean)

	var mission_tuning: MissionTuning = Tuning.add(&"mission", "Misión", "res://data/mission_tuning.tres") as MissionTuning
	if mission_tuning == null:
		mission_tuning = MissionTuning.new()

	# Boyas de referencia a lo largo de todo el corredor, hasta pasada la flota (sin ellas, al ras no hay
	# con qué juzgar altura ni velocidad).
	var refs := ReferenceField.new()
	refs.x_to = mission_tuning.target_dist + 600.0
	add_child(refs)

	var plane := Aircraft.new()
	plane.tuning = tuning
	var pilot := PlayerController.new()      # quién maneja: el jugador (teclado / joystick)
	pilot.tuning = tuning
	plane.controller = pilot
	plane.add_child(pilot)
	plane.add_to_group(&"player")            # así lo encuentran las herramientas de debug, sin acoplarse
	add_child(plane)

	var cam := FlightCamera.new()
	cam.aircraft = plane
	cam.tuning = tuning
	add_child(cam)

	var hud := Hud.new()
	hud.aircraft = plane
	hud.camera = cam
	add_child(hud)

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


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"restart_mission") and _director != null:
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
