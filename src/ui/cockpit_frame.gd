class_name CockpitFrame
extends Control
## Widget: interior de cabina (solo vista interna) — windscreen tipo A-4 + panel de instrumentos.
## El A-4 tiene arcos curvos ("bows") que suben desde los costados y convergen arriba en un aro
## central (el canopy hoop), dejando el ventanal frontal en el centro y las ventanillas laterales
## afuera. Se dibuja en 2D (la cámara está buloneada al avión, no hay paralaje). Lee SOLO `state`.

var state: HudState

const PANEL := Color(0.085, 0.095, 0.105)      ## panel de instrumentos (mate)
const FRAME := Color(0.11, 0.12, 0.13)         ## estructura del canopy (verde-negro sucio)
const RIM := Color(0.30, 0.33, 0.32)           ## luz de borde (define la silueta)
const GLARE := Color(0.05, 0.055, 0.06)        ## glareshield (visera antirreflejo)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if state == null or not state.in_cockpit:
		return
	var w := size.x
	var h := size.y
	var pt := h * 0.72   # borde superior del panel

	# --- Panel de instrumentos + glareshield (la visera curva sobre el panel).
	var lip := PackedVector2Array([
		Vector2(0, pt + 30.0), Vector2(w * 0.24, pt + 4.0), Vector2(w * 0.5, pt),
		Vector2(w * 0.76, pt + 4.0), Vector2(w, pt + 30.0),
	])
	draw_colored_polygon(PackedVector2Array(Array(lip) + [Vector2(w, h), Vector2(0, h)]), PANEL)
	draw_colored_polygon(PackedVector2Array(Array(lip) + [
		Vector2(w, pt + 52.0), Vector2(w * 0.5, pt + 20.0), Vector2(0, pt + 52.0),
	]), GLARE)
	draw_polyline(lip, RIM, 2.0)

	# --- Windscreen bows (arcos curvos en A): suben de los costados y convergen arriba al centro.
	var thick := w * 0.052
	# Bow izquierdo: bajo-costado izq → sube → converge arriba a la izquierda del centro.
	_draw_bow(Vector2(w * 0.005, pt + 20.0), Vector2(w * 0.02, h * 0.16), Vector2(w * 0.40, -4.0), thick)
	# Bow derecho (espejo).
	_draw_bow(Vector2(w * 0.995, pt + 20.0), Vector2(w * 0.98, h * 0.16), Vector2(w * 0.60, -4.0), thick)
	# Aro central del canopy: cuelga entre las dos puntas (el "hoop" arriba del ventanal frontal).
	_draw_bow(Vector2(w * 0.40, -2.0), Vector2(w * 0.5, h * 0.17), Vector2(w * 0.60, -2.0), thick * 0.95)

	# Montante bajo de las ventanillas laterales (el marco inferior del vidrio, hacia el panel).
	draw_line(Vector2(0, pt + 20.0), Vector2(w * 0.16, pt + 8.0), FRAME, 5.0)
	draw_line(Vector2(w, pt + 20.0), Vector2(w * 0.84, pt + 8.0), FRAME, 5.0)


## Bezier cuadrática.
func _bez(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	return p0.lerp(p1, t).lerp(p1.lerp(p2, t), t)


## Dibuja un arco grueso (band) siguiendo una bezier, como quads por segmento (robusto al triangular).
func _draw_bow(p0: Vector2, p1: Vector2, p2: Vector2, thick: float) -> void:
	var n := 18
	var outer: Array[Vector2] = []
	var inner: Array[Vector2] = []
	for i in range(n + 1):
		var t: float = float(i) / float(n)
		var mid: Vector2 = _bez(p0, p1, p2, t)
		var tan: Vector2 = _bez(p0, p1, p2, clampf(t + 0.02, 0.0, 1.0)) - _bez(p0, p1, p2, clampf(t - 0.02, 0.0, 1.0))
		tan = tan.normalized() if tan.length() > 0.001 else Vector2(0, -1)
		var nrm: Vector2 = Vector2(-tan.y, tan.x) * (thick * 0.5)
		outer.append(mid + nrm)
		inner.append(mid - nrm)
	for i in range(n):
		draw_colored_polygon(PackedVector2Array([outer[i], outer[i + 1], inner[i + 1], inner[i]]), FRAME)
	# Luz de borde en el filo interior (hacia el vidrio) → volumen.
	var rim := PackedVector2Array()
	for v: Vector2 in inner:
		rim.append(v)
	draw_polyline(rim, RIM, 1.5)
