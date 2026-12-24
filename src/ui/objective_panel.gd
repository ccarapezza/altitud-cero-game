class_name ObjectivePanel
extends Control
## Widget: la GUÍA de la misión. Responde "¿qué tengo que hacer ahora?":
##   - arriba al centro: estado de la misión + la indicación del momento;
##   - sobre el mundo: un rombo en el buque de referencia con su distancia (o una flecha si quedó fuera de vista);
##   - al centro: avisos grandes (derribado, buque hundido, misión cumplida).
## Lee SOLO `state`. El juego decide QUÉ pedir (`mission_cue`); acá se decide CÓMO decirlo.

var state: HudState
var training := false

const INK := Color(0.85, 0.92, 1.0)
const CUE_COL := Color(1.0, 0.86, 0.35)
const URGENT_COL := Color(1.0, 0.42, 0.28)
const GOOD_COL := Color(0.45, 1.0, 0.6)
const SHADOW := Color(0.0, 0.02, 0.05, 0.75)

## Indicaciones. Las acciones se resuelven al dibujar, también en el laboratorio.
const CUES: Dictionary[StringName, String] = {
	&"rumbo": "Volá hacia la flota: seguí el rombo. Vas alto y el radar enemigo te ve.",
	&"picar": "PICÁ AHORA: palanca adelante {pitch_up} y bajá al ras del mar.",
	&"bajar": "Seguí bajando: el ataque es al ras, por debajo de 60 m.",
	&"nivelar": "NIVELÁ: palanca atrás {pitch_down} antes de tocar el agua.",
	&"mas_bajo": "Más bajo: por encima de 40 m te detectan.",
	&"emcon": "Apagá tus emisiones: EMCON {toggle_emcon}.",
	&"acercarse": "Seguí al ras hacia el rombo hasta entrar en alcance de lock.",
	&"lockear": "En alcance: enganchá el blanco con {cycle_lock}.",
	&"exocet": "Blanco enganchado: lanzá el Exocet {launch_exocet}.",
	&"bomba": "Sin Exocet: pasá por encima del buque y soltá la bomba {drop_bomb}.",
	&"canon": "Sin bombas: te queda el cañón {fire_cannon}.",
	&"sin_fuel": "Sin combustible: motor apagado. {restart_mission} reinicia el intento.",
	&"cumplida": "Flota hundida. {restart_mission} para volver a intentarlo.",
}
## Indicaciones que no admiten demora: van en rojo y laten.
const URGENT: Array[StringName] = [&"picar", &"nivelar", &"mas_bajo", &"sin_fuel"]

const NOTICES: Dictionary[StringName, String] = {
	&"derribado": "TE DERRIBARON · volvés al punto de partida",
	&"estrellado": "TOCASTE EL AGUA · volvés al punto de partida",
	&"reinicio": "INTENTO REINICIADO",
	&"hundido": "BUQUE HUNDIDO",
	&"cumplida": "MISIÓN CUMPLIDA",
}

var _pulse := 0.0


func _process(delta: float) -> void:
	_pulse += delta * 6.0
	queue_redraw()


func _draw() -> void:
	if state == null or not state.mission_on:
		return
	var font := get_theme_default_font()
	if font == null:
		return
	_draw_marker(font)
	_draw_lines(font)
	_draw_notice(font)


## Estado + indicación, arriba al centro (debajo de la etiqueta del acto y del cartel de las herramientas
## de desarrollo, que ocupa hasta y≈70).
func _draw_lines(font: Font) -> void:
	if training:
		var corner := Vector2(size.x-851,32)
		draw_rect(Rect2(corner,Vector2(815,136)),FlightPanel.DARK)
		var summary := "%d DE %d BUQUES     %s" % [state.ships_alive,state.ships_total,_clock(state.mission_time_s)]
		if state.target_valid:
			summary += "     "+_distance(state.target_dist_m)
		draw_string(FlightPanel.NUM,corner+Vector2(23,37),summary,HORIZONTAL_ALIGNMENT_LEFT,-1,22,INK)
		var color := URGENT_COL if URGENT.has(state.mission_cue) else FlightPanel.AMBER
		var cue_text := _training_cue()
		ControlGlyphs.line(self,FlightPanel.FACE,corner+Vector2(23,94),cue_text,26,color,767)
		return
	var status := "MISIÓN DE PRUEBA  ·  %d de %d buques a flote" % [state.ships_alive, state.ships_total]
	if state.target_valid:
		status += "  ·  blanco a %s" % _distance(state.target_dist_m)
	status += "  ·  %s" % _clock(state.mission_time_s)
	_centered(font, status, 92.0, 14, Color(INK, 0.95))

	var cue := _cue_text()
	if cue != "":
		var col := CUE_COL
		if state.mission_complete:
			col = GOOD_COL
		elif URGENT.has(state.mission_cue):
			col = URGENT_COL
			col.a = 0.7 + 0.3 * sin(_pulse)
		ControlGlyphs.line(self,font,Vector2(0,119),cue,19,col,size.x,HORIZONTAL_ALIGNMENT_CENTER,ControlGlyphs.Device.AUTO,true)


