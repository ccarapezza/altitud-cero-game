class_name DebugHud
extends CanvasLayer
## HUD mínimo de debug para tunear el feel: altitud (m), velocidad, cabeceo, banco,
## modo de cámara. No es el HUD final del juego — es la "consola" del sandbox.

var aircraft: Aircraft
var camera: FlightCamera
var combat: CombatSystem
var _label: Label
var _stall: Label
var _veil: ColorRect
var _dmg: ColorRect
var _adi: ArtificialHorizon
var _alt: Altimeter
var _blink := 0.0


func _ready() -> void:
	# Overlay de las G (greyout/blackout/redout) — detrás de los instrumentos.
	_veil = ColorRect.new()
	_veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://shaders/vignette.gdshader")
	_veil.material = vm
	add_child(_veil)

	# Flash rojo al recibir daño.
	_dmg = ColorRect.new()
	_dmg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dmg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg.color = Color(1, 0, 0, 0)
	add_child(_dmg)

	_label = Label.new()
	_label.position = Vector2(20, 16)
	_label.add_theme_color_override("font_color", Color(0.40, 1.0, 0.55))
	_label.add_theme_color_override("font_outline_color", Color(0, 0.1, 0, 1))
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)

	_stall = Label.new()
	_stall.position = Vector2(20, 116)
	_stall.add_theme_color_override("font_color", Color(1.0, 0.25, 0.18))
	_stall.add_theme_color_override("font_outline_color", Color(0.1, 0, 0, 1))
	_stall.add_theme_constant_override("outline_size", 5)
	_stall.scale = Vector2(1.6, 1.6)
	_stall.visible = false
	add_child(_stall)

	# Instrumentos redondos (horizonte artificial + altímetro), abajo.
	_adi = ArtificialHorizon.new()
	_adi.aircraft = aircraft
	_adi.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_adi.anchor_left = 0.5
	_adi.anchor_right = 0.5
	_adi.anchor_top = 1.0
	_adi.anchor_bottom = 1.0
	_adi.offset_left = -110
	_adi.offset_right = 110
	_adi.offset_top = -250
	_adi.offset_bottom = -30
	add_child(_adi)

	_alt = Altimeter.new()
	_alt.aircraft = aircraft
	_alt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_alt.anchor_left = 1.0
	_alt.anchor_right = 1.0
	_alt.anchor_top = 1.0
	_alt.anchor_bottom = 1.0
	_alt.offset_left = -210
	_alt.offset_right = -30
	_alt.offset_top = -210
	_alt.offset_bottom = -30
	add_child(_alt)


func _process(delta: float) -> void:
	if aircraft == null:
		return
	var cam := camera.mode_name() if camera else "—"
	_label.text = (
		"FEEL SANDBOX · Altitud Cero\n"
		+ "ALT %5.0f m   VEL %4.0f km/h (%3.0f kn)   THR %3.0f%%   FUEL %3.0f%%\n" % [
			aircraft.altitude_m(), aircraft.speed_kmh(), aircraft.speed_kn(), aircraft.throttle_pct(), aircraft.fuel_pct()]
		+ "AoA %+3.0f°   G %+0.1f   PITCH %+3.0f°   BANK %+0.2f   CÁM %s\n" % [
			aircraft.aoa_deg(), aircraft.g_load(), aircraft.pitch_deg(), aircraft.bank_amount(), cam]
			+ "FIRMA %3.0f%%   EMCON %s   HP %d/%d\n" % [
				aircraft.signature() * 100.0, "ACTIVO" if aircraft.is_emcon() else "off", aircraft.hp, aircraft.max_hp]
			+ _combat_line()
		+ "[Space] cañón  [B] bomba  [Tab] lock  [R] Exocet  [F] EMCON  [C] cámara"
	)

	# Overlay de las G.
	var vm := _veil.material as ShaderMaterial
	vm.set_shader_parameter("veil", aircraft.blackout_amount())
	vm.set_shader_parameter("redout", aircraft.redout_amount())
	_dmg.color.a = aircraft.hit_flash() / 0.3 * 0.4

	# Avisos (prioridad: G-LOC > pérdida > overspeed > límite de G). Parpadean.
	_blink += delta * 8.0
	var msg := ""
	if aircraft.is_gloc():
		msg = "✖ G-LOC — SIN CONTROL"
	elif aircraft.stall_warning():
		msg = "⚠ PÉRDIDA" if aircraft.is_stalled() else "⚠ PRE-PÉRDIDA"
	if aircraft.is_overspeed():
		msg += ("\n" if msg != "" else "") + "▲ OVERSPEED — Vne"
	elif aircraft.at_g_limit():
		msg += ("\n" if msg != "" else "") + "● LÍMITE DE G"
	if aircraft.is_flameout():
		msg += ("\n" if msg != "" else "") + "✖ SIN COMBUSTIBLE — MOTOR APAGADO"
	elif aircraft.is_fuel_low():
		msg += ("\n" if msg != "" else "") + "⛽ COMBUSTIBLE BAJO"
	if msg != "":
		_stall.visible = sin(_blink) > -0.2
		_stall.text = msg
	else:
		_stall.visible = false


## Línea de combate (lock + stock de Exocet). Vacía si aún no hay CombatSystem.
func _combat_line() -> String:
	if combat == null:
		return "\n"
	var lock := "—"
	if combat.locked_ship != null and is_instance_valid(combat.locked_ship) and combat.locked_ship.is_alive():
		var d: float = aircraft.position.distance_to(combat.locked_ship.position)
		lock = "BLANCO %4.0f m" % (d * aircraft.tuning.meters_per_unit)
	return "LOCK %s   BOMBA x%d   EXOCET x%d\n\n" % [lock, aircraft.bombs_remaining(), combat.exocet_stock]
