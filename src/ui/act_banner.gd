class_name ActBanner
extends Control
## Widget: anuncio cinemático del ACTO de misión. Cuando cambia el acto muestra el título grande al
## centro y se desvanece; deja una etiqueta chica persistente arriba. Lee SOLO `state`.
## (Detecta el cambio comparando contra el último visto — los widgets no reciben eventos.)

var state: HudState

const TITLES := {
	&"ingreso": "ACTO I · INGRESO",
	&"picada": "ACTO II · PICADA",
	&"rasante": "ACTO III · RASANTE",
}
const HOLD := 2.6          ## seg que dura el banner grande
const INK := Color(0.85, 0.92, 1.0)

var _shown: StringName = &""
var _t := 0.0


func _process(delta: float) -> void:
	if state == null:
		return
	if state.act != _shown:
		_shown = state.act
		_t = HOLD
	if _t > 0.0:
		_t = maxf(0.0, _t - delta)
	queue_redraw()


func _draw() -> void:
	if state == null:
		return
	var font := get_theme_default_font()
	if font == null:
		return
	var title: String = TITLES.get(state.act, String(state.act).to_upper())

	# Etiqueta chica persistente, arriba centrada.
	var tag := "▸ " + title
	var ts := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
	draw_string(font, Vector2(size.x * 0.5 - ts.x * 0.5, 34.0), tag,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(INK, 0.55))

	# Banner grande al cambiar, se desvanece.
	if _t > 0.0:
		var a := clampf(_t / 0.7, 0.0, 1.0)   # fade en los últimos 0.7 s
		var fs := 40
		var s := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var p := Vector2(size.x * 0.5 - s.x * 0.5, size.y * 0.24)
		draw_string(font, p + Vector2(2, 2), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, a * 0.5))
		draw_string(font, p, title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(INK, a))
