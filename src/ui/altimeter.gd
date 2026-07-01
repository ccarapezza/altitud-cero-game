class_name Altimeter
extends Control
## Altímetro redondo estilo instrumento: dial 0-9 (cada marca = 100 m, vuelta = 1000 m),
## aguja que gira con la altitud + ventanilla digital con los metros. Lee altitude_m() del Aircraft.

var aircraft: Aircraft

const FACE := Color(0.06, 0.07, 0.08)
const TICK := Color(0.9, 0.92, 0.95)
const NEEDLE := Color(1.0, 0.95, 0.9)
const BEZEL := Color(0.02, 0.02, 0.03)
const DIGI := Color(0.45, 1.0, 0.55)


func _process(_delta: float) -> void:
	if aircraft:
		queue_redraw()


func _draw() -> void:
	if aircraft == null:
		return
	var alt := aircraft.altitude_m()
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 3.0
	var font := get_theme_default_font()

	draw_circle(c, r, FACE)

	# Marcas: 10 mayores (con número 0-9) + 5 menores entre cada una.
	for i in range(50):
		var ang := -PI * 0.5 + TAU * float(i) / 50.0
		var dir := Vector2(cos(ang), sin(ang))
		var major := i % 5 == 0
		var ln := 10.0 if major else 5.0
		draw_line(c + dir * (r - 3.0), c + dir * (r - 3.0 - ln), TICK, 2.0 if major else 1.0)
		if major:
			var num := str(i / 5)
			var np := c + dir * (r - 22.0)
			draw_string(font, np - Vector2(5, -6), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, TICK)

	# Ventanilla digital (metros) abajo del centro.
	var box := Rect2(c.x - 34, c.y + 12, 68, 22)
	draw_rect(box, Color(0, 0, 0, 0.8))
	draw_rect(box, Color(0.3, 0.3, 0.3), false, 1.0)
	draw_string(font, Vector2(box.position.x + 4, box.position.y + 16),
		"%5d m" % int(round(alt)), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DIGI)

	# Aguja: 1 vuelta = 1000 m (apunta a las centenas).
	var frac: float = fmod(alt, 1000.0) / 1000.0
	var nang := -PI * 0.5 + frac * TAU
	var nd := Vector2(cos(nang), sin(nang))
	var perp := Vector2(-nd.y, nd.x)
	draw_colored_polygon(PackedVector2Array([
		c + nd * (r - 12.0), c + perp * 4.0, c - nd * 12.0, c - perp * 4.0]), NEEDLE)
	draw_circle(c, 5.0, Color(0.2, 0.2, 0.2))
	draw_circle(c, 3.0, NEEDLE)

	# Etiqueta + bisel.
	draw_string(font, c + Vector2(-16, -r * 0.42), "ALT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.7, 0.7, 0.75))
	draw_arc(c, r, 0.0, TAU, 72, BEZEL, 5.0, true)
