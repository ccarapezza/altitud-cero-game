class_name SouthAtlantic
extends Node3D
## Entorno persistente entre portada y vuelo. El agua sigue a la cámara,
## pero las coordenadas del oleaje siguen siendo absolutas.

signal impact_finished

var impact: WaterImpact
var water := OceanSurface.new()
var cloud_layer := CloudLayer.new()
var spray := SeaSpray.new()
var clearance_m := 0.
var surface_rush := 0.
var spindrift := 0.
var mist := ShaderMaterial.new()
var sky_environment := Environment.new()
var daylight := DirectionalLight3D.new()
var cover_camera := Camera3D.new()
var showcase: Node3D
var _preview: Airframe
var _fittings: PackedScene
var coast := Node3D.new()
var age := 0.0
var reduce_motion := false:
	set(value):
		if reduce_motion != value and spray.is_inside_tree():
			spray.clear(water.position)
		reduce_motion = value
var _weather := 0.
var _reset := -1
var _aircraft_id := 0

func _ready() -> void:
	var we := WorldEnvironment.new()
	var env := sky_environment
	var sky := Sky.new()
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://shaders/austral.gdshader")
	clouds.set_shader_parameter(&"clouds", preload("res://assets/textures/cielo.png"))
	sky.sky_material = clouds
	sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c0d4ea")
	env.ambient_light_energy = .74
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.fog_enabled = true
	env.fog_density = .00048
	env.fog_light_color = Color("#9faeb6")
	env.fog_sky_affect = .0
	we.environment = env
	add_child(we)
	daylight.rotation_degrees = Vector3(-42, -60, 0)
	daylight.light_energy = 1.65
	daylight.light_color = Color("#ffe0b5")
	daylight.shadow_enabled = true
	daylight.directional_shadow_max_distance = 70
	add_child(daylight)
	add_child(water)
	add_child(cloud_layer)
	water.material.set_shader_parameter(&"cloud_field", CloudLayer.FIELD)
	add_child(spray)
	# Capa de profundidad compartida por portada, formación y polígono.
	var veil := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2,2)
	veil.mesh = quad
	veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	veil.extra_cull_margin = 10000.0
	mist.shader = preload("res://shaders/bruma.gdshader")
	mist.set_shader_parameter(&"banks",preload("res://assets/textures/oleaje.png"))
	mist.set_shader_parameter(&"clouds",cloud_layer.get_texture())
	mist.set_shader_parameter(&"cloud_range_m",CloudLayer.RANGE_M)
	mist.render_priority = -2
	veil.material_override = mist
	water.add_child(veil)
	add_child(coast)
	for anchor: Vector3 in [Vector3(1810,0,680),Vector3(3540,0,970),Vector3(4620,0,-840)]:
		var island := preload("res://assets/models/costa.glb").instantiate() as Node3D
		island.position = anchor
		island.scale = Vector3.ONE*.47
		island.rotation.y = .22 if anchor.z > 0 else PI-.2
		coast.add_child(island)
	cover_camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cover_camera.fov = 40.0
	cover_camera.far = 5000
	add_child(cover_camera)

func set_airframe(profile: Airframe, kit: WeaponLoadout = null) -> void:
	var fittings := kit.fittings if kit else null
	if _preview == profile and _fittings == fittings:
		return
	_preview = profile
	_fittings = fittings
	water.reset(profile.flight.meters_per_unit)
	if showcase:
		showcase.hide()
		showcase.queue_free()
	showcase = profile.exterior.instantiate() as Node3D
	if fittings:
		kit.install(showcase)
	showcase.scale = Vector3.ONE / profile.flight.meters_per_unit
	showcase.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(showcase)
	cover()

func cover() -> void:
	_reset = -1
	spray.clear(Vector3.ZERO)
	surface_rush = 0.
	spindrift = 0.
	showcase.show()
	coast.hide()
	squall(0)
	cover_camera.make_current()
	water.material.set_shader_parameter(&"ship_position",Vector2(-8000,0))
	_process(0.0)

