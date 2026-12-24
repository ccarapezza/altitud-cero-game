extends RefCounted
## Tarde en Río Gallegos. El portón del decorado da hacia +X. Las luces
## y el ambiente pertenecen a la escena, sin cambios en el mundo de vuelo.

var env: Environment
var sky := ShaderMaterial.new()
var dust := ShaderMaterial.new()
var sun := DirectionalLight3D.new()
const PREPASS := "rendering/driver/depth_prepass/enable"
static var _sets := 0
static var _prior_depth := true

# En frío hay diferencias de profundidad entre los materiales en compilación
# y la pasada previa de Forward+. Una sola pasada opaca evita huecos negros.
# No guardar la preferencia. El visor puede coexistir con la toma en pausa.
static func open() -> void:
	if _sets==0:
		_prior_depth = ProjectSettings.get_setting(PREPASS,true)
		ProjectSettings.set_setting(PREPASS,false)
	_sets += 1

static func close() -> void:
	_sets -= 1
	if _sets==0:
		ProjectSettings.set_setting(PREPASS,_prior_depth)

func environment_for(camera: Camera3D) -> void:
	var world := camera.get_world_3d().environment
	env = world.duplicate() as Environment if world else Environment.new()
	camera.far = 260.
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#8eafd8")
	env.ambient_light_energy = .235
	sky.shader = preload("res://shaders/cielo_hangar.gdshader")
	sky.set_shader_parameter(&"clouds",preload("res://assets/textures/cielo.png"))
	env.sky = Sky.new()
	env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.03
	env.tonemap_white = 6.0
	env.ssao_enabled = false
	env.fog_density = .0011
	env.fog_light_color = Color("#7b9eb6")
	env.fog_sun_scatter = .085
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = .0068
	env.volumetric_fog_albedo = Color("#cbd7dd")
	env.volumetric_fog_length = 45.
	env.volumetric_fog_sky_affect = .08
	env.volumetric_fog_ambient_inject = .15
	env.volumetric_fog_anisotropy = .34
	# Los contraplanos saltan al otro lado de la mesa en un solo cuadro.
	env.volumetric_fog_temporal_reprojection_enabled = false
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
	env.glow_intensity = .37
	env.glow_strength = .88
	env.glow_hdr_threshold = 1.22
	env.glow_hdr_scale = 1.67
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.095
	env.adjustment_saturation = .94
	camera.environment = env

static func spot(root: Node3D, start: Vector3, target: Vector3, tint: Color,
		power: float, reach: float, angle: float, scatter := 0.) -> SpotLight3D:
	var light := SpotLight3D.new()
	light.light_color = tint
	light.light_energy = power
	light.light_volumetric_fog_energy = scatter
	light.spot_range = reach
	light.spot_angle = angle
	light.spot_angle_attenuation = 1.66
	light.spot_attenuation = 1.1
	root.add_child(light)
	light.look_at_from_position(start,target,Vector3.BACK if start.x==target.x and start.z==target.z else Vector3.UP)
	return light

static func shadow(light: SpotLight3D, softness: float) -> void:
	light.shadow_enabled = true
	light.shadow_bias = .024
	light.shadow_normal_bias = .76
	light.shadow_blur = softness
	light.shadow_opacity = .79

