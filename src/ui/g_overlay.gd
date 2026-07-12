class_name GOverlay
extends Control
## Widget: efectos de pantalla completa — velo de G (greyout→blackout), tinte rojo (G−)
## y flash rojo al recibir daño. Lee SOLO `state`.

var state: HudState

var _veil: ColorRect
var _dmg: ColorRect


func _ready() -> void:
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/vignette.gdshader")
	_veil.material = mat
	add_child(_veil)

	_dmg = ColorRect.new()
	_dmg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg.color = Color(1, 0, 0, 0)
	add_child(_dmg)


func _process(_delta: float) -> void:
	if state == null:
		return
	var mat := _veil.material as ShaderMaterial
	mat.set_shader_parameter("veil", state.blackout)
	mat.set_shader_parameter("redout", state.redout)
	_dmg.color.a = state.hit_flash * 0.4
