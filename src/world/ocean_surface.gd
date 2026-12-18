class_name OceanSurface
extends MeshInstance3D
## Una grilla indexada, densa alrededor del piloto, hasta el horizonte.
## El shader desplaza sus vértices. En CPU sólo se consultan puntos de interés.

const HALF_GRID := 104
const EXTENT_M := 14800.
# Longitud de onda y amplitud en metros, dirección en grados y fase inicial.
# Dos trenes de fondo, mar cruzado y olas cortas levantadas por el viento.
const TRAINS := [
	Vector4(117., .83, -31., 1.75), Vector4(76., .59, -9., 4.51),
	Vector4(48., .46, 48., .73), Vector4(31., .34, -45., 2.11),
	Vector4(20., .24, -17., 5.39), Vector4(14., .17, 23., 1.15),
	Vector4(9.3, .125, -58., 3.12), Vector4(6.7, .095, -24., 5.2),
	Vector4(4.6, .068, 14., 2.36),
]

var material := ShaderMaterial.new()
var clock := 0.
var meters := 4.
var _waves := PackedVector4Array()
var _frequencies := PackedFloat32Array()
var _grids: Array[PlaneMesh] = []

func _ready() -> void:
	for stride: int in [1,2,4]:
		var grid := PlaneMesh.new()
		grid.size = Vector2.ONE * (2 * HALF_GRID)
		grid.subdivide_width = 2 * HALF_GRID / stride - 1
		grid.subdivide_depth = grid.subdivide_width
		_grids.append(grid)
	mesh = _grids[0]
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shader = preload("res://shaders/atlantico.gdshader")
	material.set_shader_parameter(&"waves", preload("res://assets/textures/oleaje.png"))
	material.set_shader_parameter(&"ripples", preload("res://assets/textures/rompiente.png"))
	material.set_shader_parameter(&"clouds", preload("res://assets/textures/cielo.png"))
	material_override = material
	for train: Vector4 in TRAINS:
		var k := TAU / train.x
		var dir := Vector2.from_angle(deg_to_rad(train.z)) * k
		_waves.append(Vector4(dir.x, dir.y, train.y, train.w))
		_frequencies.append(sqrt(9.81 * k))
	reset(meters)

func reset(scale_m: float) -> void:
	meters = scale_m
	clock = 0.
	# El desplazamiento ocurre después del descarte de objetos fuera de cámara.
	var extent := Vector3(EXTENT_M, 5., EXTENT_M) / meters
	custom_aabb = AABB(-extent, 2. * extent)
	material.set_shader_parameter(&"meters", meters)
	advance(0., 0.)

func center_on(p: Vector3) -> void:
	position = Vector3(p.x, 0., p.z)
	var altitude := p.y * meters
	# Las filas pares coinciden en los tres niveles. Al cambiar de malla las
	# filas intermedias ya se plegaron sobre ellas en el shader.
	var lod := smoothstep(100.,220.,altitude) + smoothstep(420.,760.,altitude)
	var selected := _grids[floori(lod)]
	if mesh != selected:
		mesh = selected
	material.set_shader_parameter(&"lod", lod)

func advance(delta: float, weather: float) -> void:
	clock += delta
	# Un solo reloj para los vértices, la espuma, el spray y el buque.
	for i in TRAINS.size():
		var wave := _waves[i]
		var train: Vector4 = TRAINS[i]
		wave.z = train.y * (1. + weather * (.23 if i < 3 else .48))
		wave.w = fmod(train.w - clock * _frequencies[i], TAU)
		_waves[i] = wave
	material.set_shader_parameter(&"trains", _waves)
	material.set_shader_parameter(&"seconds", clock)
	material.set_shader_parameter(&"weather", weather)

## Coordenadas y resultado en metros. La misma cresta asimétrica que en atlantico.gdshader.
## Para el mercante se pueden omitir las ondas más cortas que su casco.
func height_m(point_m: Vector2, bands := TRAINS.size()) -> float:
	var height := 0.
	for wave in bands:
		var w := _waves[wave]
		var s := sin(point_m.x * w.x + point_m.y * w.y + w.w)
		height += w.z * (s + .22 * (s * s - .5))
	return height
