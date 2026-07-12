class_name WeaponPanel
extends Control
## Widget: stock de armamento como pips (bombas / Exocet) + estado de lock.
## Lee SOLO `state`.

var state: HudState

const INK := Color(0.40, 1.00, 0.55)
const DIM := Color(0.40, 1.00, 0.55, 0.22)   ## pip gastado
const LOCK_COL := Color(1.00, 0.95, 0.35)
const BOMB_COL := Color(0.75, 0.80, 0.85)
const EXO_COL := Color(0.55, 0.95, 1.00)

const MAX_PIPS := 8   ## tope de pips dibujados por arma (si la carga crece, no desborda)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var font := get_theme_default_font()
	var y := 6.0

	# LOCK
	if font:
		var lock_txt := "LOCK  %.0f m" % state.lock_dist_m if state.lock_valid else "LOCK  —"
		draw_string(font, Vector2(0, y + 10), lock_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			LOCK_COL if state.lock_valid else DIM)
	y += 24.0

	y = _draw_row(font, y, "BOMBA", state.bombs, BOMB_COL)
	y = _draw_row(font, y, "EXOCET", state.exocets, EXO_COL)


## Una fila: etiqueta + pips. Devuelve la Y siguiente.
func _draw_row(font: Font, y: float, label: String, n: int, col: Color) -> float:
	if font:
		draw_string(font, Vector2(0, y + 10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)
	var x := 62.0
	for i in range(mini(maxi(n, 0), MAX_PIPS)):
		# Pip = cuerpito alargado (silueta de bomba/misil).
		draw_rect(Rect2(x, y + 2, 14, 7), col)
		x += 18.0
	if n <= 0 and font:
		draw_string(font, Vector2(x, y + 10), "vacío", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
	return y + 20.0
