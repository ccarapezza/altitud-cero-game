class_name DebugTuningRow
extends Control
## Una fila del panel de tuning: nombre · [−] barra [+] · valor · ↺.  Dibujada a mano en UN solo nodo.
## (Con controles estándar eran 7 nodos y ~15 draw calls por fila; con 87 tunables a la vista, el panel le
## sacaba un tercio de los fps al juego que se está tuneando.)

enum Zone { NONE, MINUS, TRACK, PLUS, RESET, SWITCH }

const HEIGHT := 24.0
const NAME_W := 176.0
const BTN_W := 20.0
const VALUE_W := 64.0
const RESET_W := 22.0
const FONT := 13

var key: StringName
var prop: TuningRegistry.Prop

var _lo := 0.0
var _hi := 1.0
var _step := 0.01
var _decimals := 2
var _value: Variant
var _text := ""
var _modified := false
var _locked := false          ## mirando el original: no se edita
var _dragging := false
var _hover := Zone.NONE
var _font: Font
var _doc := ""


func _ready() -> void:
	custom_minimum_size.y = HEIGHT
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	focus_mode = Control.FOCUS_NONE
	mouse_filter = Control.MOUSE_FILTER_PASS    # la rueda sigue llegando a la lista para scrollear
	_font = get_theme_default_font()
	mouse_exited.connect(func() -> void:
		_hover = Zone.NONE
		queue_redraw())
	_doc = _wrap(String(prop.name) + ("\n" + prop.doc if prop.doc != "" else ""), 62)
	if is_numeric():
		var base: float = Tuning.baseline_value(key, prop.name)
		_lo = prop.min_value
		_hi = prop.max_value
		if not prop.ranged:
			# Sin @export_range: un rango cómodo alrededor del valor del archivo. No es un límite: con −/+ se sale.
			_hi = _nice(absf(base) * 2.5) if not is_zero_approx(base) else 1.0
			if _hi < absf(base) * 1.5:
				_hi *= 2.0
			_lo = -_hi if base < 0.0 else 0.0
		_step = 1.0 if prop.type == TYPE_INT else (prop.step if prop.step > 0.0 else _nice((_hi - _lo) / 200.0))
		_decimals = 0 if prop.type == TYPE_INT else maxi(_decimals_of(_step), _decimals_of(base))
	refresh()


func is_numeric() -> bool:
	return prop.type == TYPE_FLOAT or prop.type == TYPE_INT


func is_modified() -> bool:
	return _modified


## Relee el valor desde `Tuning` (lo llama la pestaña cuando cambia algo del conjunto).
func refresh() -> void:
	var v: Variant = Tuning.get_value(key, prop.name)
	var mod := Tuning.is_modified(key, prop.name)
	var locked := Tuning.is_comparing()
	if typeof(v) == typeof(_value) and v == _value and mod == _modified and locked == _locked:
		return
	_value = v
	_modified = mod
	_locked = locked
	_text = _format(v)
	queue_redraw()


# ─────────────────────────────────────────────────────────────────────────────
# Dibujo
# ─────────────────────────────────────────────────────────────────────────────
func _track() -> Vector2:   # x inicial y final de la barra
	return Vector2(NAME_W + BTN_W + 6.0, size.x - VALUE_W - RESET_W - BTN_W - 6.0)


func _draw() -> void:
	var mid := size.y * 0.5
	var tint := DebugTheme.MODIFIED if _modified else Color.WHITE
	var tr := _track()
	# 1) Rectángulos (van todos juntos: el renderer los agrupa en un solo batch).
	if _hover != Zone.NONE:
		draw_rect(Rect2(0, 0, size.x, size.y), Color(1, 1, 1, 0.04))
	if is_numeric():
		var f: float = _value
		var t := clampf((f - _lo) / (_hi - _lo), 0.0, 1.0)
		var gx := lerpf(tr.x, tr.y, t)
		draw_rect(Rect2(tr.x, mid - 2.0, tr.y - tr.x, 4.0), Color(1, 1, 1, 0.13))
		draw_rect(Rect2(tr.x, mid - 2.0, gx - tr.x, 4.0), Color(tint, 0.75 if not _locked else 0.35))
		if _modified:   # marca de dónde está el valor del archivo
			var base: float = Tuning.baseline_value(key, prop.name)
			var bx := lerpf(tr.x, tr.y, clampf((base - _lo) / (_hi - _lo), 0.0, 1.0))
			draw_rect(Rect2(bx - 1.0, mid - 7.0, 2.0, 14.0), Color(1, 1, 1, 0.45))
		draw_rect(Rect2(gx - 4.0, mid - 8.0, 8.0, 16.0), Color.WHITE if not _locked else Color(1, 1, 1, 0.5))
		for zone: Zone in [Zone.MINUS, Zone.PLUS]:
			if _hover == zone:
				draw_rect(_zone_rect(zone), Color(1, 1, 1, 0.14))
	elif prop.type == TYPE_BOOL:
		var on: bool = _value
		var sw := _zone_rect(Zone.SWITCH)
		draw_rect(sw, Color(DebugTheme.ACCENT, 0.55) if on else Color(1, 1, 1, 0.13))
		draw_rect(Rect2(sw.position.x + (sw.size.x - 16.0 if on else 0.0), sw.position.y, 16.0, sw.size.y), Color.WHITE)
	if _hover == Zone.RESET and _modified:
		draw_rect(_zone_rect(Zone.RESET), Color(1, 1, 1, 0.14))
	# 2) Textos.
	var base_y := mid + 5.0
	draw_string(_font, Vector2(2, base_y), String(prop.name), HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 4.0, FONT, tint)
	if is_numeric():
		draw_string(_font, Vector2(NAME_W, base_y), "−", HORIZONTAL_ALIGNMENT_CENTER, BTN_W, FONT, DebugTheme.DIM)
		draw_string(_font, Vector2(tr.y + 6.0, base_y), "+", HORIZONTAL_ALIGNMENT_CENTER, BTN_W, FONT, DebugTheme.DIM)
	draw_string(_font, Vector2(size.x - VALUE_W - RESET_W, base_y), _text, HORIZONTAL_ALIGNMENT_RIGHT, VALUE_W - 4.0, FONT, tint)
	if _modified:
		draw_string(_font, Vector2(size.x - RESET_W, base_y), "↺", HORIZONTAL_ALIGNMENT_CENTER, RESET_W, FONT, Color.WHITE)


