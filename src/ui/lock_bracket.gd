class_name LockBracket
extends Control
## Widget: brackets (esquinas) sobre el blanco enganchado + distancia.
## Lee SOLO `state`. La proyección 3D→pantalla ya la hizo `hud.gd` (`lock_screen`), así que
## este widget es 2D puro: no conoce la cámara ni el mundo.

var state: HudState

const COL := Color(1.00, 0.95, 0.35)
const SIZE_NEAR := 70.0     ## medio-lado del bracket cuando el blanco está cerca
const SIZE_FAR := 22.0      ## …y cuando está lejos
const FAR_M := 4000.0       ## distancia (m) a la que el bracket llega a su tamaño chico
var _pulse := 0.0


func _process(delta: float) -> void:
	_pulse += delta * 4.0
	queue_redraw()


func _draw() -> void:
	if state == null or not state.lock_valid or not state.lock_on_screen:
		return
	var p := state.lock_screen
	# El bracket se achica con la distancia (da sensación de profundidad).
	var t := clampf(state.lock_dist_m / FAR_M, 0.0, 1.0)
	var h := lerpf(SIZE_NEAR, SIZE_FAR, t)
	var arm := h * 0.35                      # largo de cada "esquina"
	var col := COL
	col.a = 0.65 + 0.35 * sin(_pulse) * 0.5  # latido sutil

	# 4 esquinas.
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var corner := p + Vector2(sx * h, sy * h)
			draw_line(corner, corner - Vector2(sx * arm, 0), col, 2.0)
			draw_line(corner, corner - Vector2(0, sy * arm), col, 2.0)

	# Distancia al blanco, debajo del bracket.
	var font := get_theme_default_font()
	if font:
		var txt := "%.0f m" % state.lock_dist_m
		draw_string(font, p + Vector2(-h, h + 18.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
