class_name FlightReadout
extends Control
## Widget: texto de telemetría (arriba izq) + avisos parpadeantes (pérdida, G-LOC, fuel…).
## Lee SOLO `state` (HudState). No conoce el avión ni el combate → podés reescribirlo entero
## sin tocar el juego.

var state: HudState

var _text: Label
var _warn: Label
var _blink := 0.0


func _ready() -> void:
	Bindings.changed.connect(queue_redraw)
	_text = _make_label(Vector2(20, 16), Color(0.40, 1.0, 0.55), Color(0, 0.1, 0, 1), 4)
	_warn = _make_label(Vector2(20, 162), Color(1.0, 0.25, 0.18), Color(0.1, 0, 0, 1), 5)
	_warn.scale = Vector2(1.6, 1.6)
	_warn.visible = false


func _make_label(pos: Vector2, col: Color, outline: Color, outline_size: int) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", outline)
	l.add_theme_constant_override("outline_size", outline_size)
	add_child(l)
	return l


func _process(delta: float) -> void:
	if state == null:
		return
	_text.text = (
		"ALTITUD CERO · sandbox\n"
		+ "ALT %5.0f m   VEL %4.0f km/h (%3.0f kn)   THR %3.0f%%   FUEL %3.0f%%\n" % [
			state.alt_m, state.speed_kmh, state.speed_kn, state.throttle_pct, state.fuel_pct]
		+ "AoA %+3.0f°   G %+0.1f   PITCH %+3.0f°   BANK %+0.2f   CÁM %s\n" % [
			state.aoa_deg, state.g_load, state.pitch_deg, state.bank, state.cam_name]
		+ "FIRMA %3.0f%%   EMCON %s   HP %d/%d\n\n" % [
			state.signature * 100.0, "ACTIVO" if state.emcon else "off", state.hp, state.max_hp]
	)

	# Avisos, por prioridad. Parpadean.
	_blink += delta * 8.0
	var msgs: Array[String] = []
	if state.is_gloc:
		msgs.append("✖ G-LOC — SIN CONTROL")
	elif state.is_spinning:
		msgs.append("🌀 TIRABUZÓN — PALANCA ADELANTE")
	elif state.stall_warning:
		msgs.append("⚠ PÉRDIDA" if state.is_stalled else "⚠ PRE-PÉRDIDA")
	if state.is_overspeed:
		msgs.append("▲ OVERSPEED — Vne")
	elif state.at_g_limit:
		msgs.append("● LÍMITE DE G")
	if state.is_flameout:
		msgs.append("✖ SIN COMBUSTIBLE — MOTOR APAGADO")
	elif state.is_fuel_low:
		msgs.append("⛽ COMBUSTIBLE BAJO")

	if msgs.is_empty():
		_warn.visible = false
	else:
		_warn.visible = sin(_blink) > -0.2
		_warn.text = "\n".join(msgs)

func _draw() -> void:
	var font := get_theme_default_font()
	draw_rect(Rect2(13,107,641,52),Color("#091923bd"))
	ControlGlyphs.line(self,font,Vector2(20,126),"{fire_cannon} Cañón   {drop_bomb} Bomba   {cycle_lock} Fijar   {launch_exocet} Exocet   {toggle_emcon} EMCON",16,Color.WHITE,620)
	ControlGlyphs.line(self,font,Vector2(20,150),"{toggle_camera} Cámara   {toggle_help} Ayuda   {restart_mission} Reiniciar intento",16,Color.WHITE,620)
