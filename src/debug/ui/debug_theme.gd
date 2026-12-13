class_name DebugTheme
extends RefCounted
## Aspecto de las herramientas de desarrollo: oscuro, compacto, y SIN foco de teclado (las teclas son del avión:
## Espacio dispara, Tab lockea, las flechas cabecean — ningún botón del panel tiene que robárselas).

const BG := Color(0.04, 0.06, 0.08, 0.90)
const ACCENT := Color(0.45, 0.78, 1.0)
const MODIFIED := Color(1.0, 0.76, 0.3)
const DIM := Color(0.62, 0.68, 0.74)
const FONT_SIZE := 14


static func make() -> Theme:
	var t := Theme.new()
	t.default_font_size = FONT_SIZE
	var panel := StyleBoxFlat.new()
	panel.bg_color = BG
	panel.border_color = Color(0.35, 0.45, 0.55, 0.55)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(4)
	panel.set_content_margin_all(8)
	t.set_stylebox(&"panel", &"PanelContainer", panel)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(1, 1, 1, 0.07)
		if state == &"hover":
			sb.bg_color = Color(1, 1, 1, 0.14)
		elif state == &"pressed":
			sb.bg_color = Color(ACCENT, 0.32)
		elif state == &"disabled":
			sb.bg_color = Color(1, 1, 1, 0.03)
		sb.set_corner_radius_all(3)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 3
		sb.content_margin_bottom = 3
		t.set_stylebox(state, &"Button", sb)
	t.set_color(&"font_disabled_color", &"Button", Color(1, 1, 1, 0.3))
	# Los interruptores no llevan fondo de botón (si no, pintan toda la fila al estar encendidos).
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled", &"hover_pressed"]:
		t.set_stylebox(state, &"CheckButton", StyleBoxEmpty.new())
	return t


static func button(text: String, tip: String = "") -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	return b


static func toggle(text: String, tip: String = "") -> CheckButton:
	var b := CheckButton.new()
	b.text = text
	b.tooltip_text = tip
	b.focus_mode = Control.FOCUS_NONE
	return b


static func label(text: String, color: Color = Color.WHITE, font_size: int = FONT_SIZE) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override(&"font_color", color)
	l.add_theme_font_size_override(&"font_size", font_size)
	return l


static func heading(text: String) -> Label:
	var l := label(text.to_upper(), ACCENT, 12)
	return l
