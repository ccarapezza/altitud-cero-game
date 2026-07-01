class_name ArtificialHorizon
extends Control
## Horizonte artificial (ADI) estilo instrumento redondo: cielo/tierra con línea de horizonte
## que se inclina con el banco y se desplaza con el cabeceo, escalera de pitch, escala de banco
## arriba y avioncito fijo en el centro. Lee pitch/bank del Aircraft.

var aircraft: Aircraft

const SKY := Color(0.24, 0.55, 0.88)
const GROUND := Color(0.43, 0.28, 0.13)
const LINE := Color(1, 1, 1)
const PLANE := Color(1.0, 0.85, 0.1)
const BEZEL := Color(0.07, 0.07, 0.08)


func _process(_delta: float) -> void:
	if aircraft:
		queue_redraw()


func _draw() -> void:
	if aircraft == null:
		return
	var pitch := aircraft.pitch_deg()
	var bank := deg_to_rad(aircraft.bank_deg())
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.5 - 3.0
	var ppd := r / 45.0                      # px por grado (≈45° del centro al borde)
	var u := Vector2(0.0, -1.0).rotated(-bank)   # "arriba" del cielo en pantalla (inclinado por el banco)
	var hd := Vector2(u.y, -u.x)             # dirección del horizonte (perpendicular a u)
	var h_off := -pitch * ppd                # desplazamiento del horizonte a lo largo de u

	# Cielo y tierra: parto el polígono del círculo por la línea de horizonte.
	var n := 56
	var sky: PackedVector2Array = []
	var gnd: PackedVector2Array = []
	var prev_p := Vector2.ZERO
	var prev_d := 0.0
	var prev_sky := false
	for i in range(n + 1):
		var a := TAU * float(i) / float(n)
		var p := c + Vector2(cos(a), sin(a)) * r
		var d := (p - c).dot(u) - h_off      # >0 = cielo
		var is_sky := d > 0.0
		if i > 0 and is_sky != prev_sky:
			var t := prev_d / (prev_d - d)
			var cross := prev_p.lerp(p, t)
			sky.append(cross)
			gnd.append(cross)
		if is_sky:
			sky.append(p)
		else:
			gnd.append(p)
		prev_p = p
		prev_d = d
		prev_sky = is_sky
	if sky.size() >= 3:
		draw_colored_polygon(sky, SKY)
	if gnd.size() >= 3:
		draw_colored_polygon(gnd, GROUND)

	# Línea de horizonte recortada al círculo (intersección recta–círculo).
	var hc := c + u * h_off                   # punto del horizonte sobre el eje u
	var dc := hc - c
	var disc := dc.dot(hd) * dc.dot(hd) - (dc.dot(dc) - r * r)
	if disc > 0.0:
		var sq := sqrt(disc)
		var b := -dc.dot(hd)
		draw_line(hc + hd * (b - sq), hc + hd * (b + sq), LINE, 2.0)

	# Escalera de cabeceo (cada 10°).
	for deg in [-30, -20, -10, 10, 20, 30]:
		var pos := c + u * (float(deg) - pitch) * -ppd
		if (pos - c).length() > r - 6.0:
			continue
		var half := 16.0 if absf(deg) >= 20 else 11.0
		draw_line(pos - hd * half, pos + hd * half, LINE, 1.5)
		draw_string(get_theme_default_font(), pos + hd * (half + 3.0) + Vector2(0, 4),
			str(absi(deg)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, LINE)

	# Avioncito fijo (alas + punto).
	draw_line(c + Vector2(-30, 0), c + Vector2(-9, 0), PLANE, 3.0)
	draw_line(c + Vector2(9, 0), c + Vector2(30, 0), PLANE, 3.0)
	draw_line(c + Vector2(-9, 0), c + Vector2(-9, 6), PLANE, 3.0)
	draw_line(c + Vector2(9, 0), c + Vector2(9, 6), PLANE, 3.0)
	draw_circle(c, 2.5, PLANE)

	# Escala de banco: arcos/ticks arriba + puntero (triángulo) que rota con el banco.
	for tick_deg in [-60, -45, -30, -20, -10, 0, 10, 20, 30, 45, 60]:
		var ang := -PI * 0.5 + deg_to_rad(float(tick_deg))   # 0 banco = arriba
		var dir := Vector2(cos(ang), sin(ang))
		var long := absi(tick_deg) % 30 == 0
		draw_line(c + dir * r, c + dir * (r - (9.0 if long else 5.0)), LINE, 1.5)
	var pang := -PI * 0.5 + bank
	var pd := Vector2(cos(pang), sin(pang))
	var pp := c + pd * (r - 10.0)
	var perp := Vector2(-pd.y, pd.x)
	draw_colored_polygon(PackedVector2Array([pp, pp - pd * 9.0 + perp * 5.0, pp - pd * 9.0 - perp * 5.0]), PLANE)

	# Bisel.
	draw_arc(c, r, 0.0, TAU, 72, BEZEL, 5.0, true)
	draw_arc(c, r + 2.5, 0.0, TAU, 72, Color(0.0, 0.0, 0.0, 0.6), 3.0, true)
