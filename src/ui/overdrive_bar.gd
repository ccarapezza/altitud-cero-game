class_name OverdriveBar
extends Control
## Widget: barra de carga del WAVE SKIMMER OVERDRIVE — la recompensa de volar al ras.
## Se llena mientras vas rasante; al llenarse ENGANCHA (+empuje, +daño) y late.
## Al asomarte se va vaciando: esa es tu ventana de ataque. Lee SOLO `state`.

var state: HudState

const DIM := Color(0.35, 0.55, 0.70, 0.35)
const FILL := Color(0.35, 0.85, 1.00)         ## cargando
const HOT := Color(1.00, 0.75, 0.20)          ## overdrive enganchado
var _pulse := 0.0


func _process(delta: float) -> void:
	_pulse += delta * 6.0
	queue_redraw()


func _draw() -> void:
	if state == null or (state.skim_charge <= 0.001 and not state.overdrive):
		return   # invisible cuando no hay nada que mostrar (no ensucia el HUD)

	var font := get_theme_default_font()
	var w := size.x
	var h := 12.0
	var bar := Rect2(0, size.y - h, w, h)

	draw_rect(bar, DIM)
	var col := FILL
	if state.overdrive:
		col = HOT
		col.a = 0.75 + 0.25 * sin(_pulse)   # late cuando está enganchado
	draw_rect(Rect2(bar.position, Vector2(w * state.skim_charge, h)), col)
	draw_rect(bar, col, false, 1.0)

	if font:
		var txt := "▲ OVERDRIVE" if state.overdrive else "WAVE SKIMMER"
		draw_string(font, Vector2(0, size.y - h - 6), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