func _training_cue() -> String:
	if state.off_horizon() and state.mission_cue in [&"rumbo", &"virar", &"picar"]:
		return "Vigilá la altura. Retomá el rumbo al salir de la maniobra."
	var lower := "{pitch_down}" if state.inverted else "{pitch_up}"
	var raise_nose := "{pitch_up}" if state.inverted else "{pitch_down}"
	match state.mission_cue:
		&"picar":
			return "Bajá el morro con %s. %s" % [lower,"Mantené hasta el aviso." if state.assisted else "Soltá al tomar la pendiente."]
		&"descendiendo":
			return "Mantené el descenso. Prepará la nivelación."
		&"nivelar":
			return "NIVELÁ. Soltá el mando de cabeceo." if state.assisted else "NIVELÁ. Levantá el morro con %s." % raise_nose
	return _cue_text()


func _cue_text() -> String:
	if state.mission_cue == &"virar":
		if state.target_bearing_deg > 0.0:
			return "El blanco quedó a tu derecha: virá con {roll_right}."
		return "El blanco quedó a tu izquierda: virá con {roll_left}."
	var cue: String = CUES.get(state.mission_cue, "")
	if state.inverted and state.mission_cue == &"picar":
		return cue.replace("{pitch_up}","{pitch_down}")
	if state.inverted and state.mission_cue == &"nivelar":
		return cue.replace("{pitch_down}","{pitch_up}")
	return cue


## Rombo sobre el buque de referencia. Con el blanco enganchado no hace falta: ya están los brackets.
func _draw_marker(font: Font) -> void:
	if not state.target_valid:
		return
	var label := _distance(state.target_dist_m)
	var inside := Rect2(Vector2.ZERO, size).grow(-48.0)
	if state.target_on_screen and inside.has_point(state.target_screen):
		if state.lock_valid:
			return
		var p := state.target_screen
		var r := 9.0
		var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0), p + Vector2(0, -r)])
		draw_polyline(pts, SHADOW, 4.0)
		draw_polyline(pts, CUE_COL, 2.0)
		var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
		_shadowed(font, p + Vector2(-ts.x * 0.5, r + 18.0), label, 13, CUE_COL)
		return
	# Fuera de vista: flecha en el borde, del lado hacia donde hay que virar.
	var right := state.target_bearing_deg > 0.0
	var dir := 1.0 if right else -1.0
	var tip := Vector2(size.x - 34.0 if right else 34.0, size.y * 0.42)
	var tri := PackedVector2Array([tip, tip + Vector2(-dir * 20.0, -13.0), tip + Vector2(-dir * 20.0, 13.0)])
	var col := CUE_COL
	col.a = 0.65 + 0.35 * sin(_pulse)
	draw_colored_polygon(tri, col)
	var ls := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	var lx := tip.x - 26.0 - ls.x if right else tip.x + 26.0
	_shadowed(font, Vector2(lx, tip.y + 5.0), label, 13, CUE_COL)


## Aviso grande al centro. Se desvanece solo; el de misión cumplida queda.
func _draw_notice(font: Font) -> void:
	if state.mission_notice == &"" or not NOTICES.has(state.mission_notice):
		return
	var txt: String = NOTICES[state.mission_notice]
	var col := INK
	match state.mission_notice:
		&"derribado", &"estrellado":
			col = URGENT_COL
		&"hundido":
			col = GOOD_COL
			txt += " · quedan %d" % state.ships_alive
		&"cumplida":
			col = GOOD_COL
			txt += " · %s" % _clock(state.mission_time_s)
	var a := 1.0 if state.mission_complete else clampf(state.mission_notice_left / 0.7, 0.0, 1.0)
	col.a = a
	var fs := 30
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var p := Vector2(size.x * 0.5 - ts.x * 0.5, size.y * 0.34)
	draw_string(font, p + Vector2(2, 2), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SHADOW, SHADOW.a * a))
	draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _centered(font: Font, txt: String, y: float, fs: int, col: Color) -> void:
	var ts := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	_shadowed(font, Vector2(size.x * 0.5 - ts.x * 0.5, y), txt, fs, col)


func _shadowed(font: Font, pos: Vector2, txt: String, fs: int, col: Color) -> void:
	draw_string(font, pos + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(SHADOW, SHADOW.a * col.a))
	draw_string(font, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _distance(m: float) -> String:
	if m >= 1000.0:
		return ("%.1f km" % (m / 1000.0)).replace(".", ",")
	return "%.0f m" % m


func _clock(seconds: float) -> String:
	var s := int(seconds)
	@warning_ignore("integer_division")
	return "%d:%02d" % [s / 60, s % 60]
