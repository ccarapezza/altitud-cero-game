class_name CockpitGlass
extends Control
## Widget: el GLASS del HUD de combate (solo en vista de cabina). La simbología típica de un jet:
##   · escalera de cabeceo (pitch ladder) que rota con el alabeo
##   · vector velocidad (flight path marker) = hacia dónde vas DE VERDAD
##   · cruz de puntería (boresight) = a dónde apunta el morro
##   · cintas de velocidad (izq), altura (der) y rumbo (arriba)
## Lee SOLO `state`. Las proyecciones 3D→pantalla ya vienen hechas → esto es 2D puro.

var state: HudState

const INK := Color(0.35, 1.00, 0.45, 0.90)     ## verde fosforescente clásico
const DIM := Color(0.35, 1.00, 0.45, 0.45)
const PPD := 11.0                              ## píxeles por grado de cabeceo (escala de la escalera)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if state == null or not state.in_cockpit:
		return
	var c := size * 0.5
	var font := get_theme_default_font()

	_draw_pitch_ladder(c)
	_draw_boresight()
	_draw_fpm()
	_draw_tapes(font)


## Escalera de cabeceo: horizonte + barras cada 5°, todo rotado por el alabeo.
func _draw_pitch_ladder(c: Vector2) -> void:
	var bank := deg_to_rad(state.bank_deg)
	var u := Vector2(0.0, -1.0).rotated(-bank)    # "arriba" del avión en pantalla
	var right := Vector2(u.y, -u.x)               # eje del horizonte

	# Horizonte (0°), largo y con "alas".
	var h_off := -state.pitch_deg * PPD
	var hc := c + u * h_off
	draw_line(hc - right * 260.0, hc - right * 70.0, INK, 2.0)
	draw_line(hc + right * 70.0, hc + right * 260.0, INK, 2.0)

	# Barras cada 5° (llenas arriba, punteadas abajo — convención de HUD).
	var font := get_theme_default_font()
	for deg in range(-45, 50, 5):
		if deg == 0:
			continue
		var pos: Vector2 = c + u * (h_off + float(deg) * PPD)
		if pos.distance_to(c) > 300.0:
			continue
		var half: float = 55.0 if absi(deg) % 10 == 0 else 34.0
		var tick: Vector2 = u * (-8.0 if deg > 0 else 8.0)   # las puntas "apuntan" al horizonte
		if deg > 0:
			draw_line(pos - right * half, pos - right * 18.0, INK, 1.5)
			draw_line(pos + right * 18.0, pos + right * half, INK, 1.5)
		else:
			# Cabeceo negativo: barra segmentada (convención de picada).
			for s: float in [-1.0, 1.0]:
				var a: Vector2 = pos + right * (18.0 * s)
				var b: Vector2 = pos + right * (half * s)
				draw_line(a, a.lerp(b, 0.45), DIM, 1.5)
				draw_line(a.lerp(b, 0.62), b, DIM, 1.5)
		# Puntas hacia el horizonte + número.
		draw_line(pos - right * half, pos - right * half + tick, INK, 1.5)
		draw_line(pos + right * half, pos + right * half + tick, INK, 1.5)
		if font:
			draw_string(font, pos + right * (half + 6.0), str(absi(deg)),
				HORIZONTAL_ALIGNMENT_LEFT, -1, 12, INK)


## Cruz de puntería (boresight): a dónde apunta el MORRO (donde pega el cañón).
func _draw_boresight() -> void:
	if not state.boresight_on_screen:
		return
	var p := state.boresight_screen
	draw_line(p - Vector2(14, 0), p - Vector2(5, 0), INK, 2.0)
	draw_line(p + Vector2(5, 0), p + Vector2(14, 0), INK, 2.0)
	draw_line(p - Vector2(0, 14), p - Vector2(0, 5), INK, 2.0)
	draw_line(p + Vector2(0, 5), p + Vector2(0, 14), INK, 2.0)


## Vector velocidad (flight path marker): el símbolo clave del HUD — hacia dónde vas DE VERDAD
## (no a dónde apuntás). Si está bajo el horizonte, estás descendiendo aunque el morro esté arriba.
func _draw_fpm() -> void:
	if not state.fpm_on_screen:
		return
	var p := state.fpm_screen
	draw_arc(p, 8.0, 0.0, TAU, 20, INK, 2.0)
	draw_line(p + Vector2(8, 0), p + Vector2(20, 0), INK, 2.0)     # ala derecha
	draw_line(p - Vector2(8, 0), p - Vector2(20, 0), INK, 2.0)     # ala izquierda
	draw_line(p - Vector2(0, 8), p - Vector2(0, 17), INK, 2.0)     # deriva


## Cintas: velocidad (izq), altura (der), rumbo (arriba). Estilo caja + número, como un HUD real.
func _draw_tapes(font: Font) -> void:
	if font == null:
		return
	var c := size * 0.5
	# Velocidad (kn) a la izquierda.
	_boxed(font, Vector2(c.x - 300.0, c.y), "%3.0f" % state.speed_kn, "KN")
	# Altura (m) a la derecha.
	_boxed(font, Vector2(c.x + 250.0, c.y), "%4.0f" % state.alt_m, "M")
	# Rumbo arriba, centrado.
	var hdg := fposmod(rad_to_deg(state.heading_rad), 360.0)
	var hb := Rect2(c.x - 34.0, c.y - 250.0, 68.0, 24.0)
	draw_rect(hb, INK, false, 1.5)
	draw_string(font, hb.position + Vector2(10, 18), "%03d" % int(hdg), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	# G y AoA, chiquitos abajo a la izquierda del glass.
	draw_string(font, Vector2(c.x - 300.0, c.y + 110.0), "G %+0.1f" % state.g_load, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
	draw_string(font, Vector2(c.x - 300.0, c.y + 130.0), "AoA %+0.0f" % state.aoa_deg, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)


func _boxed(font: Font, pos: Vector2, value: String, unit: String) -> void:
	var r := Rect2(pos.x - 6.0, pos.y - 14.0, 62.0, 28.0)
	draw_rect(r, INK, false, 1.5)
	draw_string(font, r.position + Vector2(6, 20), value, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, INK)
	draw_string(font, r.position + Vector2(r.size.x + 5, 20), unit, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, DIM)
