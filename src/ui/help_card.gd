class_name HelpCard
extends Control
## Widget: tarjeta de ayuda ([H]). Qué hay que hacer en el escenario de prueba, paso a paso, y todos los
## mandos (teclado y joystick). Lee SOLO `state` (`help_open`). El juego sigue corriendo debajo.

var state: HudState

const W := 860.0
const H := 560.0
const BG := Color(0.02, 0.05, 0.08, 0.90)
const EDGE := Color(0.40, 1.00, 0.55, 0.55)
const INK := Color(0.85, 0.92, 1.0)
const DIM := Color(0.85, 0.92, 1.0, 0.6)
const ACCENT := Color(1.0, 0.86, 0.35)
const GREEN := Color(0.40, 1.00, 0.55)

## Los tres pasos: título + renglones.
const STEPS: Array[Array] = [
	["1 · INGRESO", "Arrancás a 1000 m, lejos. Volá derecho hacia el rombo amarillo: marca el blanco.",
		"Para virar, incliná y tirá. Para un rulo, mantené la palanca atrás. Para un tonel, al costado."],
	["2 · PICADA", "Cuando la guía lo pida, bajá el morro para acercarte al mar.",
		"Con asistencia soltá al ver el aviso. En manual, levantá el morro a tiempo."],
	["3 · RASANTE", "Por debajo de 40 m sólo te detectan de muy cerca, y cargás el OVERDRIVE",
		"(más empuje y más daño). Volar bajo gasta más combustible.",
		"EMCON apaga tu firma. Enganchá un buque y lanzá el Exocet;",
		"sin Exocet, pasá por encima y soltá bombas."],
]
## Mandos: acción · teclado · joystick.
const KEYS: Array[Array] = [
	["Cabeceo", "W morro abajo · S morro arriba", "stick izquierdo"],
	["Alabeo / viraje", "A · D", "stick izquierdo"],
	["Acelerador", "E más · Q menos", "RT · LT"],
	["Cañón", "Espacio", "A"],
	["Bomba", "B", "B"],
	["Lock", "Tab", "LB"],
	["Exocet", "R", "RB"],
	["EMCON", "F", "X"],
	["Cámara", "C", "Y"],
	["Reiniciar intento", "Enter", "Start"],
	["Ayuda", "H", "Back"],
]

var _was_open := false


func _process(_delta: float) -> void:
	if state == null:
		return
	if state.help_open != _was_open:   # sólo se redibuja al abrir o cerrar
		_was_open = state.help_open
		queue_redraw()


func _draw() -> void:
	if state == null or not state.help_open:
		return
	var font := get_theme_default_font()
	if font == null:
		return
	var o := Vector2((size.x - W) * 0.5, (size.y - H) * 0.5)
	draw_rect(Rect2(o, Vector2(W, H)), BG)
	draw_rect(Rect2(o, Vector2(W, H)), EDGE, false, 1.5)

	var x := o.x + 28.0
	var y := o.y + 38.0
	draw_string(font, Vector2(x, y), "CÓMO SE JUEGA · escenario de prueba", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, GREEN)
	var close := "[H] cierra"
	var cs := font.get_string_size(close, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	draw_string(font, Vector2(o.x + W - 28.0 - cs.x, y), close, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)
	y += 30.0
	draw_string(font, Vector2(x, y), "Objetivo: hundir los buques de la flota que tenés adelante.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK)
	y += 12.0

	for step: Array in STEPS:
		y += 22.0
		draw_string(font, Vector2(x, y), step[0] as String, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, ACCENT)
		for i: int in range(1, step.size()):
			draw_string(font, Vector2(x + 130.0, y), step[i] as String, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
			y += 19.0
		y -= 19.0
	y += 28.0
	draw_string(font, Vector2(x, y), "Si te derriban o tocás el agua, volvés al punto de partida con todo repuesto.",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DIM)

	y += 30.0
	draw_line(Vector2(x, y - 16.0), Vector2(o.x + W - 28.0, y - 16.0), EDGE, 1.0)
	draw_string(font, Vector2(x, y), "MANDOS", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GREEN)
	draw_string(font, Vector2(x + 200.0, y), "Teclado", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GREEN)
	draw_string(font, Vector2(x + 520.0, y), "Joystick (Xbox)", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, GREEN)
	for row: Array in KEYS:
		y += 19.0
		draw_string(font, Vector2(x, y), row[0] as String, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, DIM)
		var binding := "S morro abajo · W morro arriba" if state.inverted and row[0]=="Cabeceo" else row[1] as String
		draw_string(font, Vector2(x + 200.0, y), binding, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
		draw_string(font, Vector2(x + 520.0, y), row[2] as String, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, INK)