func _zone_rect(zone: Zone) -> Rect2:
	var tr := _track()
	match zone:
		Zone.MINUS:
			return Rect2(NAME_W, 2.0, BTN_W, size.y - 4.0)
		Zone.PLUS:
			return Rect2(tr.y + 6.0, 2.0, BTN_W, size.y - 4.0)
		Zone.TRACK:
			return Rect2(tr.x - 5.0, 0.0, tr.y - tr.x + 10.0, size.y)
		Zone.RESET:
			return Rect2(size.x - RESET_W, 2.0, RESET_W, size.y - 4.0)
		Zone.SWITCH:
			return Rect2(NAME_W + 4.0, size.y * 0.5 - 8.0, 36.0, 16.0)
	return Rect2()


func _zone_at(p: Vector2) -> Zone:
	if _zone_rect(Zone.RESET).has_point(p):
		return Zone.RESET
	if prop.type == TYPE_BOOL:
		return Zone.SWITCH if _zone_rect(Zone.SWITCH).grow(4.0).has_point(p) else Zone.NONE
	if is_numeric():
		for zone: Zone in [Zone.MINUS, Zone.PLUS, Zone.TRACK]:
			if _zone_rect(zone).has_point(p):
				return zone
	return Zone.NONE


# ─────────────────────────────────────────────────────────────────────────────
# Mouse
# ─────────────────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		if _dragging:
			_set_from_x(motion.position.x)
			accept_event()
		var zone := _zone_at(motion.position)
		if zone != _hover:
			_hover = zone
			queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click == null or click.button_index != MOUSE_BUTTON_LEFT:
		return
	if not click.pressed:
		_dragging = false
		return
	var hit := _zone_at(click.position)
	if hit == Zone.NONE or _locked:
		return
	accept_event()
	match hit:
		Zone.MINUS:
			_nudge(-1.0, click.shift_pressed)
		Zone.PLUS:
			_nudge(1.0, click.shift_pressed)
		Zone.TRACK:
			_dragging = true
			_set_from_x(click.position.x)
		Zone.RESET:
			Tuning.revert(key, prop.name)
		Zone.SWITCH:
			var on: bool = _value
			Tuning.set_value(key, prop.name, not on)


func _set_from_x(x: float) -> void:
	var tr := _track()
	var v := lerpf(_lo, _hi, clampf((x - tr.x) / (tr.y - tr.x), 0.0, 1.0))
	Tuning.set_value(key, prop.name, snappedf(v, _step))


func _nudge(dir: float, big: bool) -> void:
	var v: float = _value
	v += dir * _step * (10.0 if big else 1.0)
	if prop.ranged:
		v = clampf(v, _lo, _hi)
	Tuning.set_value(key, prop.name, snappedf(v, _step * 0.001))   # limpia el ruido de la suma en float


func _get_tooltip(at_position: Vector2) -> String:
	match _zone_at(at_position):
		Zone.MINUS:
			return "Un paso menos (%s). Shift: ×10" % _format(_step)
		Zone.PLUS:
			return "Un paso más (%s). Shift: ×10" % _format(_step)
		Zone.RESET:
			if _modified:
				return "Volver al valor del archivo: %s" % _format(Tuning.baseline_value(key, prop.name))
	return _doc


# ─────────────────────────────────────────────────────────────────────────────
# Utilidades
# ─────────────────────────────────────────────────────────────────────────────
func _format(v: Variant) -> String:
	match typeof(v):
		TYPE_BOOL:
			var b: bool = v
			return "sí" if b else "no"
		TYPE_FLOAT, TYPE_INT:
			var f: float = v
			return ("%." + str(_decimals) + "f") % f
	return str(v)


## Redondea a un número "lindo" (1, 2 o 5 × 10ⁿ).
static func _nice(x: float) -> float:
	var e := floorf(log(x) / log(10.0))
	var f := x / pow(10.0, e)
	var n := 10.0
	if f < 1.5:
		n = 1.0
	elif f < 3.5:
		n = 2.0
	elif f < 7.5:
		n = 5.0
	return n * pow(10.0, e)


## Decimales necesarios para mostrar `x` sin perder nada (hasta 5).
static func _decimals_of(x: float) -> int:
	for d: int in range(6):
		if is_equal_approx(snappedf(x, pow(10.0, -d)), x):
			return d
	return 5


static func _wrap(text: String, width: int) -> String:
	var out := PackedStringArray()
	for para: String in text.split("\n"):
		var line := ""
		for word: String in para.split(" "):
			if line != "" and line.length() + word.length() + 1 > width:
				out.append(line)
				line = word
			else:
				line = word if line == "" else line + " " + word
		out.append(line)
	return "\n".join(out)
