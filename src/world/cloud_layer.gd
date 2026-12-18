class_name CloudLayer
extends SubViewport
## Un solo campo de estratocúmulos para todos los ángulos de cámara.
## Se integra a baja resolución y se compone con la bruma a resolución de pantalla.

const FIELD := preload("res://assets/textures/estratos.png")
const TILE_M := 6144.
const RANGE_M := 4800.
const THICKNESS_M := 460.
const WIND_MPS := Vector2(12.,-6.)
const ORIGIN_M := Vector2(5408.,3360.)
const MAX_SIZE := Vector2i(512,288)

var material := ShaderMaterial.new()
var base_m := 385.
var offset := Vector2.ZERO
var _meters := 4.
var _view: Viewport

func _ready() -> void:
	_view = get_parent().get_viewport()
	disable_3d = true
	transparent_bg = true
	process_priority = 500 # Después de FlightCamera y de la interpolación.
	var screen := ColorRect.new()
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	material.shader = preload("res://shaders/estratos.gdshader")
	material.set_shader_parameter(&"field", FIELD)
	material.set_shader_parameter(&"tile_m", TILE_M)
	material.set_shader_parameter(&"range_m", RANGE_M)
	material.set_shader_parameter(&"thickness_m", THICKNESS_M)
	screen.material = material
	add_child(screen)
	_resize()
	_view.size_changed.connect(_resize)

func _resize() -> void:
	var extent := Vector2(_view.get_window().size)
	var ratio := minf(1./3., minf(MAX_SIZE.x / maxf(1.,extent.x),MAX_SIZE.y / maxf(1.,extent.y)))
	size = Vector2i((extent * ratio).ceil()).max(Vector2i.ONE)

func update_weather(water: OceanSurface, weather: float, drift: float) -> void:
	_meters = water.meters
	base_m = lerpf(385.,95.,weather)
	offset = ORIGIN_M + Vector2(drift * _meters,0.) - WIND_MPS * water.clock
	material.set_shader_parameter(&"weather",weather)
	# El corte inferior del volumen contiene la luz que llega al agua.
	var shadow := offset + Vector2(.75,-.61) * (base_m / .213)
	water.material.set_shader_parameter(&"cloud_shadow", Vector3(shadow.x,shadow.y,1.) / TILE_M)

func _process(_delta: float) -> void:
	var camera := _view.get_camera_3d()
	if not camera:
		return
	var eye := camera.get_camera_transform()
	var projection := camera.get_camera_projection()
	var origin := eye.origin * _meters + Vector3(offset.x,-base_m,offset.y)
	material.set_shader_parameter(&"eye_m",origin)
	material.set_shader_parameter(&"axes",eye.basis)
	material.set_shader_parameter(&"frustum",Vector2(1./projection.x.x,1./projection.y.y))
