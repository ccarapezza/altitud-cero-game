class_name CockpitFrame
extends Control
## Interior de cabina para las vistas internas de campaña y polígono.
## El A-4 tiene arcos curvos ("bows") que suben desde los costados y convergen arriba en un aro
## central (el canopy hoop), dejando el ventanal frontal en el centro y las ventanillas laterales
## afuera. Se dibuja en 2D (la cámara está buloneada al avión, no hay paralaje). Lee SOLO `state`.

var state: HudState

const PANEL := Color(0.085, 0.095, 0.105)      ## panel de instrumentos (mate)
const FRAME := Color(0.11, 0.12, 0.13)         ## estructura del canopy (verde-negro sucio)
const RIM := Color(0.30, 0.33, 0.32)           ## luz de borde (define la silueta)
const GLARE := Color(0.05, 0.055, 0.06)        ## glareshield (visera antirreflejo)


var _drawn: Array = []


## El marco sólo depende de la vista y del avión. El cambio de tamaño ya lo redibuja el motor.
func _process(_delta: float) -> void:
	var now := [state.in_cockpit, state.aircraft_id] if state else []
	if now != _drawn:
		_drawn = now
		queue_redraw()


func _draw() -> void:
	if state == null or not state.in_cockpit:
		return
	var w := size.x
	var h := size.y
	var pt := h * 0.72   # borde superior del panel
	if state.aircraft_id == &"sue":
		_naval_frame(w,h,pt)
		return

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


## Parabrisas de la cabina angosta y cristal del colimador. Las referencias
## de puntería quedan apagadas en el vuelo de prueba.
func _naval_frame(w: float, h: float, pt: float) -> void:
	var center := w*.5
	var r := minf(h*.64,w*.41)
	var lip := PackedVector2Array([
		Vector2(0,pt+h*.06),Vector2(center-r*.77,pt+.009*h),
		Vector2(center-r*.54,pt-.04*h),Vector2(center+r*.54,pt-.04*h),
		Vector2(center+r*.77,pt+.009*h),Vector2(w,pt+.06*h),
	])
	for side: float in [-1.,1.]:
		var rail := PackedVector2Array()
		for i in 33:
			var t := i/32.
			rail.append(_bez(Vector2(center+side*r,pt+h*.06),Vector2(center+side*r*.88,h*.026),
				Vector2(center+side*r*.27,-h*.025),t))
		draw_polyline(rail,GLARE,h*.040,true)
		draw_polyline(rail,FRAME,h*.028,true)
		draw_polyline(rail,Color("#424540"),h*.011,true)
		for i in range(3,31,5):
			draw_circle(rail[i],.004*h,GLARE,true,-1.,true)
			draw_circle(rail[i],.002*h,RIM,true,-1.,true)
	draw_colored_polygon(PackedVector2Array(Array(lip)+[Vector2(w,h),Vector2(0,h)]),PANEL)
	draw_polyline(lip,GLARE,h*.029,true)
	draw_polyline(lip,Color("#3e4342"),h*.008,true)
	draw_polyline(lip,RIM,1.,true)
	# La lámina de vidrio está asentada en dos guías con un soporte sobre la visera.
	draw_set_transform(Vector2(center,pt),0.,Vector2.ONE*h/1000.)
	var glass := PackedVector2Array([Vector2(-118,-51),Vector2(-128,-284),Vector2(-104,-315),
		Vector2(104,-315),Vector2(128,-284),Vector2(118,-51),Vector2(-118,-51)])
	draw_colored_polygon(glass.slice(0,-1),Color(.16,.43,.4,.095))
	draw_polyline(glass,Color(.1,.22,.2,.62),5.,true)
	draw_polyline(glass,Color(.73,.96,.95,.63),1.7,true)
	draw_colored_polygon(PackedVector2Array([Vector2(-104,-312),Vector2(104,-312),
		Vector2(117,-294),Vector2(-121,-272)]),Color(.72,.91,.89,.07))
	for side: float in [-1.,1.]:
		var a := Vector2(123*side,-212)
		var b := Vector2(117*side,-44)
		draw_line(a,b,GLARE,17.,true)
		draw_line(a,b,FRAME,10.,true)
		draw_line(a,b,RIM,1.6,true)
		for t: float in [.05,.82]:
			draw_circle(a.lerp(b,t),3.5,RIM,true,-1.,true)
	draw_rect(Rect2(-151,-65,302,45),GLARE)
	draw_rect(Rect2(-137,-61,274,29),FRAME)
	draw_rect(Rect2(-99,-58,198,6),Color("#535d58"))
	for x in [-120,120]:
		draw_circle(Vector2(x,-47),7.,PANEL)
		draw_circle(Vector2(x,-47),4.,RIM)
	draw_set_transform(Vector2.ZERO)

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