func rig(stage: Node3D, table: Node3D) -> void:
	sun.rotation_degrees = Vector3(-16.,62.5,0.)
	sun.light_energy = 2.45
	sun.light_color = Color("#ffce95")
	sun.light_volumetric_fog_energy = 2.39
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 48.
	sun.directional_shadow_split_1 = .107
	sun.directional_shadow_split_2 = .324
	sun.directional_shadow_split_3 = .62
	sun.directional_shadow_blend_splits = true
	sun.shadow_bias = .024
	sun.shadow_normal_bias = .93
	sun.shadow_blur = 1.7
	stage.add_child(sun)
	_motes(stage)
	# Luz fría de las banderolas del taller y del cielo a través del portón.
	for x: float in [-12.,-2.,7.]:
		spot(stage,Vector3(x,6.93,-14.89),Vector3(x,1.,-6.3),Color("#97c8f2"),5.4,16.,41.,.83)
		spot(stage,Vector3(x,6.93,14.89),Vector3(x-1.,1.4,5.7),Color("#a6cbf5"),4.7,15.,39.,.42)
	spot(stage,Vector3(12.1,5.51,1.2),Vector3(-2.,1.3,0.),Color("#9bcdf5"),3.49,27.,45.,.31)
	# Luminarias sobre los bancos de trabajo y las taquillas.
	for bench in [Vector3(5.35,2.2,13.94),Vector3(-3.44,2.2,14.54),Vector3(2.93,2.2,-14.05)]:
		spot(stage,bench,bench+Vector3.DOWN,Color("#d8f5fa"),1.91,3.94,64.,.21)
	spot(stage,Vector3(8.6,4.98,12.9),Vector3(7.45,1.62,14.85),Color("#f8c992"),3.2,6.,48.,.41)
	spot(stage,Vector3(2.4,4.97,12.9),Vector3(1.56,1.56,14.85),Color("#ffd395"),2.8,6.,48.,.41)
	# Luz de trabajo bajo el fuselaje. Se mantiene al volver sin bombas.
	spot(stage,Vector3(1.19,.19,-1.4),Vector3(-.3,1.,0.),Color("#ffd49b"),1.75,3.4,48.)
	spot(stage,Vector3(1.44,.31,1.56),Vector3(-.37,.89,0.),Color("#c4e2f8"),1.73,3.83,51.)
	# Recorte de las figuras a contraluz y rebote frío desde el pasillo.
	spot(stage,Vector3(1.61,4.05,10.43),Vector3(6.57,1.57,7.47),Color("#c1e1fa"),5.57,8.75,33.,.13)
	spot(stage,Vector3(6.28,2.,5.51),Vector3(5.74,1.54,7.52),Color("#ffead0"),1.4,3.81,19.)
	spot(stage,Vector3(4.74,4.02,11.07),Vector3(2.45,1.,7.55),Color("#ffecd2"),3.32,7.61,36.)
	spot(stage,Vector3(-3.46,4.44,3.83),Vector3(-4.92,1.,4.1),Color("#fece8b"),3.28,6.81,33.,.25)
	# Rebotes sobre los tres intérpretes. Se mueven con la mesa en el visor.
	shadow(spot(table,Vector3(5.31,3.1,5.12),Vector3(6.35,1.34,7.58),Color("#ffdfbb"),1.84,5.25,40.),2.7)
	shadow(spot(table,Vector3(7.51,2.55,7.18),Vector3(6.19,1.46,4.75),Color("#ffebcb"),1.2,4.55,36.),2.46)
	spot(table,Vector3(4.05,2.26,6.95),Vector3(6.42,1.48,5.26),Color("#86b9e5"),2.55,4.83,50.)
	shadow(spot(table,Vector3(5.4,1.667,5.763),Vector3(5.65,1.06,5.9),Color("#ffc178"),1.47,1.88,65.,.19),2.)
	var diffuse := OmniLight3D.new()
	diffuse.position = Vector3(6.37,1.29,6.39)
	diffuse.light_color = Color("#ffdfa9")
	diffuse.light_energy = .32
	diffuse.light_volumetric_fog_energy = 0.
	diffuse.omni_range = 2.1
	diffuse.omni_attenuation = 1.6
	diffuse.light_specular = .22
	table.add_child(diffuse)

func _motes(stage: Node3D) -> void:
	var random := RandomNumberGenerator.new()
	random.seed = 19820501
	var points := MultiMesh.new()
	points.transform_format = MultiMesh.TRANSFORM_3D
	points.instance_count = 1600
	points.mesh = QuadMesh.new()
	for i in points.instance_count:
		var center := Vector3(random.randf_range(-5.,11.8),random.randf_range(.1,4.95),random.randf_range(-3.,9.8))
		points.set_instance_transform(i,Transform3D(Basis.IDENTITY,center))
	var motes := MultiMeshInstance3D.new()
	motes.multimesh = points
	dust.shader = preload("res://shaders/polvo_hangar.gdshader")
	motes.material_override = dust
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(motes)

func change(cue: StringName, glass: ShaderMaterial) -> void:
	var dusk := cue==&"anochecer"
	if not dusk and cue!=&"manana":
		return
	sun.rotation_degrees = Vector3(-6.,61.,0.) if dusk else Vector3(-26.,108.,0.)
	sun.light_color = Color("#fead72") if dusk else Color("#fff4db")
	sun.light_energy = .26 if dusk else 1.31
	env.ambient_light_energy = .16 if dusk else .38
	env.ambient_light_color = Color("#7892c5") if dusk else Color("#a9c4db")
	env.fog_light_color = Color("#65749b") if dusk else Color("#8ca5be")
	env.volumetric_fog_density = .005 if dusk else .009
	env.adjustment_saturation = .81 if dusk else .74
	sky.set_shader_parameter(&"luz",Vector3(.062,.086,.17) if dusk else Vector3(.79,.92,1.02))
	glass.set_shader_parameter(&"claridad",.135 if dusk else 1.1)
