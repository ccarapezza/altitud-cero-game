class_name TelemetryView
extends Control
## Gráficos de telemetría (F2): una tira por canal con los últimos segundos de vuelo.
## Un solo nodo y un solo `_draw` para todo, redibujado a 30 Hz (no por frame): que mirar no cueste fps.

const ROW_H := 64.0
const PAD := 6.0
const HEAD_H := 18.0        ## renglón del rótulo y el valor, arriba de cada curva
const REDRAW_HZ := 30.0

var telemetry: Telemetry
var _font: Font
var _pts := PackedVector2Array()
var _next_ms := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = ThemeDB.fallback_font
	custom_minimum_size = Vector2(300.0, ROW_H * float(telemetry.channels.size()) + PAD)


func _process(_delta: float) -> void:
	if not visible:
		return
	var now := Time.get_ticks_msec()
	if now >= _next_ms:
		_next_ms = now + int(1000.0 / REDRAW_HZ)
		queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), DebugTheme.BG)
	var y := PAD * 0.5
	for c: Telemetry.Channel in telemetry.channels:
		_draw_channel(c, Rect2(PAD, y, size.x - PAD * 2.0, ROW_H - 4.0))
		y += ROW_H


func _draw_channel(c: Telemetry.Channel, row: Rect2) -> void:
	var r := Rect2(row.position.x, row.position.y + HEAD_H, row.size.x, row.size.y - HEAD_H)   # área de la curva
	var n := telemetry.count
	var cap := telemetry.capacity
	var first := telemetry.oldest()
	# Escala: fija si el canal la declara; si no, lo que haya en la ventana (con un mínimo para que no "respire").
	var lo := c.lo
	var hi := c.hi
	if is_equal_approx(lo, hi):
		lo = INF
		hi = -INF
		for i: int in range(n):
			var k := (first + i) % cap
			lo = minf(lo, c.mins[k])
			hi = maxf(hi, c.maxs[k])
		if n == 0:
			lo = c.last
			hi = c.last
		var span := maxf(hi - lo, maxf(absf(hi), absf(lo)) * 0.05 + 0.5)
		var mid := (hi + lo) * 0.5
		lo = mid - span * 0.6
		hi = mid + span * 0.6
	draw_rect(r, Color(1, 1, 1, 0.04))
	if lo < 0.0 and hi > 0.0:   # línea de cero
		var zy := r.position.y + r.size.y * (1.0 - (0.0 - lo) / (hi - lo))
		draw_line(Vector2(r.position.x, zy), Vector2(r.end.x, zy), Color(1, 1, 1, 0.14))
	# Curva: dos puntos por tramo (su mínimo y su máximo, en el orden en que va la tendencia).
	if n > 1:
		_pts.resize(n * 2)
		var k_y := r.size.y / (hi - lo)
		var k_x := r.size.x / float(cap - 1)
		var x0 := r.end.x - float(n - 1) * k_x     # lo más nuevo, pegado al borde derecho
		var prev_mid := 0.0
		for i: int in range(n):
			var k := (first + i) % cap
			var a := clampf(c.mins[k], lo, hi)
			var b := clampf(c.maxs[k], lo, hi)
			var m := (a + b) * 0.5
			if m < prev_mid:
				var t := a
				a = b
				b = t
			prev_mid = m
			var x := x0 + float(i) * k_x
			_pts[i * 2] = Vector2(x, r.end.y - (a - lo) * k_y)
			_pts[i * 2 + 1] = Vector2(x, r.end.y - (b - lo) * k_y)
		draw_polyline(_pts, c.color, 1.5, true)
	# Rótulos: nombre, valor actual y escala.
	draw_string(_font, row.position + Vector2(2, 13), c.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DebugTheme.DIM)
	var txt := ("%." + str(c.decimals) + "f %s") % [c.last, c.unit]
	draw_string(_font, row.position + Vector2(0, 14), txt, HORIZONTAL_ALIGNMENT_RIGHT, row.size.x - 2.0, 14, c.color)
	var dim := Color(1, 1, 1, 0.38)
	draw_string(_font, Vector2(r.position.x + 3, r.end.y - 3), String.num(lo, c.decimals), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, dim)
	draw_string(_font, Vector2(r.position.x + 3, r.position.y + 11), String.num(hi, c.decimals), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, dim)