func begin_impact(player: Aircraft, view: FlightCamera) -> void:
	player.hide()
	view.hide()
	spray.clear(player.position)
	surface_rush = 0.
	spindrift = 0.
	impact = WaterImpact.new()
	add_child(impact)
	impact.begin(player,reduce_motion)

func finish_impact() -> void:
	if not impact:
		return
	water.material.set_shader_parameter(&"impact_seconds",-1.)
	remove_child(impact)
	impact.queue_free()
	impact = null
	impact_finished.emit()

func _process(delta: float) -> void:
	if impact:
		var elapsed := impact.seconds
		impact.advance(delta)
		# Mantener olas, espuma y restos en el mismo tiempo local de la toma.
		_follow(Transform3D(impact.heading,impact.position),impact.seconds-elapsed,0.)
		water.material.set_shader_parameter(&"impact_seconds",impact.seconds)
		if impact.age >= WaterImpact.DURATION:
			finish_impact()
		return
	if not showcase or not showcase.visible:
		return
	if showcase is JetExterior:
		showcase.reduce_motion = reduce_motion
	if not reduce_motion:
		age += delta
	var t := age * .3
	showcase.position = Vector3(0,16+.07*sin(t*1.7),0)
	showcase.rotation = Vector3(.21 + .09*cos(t), .05*sin(t), .037)
	var ratio := get_viewport().get_visible_rect().size.aspect()
	var zoom := maxf(.92,1.77 / ratio)
	cover_camera.position = Vector3(-3.18-.25*sin(t),0.0,3.14+.43*cos(t))*zoom + Vector3(0,16.69,0)
	cover_camera.look_at(Vector3(-.84,16.16,-.72))
	_follow(showcase.global_transform, 0. if reduce_motion else delta, age*16.)

func squall(weight: float) -> void:
	sky_environment.fog_density = lerpf(.00048,.0019,weight)
	daylight.light_energy = lerpf(1.65,.74,weight)
	_weather = weight
	mist.set_shader_parameter(&"weather",weight)

func track(player: Aircraft, delta: float) -> void:
	var pose := player.view_transform()
	if player.jet.reset_count != _reset or _aircraft_id != player.get_instance_id():
		_aircraft_id = player.get_instance_id()
		_reset = player.jet.reset_count
		water.reset(player.tuning.meters_per_unit)
		spray.clear(pose.origin)
	_follow(pose, delta, 0.)
	var point := pose.origin * water.meters
	clearance_m = point.y - water.height_m(Vector2(point.x,point.z))
	var speed_mps := Vector2(player.velocity.x,player.velocity.z).length() * water.meters
	var pressure := smoothstep(60.,195.,speed_mps)
	if player.landing and player.landing.strip.land(point):
		pressure = 0.
	surface_rush = pressure * (1. - smoothstep(5.,52.,clearance_m))
	spindrift = pressure * SeaSpray.intensity(clearance_m)
	if not reduce_motion:
		spray.trail(water, pose, delta, pressure)

func _follow(pose: Transform3D, delta: float, drift: float) -> void:
	water.advance(delta, _weather)
	var p := pose.origin
	var f := pose.basis.x
	water.center_on(p)
	cloud_layer.update_weather(water, _weather, drift)
	# Al mirar desde arriba la capa baja cae fuera del cono de 4,8 km.
	# Estirar el alcance, manteniendo el mismo presupuesto de muestras.
	var upper := smoothstep(780.,2420.,p.y*water.meters)
	var reach := lerpf(CloudLayer.RANGE_M,25800.,upper)
	cloud_layer.material.set_shader_parameter(&"range_m",reach)
	cloud_layer.material.set_shader_parameter(&"upper",upper)
	mist.set_shader_parameter(&"cloud_range_m",reach)
	mist.set_shader_parameter(&"upper",upper)
	mist.set_shader_parameter(&"meters", water.meters)
	var sea := water.material
	sea.set_shader_parameter(&"drift",drift)
	mist.set_shader_parameter(&"drift",drift)
	sea.set_shader_parameter(&"aircraft_position",p)
	sea.set_shader_parameter(&"aircraft_forward",Vector2(f.x,f.z).normalized())
