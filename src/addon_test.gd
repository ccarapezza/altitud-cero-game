extends Node3D
## BANCO DE PRUEBA PARALELO — avión con el addon "Simplified FlightSim" (RigidBody3D).
## NO toca nuestro Aircraft. Sirve para comparar el feel del modelo físico del addon
## (estabilidad emergente por torque, sin AoA/pérdida) contra el nuestro.
## Controles: W/S cabeceo · A/D alabeo · E/Q acelerador (igual que el otro).

const A_SCN := "res://addons/simplified_flightsim/Aircraft/Aircraft.tscn"
const STEER_SCN := "res://addons/simplified_flightsim/aircraft_modules/Steering/Steering.tscn"
const ENGINE_SCN := "res://addons/simplified_flightsim/aircraft_modules/Engine/Engine.tscn"
const FUEL_SCN := "res://addons/simplified_flightsim/aircraft_modules/EnergyContainer/EnergyContainer.tscn"

var _ac: RigidBody3D
var _steer: Node
var _engine: Node
var _cam: Camera3D
var _label: Label
var _start_speed := 24.0   # m/s (escala lenta estable del addon)


func _ready() -> void:
	_build_environment()
	add_child(Ocean.new())
	add_child(ReferenceField.new())
	_build_aircraft()
	_build_camera()
	_build_hud()


func _build_aircraft() -> void:
	_ac = load(A_SCN).instantiate()
	# Escala JET: masa e inercia grandes, fuerzas acordes (equilibrio ~180 m/s).
	_ac.mass = 1.0
	_ac.inertia = Vector3(3.0, 4.0, 2.0)  # (pitch X, yaw Y, roll Z): rolido pesado
	_ac.LiftFactor = 0.03          # sustentación ∝ v² (sin AoA) — equilibrio ~24 m/s
	_ac.LiftPointDistance = 0.0    # en el CoM → sin momento de cabeceo por sustentación
	_ac.DragFactor = Vector3(1.0, 2.0, 0.02)
	_ac.DragPointDistance = 1.0    # detrás del CoM → veleta emergente
	# El addon aplica la gravedad como FUERZA fija 9.8·Gravity (no ×masa) → Gravity = masa.
	_ac.Gravity = 1.0
	_ac.AirDensity = 1.0
	_ac.angular_damp = 4.0
	_ac.linear_damp = 0.0

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 0.6, 4.0)
	col.shape = box
	_ac.add_child(col)
	_ac.add_child(_make_mesh())

	# Módulos por código (evita los .tscn del addon que referencian sonidos del ejemplo).
	_steer = AircraftModule_Steering.new()
	_steer.SteeringType = 0        # AIR_PASSIVE (alas/timón por flujo de aire)
	_steer.PowerFactor = 0.5       # acorde a la inercia/velocidad (escala lenta)
	_steer.XPointDistance = 1.5
	_steer.YPointDistance = 0.8
	_steer.ZPointDistance = 1.0
	_ac.add_child(_steer)

	_engine = AircraftModule_Engine.new()
	_engine.PowerFactor = 20.0     # empuje (escala lenta)
	_engine.FuelRate = 0.0         # sin consumo para la prueba
	_ac.add_child(_engine)

	var fuel := AircraftModule_EnergyContainer.new()
	fuel.MaxCapacity = 1.0e9
	_ac.add_child(fuel)

	add_child(_ac)
	_ac.global_position = Vector3(0.0, 200.0, 0.0)
	# Arranco el motor sin la secuencia con sonido (que crashea con sfx null).
	_engine.is_engine_working = true
	_engine.current_power = 0.35
	_ac.linear_velocity = Vector3(0, 0, -1) * _start_speed


func _physics_process(delta: float) -> void:
	if _steer == null:
		return
	# Mismo esquema que nuestro avión (cabeceo/alabeo invertidos a gusto del usuario).
	var pitch := -Input.get_axis("pitch_down", "pitch_up")
	var roll := -Input.get_axis("roll_left", "roll_right")
	var thr := Input.get_axis("throttle_down", "throttle_up")
	# AUTO-TRIM emulado: el addon no tiene AoA → al acelerar sube y rula. Si no tocás
	# cabeceo, corrijo hacia velocidad vertical 0 (lo que en el nuestro hace la veleta+trim).
	if absf(pitch) < 0.05:
		pitch = clampf(-0.06 * _ac.linear_velocity.y, -0.5, 0.5)  # auto-trim
	_steer.set_x(pitch)   # elevadores
	_steer.set_z(roll)    # alerones
	if _engine:
		_engine.current_power = clampf(_engine.current_power + thr * 0.5 * delta, 0.0, 1.0)


func _process(delta: float) -> void:
	if _ac == null:
		return
	var fwd := -_ac.global_transform.basis.z
	var desired := _ac.global_position - fwd * 16.0 + Vector3(0, 5.0, 0)
	_cam.global_position = _cam.global_position.lerp(desired, clampf(6.0 * delta, 0.0, 1.0))
	_cam.look_at(_ac.global_position + fwd * 30.0, Vector3.UP)
	if _label:
		var spd_kmh: float = _ac.linear_velocity.length() * 3.6
		var g: float = _ac.local_g_force if "local_g_force" in _ac else 1.0
		_label.text = (
			"BANCO ADDON · Simplified FlightSim (RigidBody)\n"
			+ "ALT %5.0f m   VEL %4.0f km/h   THR %3.0f%%   G %+0.1f   %s\n"
			% [_ac.global_position.y, spd_kmh, _engine.current_power * 100.0, g,
				"PÉRDIDA" if ("is_stalled" in _ac and _ac.is_stalled) else ""]
			+ "[W/S] cabeceo   [A/D] alabeo   [E/Q] acelerador"
		)


func _make_mesh() -> Node3D:
	var m := Node3D.new()
	_box(m, Vector3(0.6, 0.5, 3.6), Vector3(0, 0, 0), Color(0.82, 0.86, 0.80))   # fuselaje (largo en Z)
	_box(m, Vector3(4.2, 0.12, 1.2), Vector3(0, -0.05, 0.1), Color(0.6, 0.68, 0.63))  # alas (ancho en X)
	_box(m, Vector3(1.9, 0.1, 0.7), Vector3(0, 0.05, 1.65), Color(0.6, 0.68, 0.63))   # estabilizador (atrás +Z)
	_box(m, Vector3(0.12, 0.8, 0.7), Vector3(0, 0.4, 1.6), Color(0.55, 0.63, 0.58))   # deriva
	return m


func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.85
	mi.material_override = mat
	parent.add_child(mi)


func _build_camera() -> void:
	_cam = Camera3D.new()
	_cam.fov = 55.0
	_cam.current = true
	_cam.global_position = Vector3(0, 35, 20)
	add_child(_cam)


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	_label = Label.new()
	_label.position = Vector2(20, 16)
	_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.4))
	_label.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0, 1))
	_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_label)


func _build_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky.sky_material = sky_mat
	sky.process_mode = Sky.PROCESS_MODE_REALTIME
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.fog_enabled = true
	env.fog_light_color = Color(0.62, 0.70, 0.76)
	env.fog_density = 0.0016
	env.fog_sky_affect = 0.35
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, 40, 0)
	sun.light_energy = 1.35
	sun.light_color = Color(1.0, 0.96, 0.9)
	sun.shadow_enabled = true
	add_child(sun)
