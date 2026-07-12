class_name RadarScope
extends Control
## Widget: radar-scope circular, HEADING-UP (siempre mirás "hacia arriba"), con brújula.
## Lee SOLO `state`: los contactos ya vienen en el marco del avión (+Y adelante, +X derecha),
## así que acá no hay nada de mundo ni de rumbos — solo escalar y dibujar.

var state: HudState

## Alcance del scope en unidades de mundo (lo que entra en el radio del círculo).
const RANGE_U := 500.0
const BG := Color(0.03, 0.10, 0.06, 0.55)
const GRID := Color(0.30, 0.85, 0.45, 0.35)
const INK := Color(0.40, 1.00, 0.55)
const BLIP := Color(1.00, 0.45, 0.30)
const BLIP_LOCK := Color(1.00, 0.95, 0.35)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 2.0

	# Fondo + anillos de rango.
	draw_circle(c, r, BG)
	for k in [0.33, 0.66, 1.0]:
		draw_arc(c, r * k, 0.0, TAU, 48, GRID, 1.0)
	# Cruz + cono de proa (hacia arriba = adelante).
	draw_line(c - Vector2(r, 0), c + Vector2(r, 0), GRID, 1.0)
	draw_line(c - Vector2(0, r), c + Vector2(0, r), GRID, 1.0)

	_draw_compass(c, r)

	# Contactos. pos.y = adelante → en pantalla va hacia ARRIBA (Y negativo).
	for ct in state.contacts:
		var p: Vector2 = ct["pos"]
		var d := p.length()
		var scr := c + Vector2(p.x, -p.y) / RANGE_U * r
		var edge := d > RANGE_U
		if edge:
			scr = c + Vector2(p.x, -p.y).normalized() * r     # fuera de alcance: pegado al borde
		var locked: bool = ct["locked"]
		var col := BLIP_LOCK if locked else BLIP
		if edge:
			col.a = 0.45                                       # tenue si está fuera de alcance
		draw_circle(scr, 4.0 if locked else 3.0, col)
		if locked:
			draw_arc(scr, 7.0, 0.0, TAU, 16, BLIP_LOCK, 1.5)   # halo en el blanco enganchado

	# Avión propio, al centro.
	var nose := PackedVector2Array([c + Vector2(0, -6), c + Vector2(-4, 4), c + Vector2(4, 4)])
	draw_colored_polygon(nose, INK)


## Brújula: las marcas cardinales rotan CONTRA el rumbo (scope heading-up).
func _draw_compass(c: Vector2, r: float) -> void:
	var font := get_theme_default_font()
	var fs := 11
	var marks := {0.0: "N", PI * 0.5: "E", PI: "S", PI * 1.5: "O"}
	for ang in marks:
		var a: float = ang - state.heading_rad - PI * 0.5   # -PI/2 → 0 rad apunta arriba
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * (r - 7.0), c + dir * r, INK, 1.5)
		if font:
			var label: String = marks[ang]
			var tp := c + dir * (r - 18.0) - Vector2(4, -4)
			draw_string(font, tp, label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
