class_name FlightPanel
extends Control
## Las graduaciones y los biseles están horneados. Sólo las agujas, la esfera
## del horizonte, la rosa y el texto de situación cambian en vuelo.

const BASE := preload("res://assets/textures/panel.png")
const ROSE := preload("res://assets/textures/rumbo.png")
const FACE := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const NUM := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const AMBER := Color("#ffc174")
const WHITE := Color("#f6eedb")
const DARK := Color("#09151fdf")
const INK := Color("#12161b")
var state: HudState
var instruments_only := false
var training := false
var _shortcuts: Control
var _remaining := 0.
# Las piezas quietas se dibujan una vez. Las agujas, la rosa y la escala de alabeo giran su capa.
var _sight: DrawLayer
var _board: Node2D
var _feet: DrawLayer
var _needles: Array[Array] = []
var _ball: DrawLayer
var _bank: DrawLayer
var _rose: DrawLayer
var _slip: DrawLayer
var _texts: Array[DrawLayer] = []
var _arms: DrawLayer
var _practice: DrawLayer
var _brief: DrawLayer
var _lesson: DrawLayer
var _range: DrawLayer
var _course: DrawLayer
var _choice: DrawLayer
var _seen: DrawLayer
var _alert: DrawLayer
var _polygon: DrawLayer
var _loads: DrawLayer
var _trial: DrawLayer
var _drogue: DrawLayer
var _cross: DrawLayer
var _fueling: DrawLayer
var _flow: DrawLayer

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_build_board()
	# El orden de creación es el orden de dibujo.
	_arms = _text_layer(_paint_arms)
	_practice = _text_layer(_paint_practice)
	_brief = _text_layer(_paint_brief)
	_lesson = _text_layer(_paint_lesson)
	_range = _text_layer(_paint_range)
	_course = _text_layer(_paint_course)
	_choice = _text_layer(_paint_choice)
	_seen = _text_layer(_paint_seen)
	_alert = _text_layer(_paint_alert)
	_polygon = _text_layer(_paint_polygon)
	_loads = _text_layer(_paint_loads)
	_trial = _text_layer(_paint_trial)
	_drogue = _text_layer(_paint_drogue)
	_cross = _text_layer(_paint_cross)
	_fueling = _text_layer(_paint_fueling)
	_flow = _text_layer(_paint_flow)
	# En entrenamiento ya hay una ayuda junto al estado del avión y un radar.
	if training and not instruments_only:
		return
	_shortcuts = Control.new()
	_shortcuts.mouse_filter = MOUSE_FILTER_IGNORE
	_shortcuts.draw.connect(_draw_shortcuts)
	add_child(_shortcuts)
	Bindings.changed.connect(_show_shortcuts)
	resized.connect(_shortcuts.queue_redraw)
	_show_shortcuts()

func _show_shortcuts() -> void:
	_remaining = 5.
	_shortcuts.show()
	_shortcuts.queue_redraw()

func _draw_shortcuts() -> void:
	var rows := ["{toggle_camera}   Cámara","{toggle_help}   Controles","{pause_flight}   Pausa"]
	if instruments_only:
		rows[1] = "{toggle_help}   Tablero"
		rows[2] = "{restart_mission}   Repetir"
		rows.append("{toggle_help}   Mantener y salir" if state.use_pad else "{ui_cancel}   Volver")
	var pos := Vector2(38,size.y-60.-rows.size()*41.)
	_shortcuts.draw_rect(Rect2(pos,Vector2(251,rows.size()*41.+20)),DARK)
	for i in rows.size():
		ControlGlyphs.line(_shortcuts,FACE,pos+Vector2(18,38+i*41),rows[i],22,WHITE,216)

func _process(delta: float) -> void:
	if _remaining > 0.:
		_remaining = maxf(0.,_remaining-delta)
		_shortcuts.modulate.a = smoothstep(0.,.46,_remaining)
		_shortcuts.visible = _remaining > 0.
	if not state or not is_visible_in_tree():
		return
	_move_board()
	if not instruments_only:
		if state.mission_on:
			_training(state.alt_m / .3048)
		else:
			_guidance(state.alt_m / .3048)
	DrawLayer.settle(_texts)

func _text_layer(paint: Callable) -> DrawLayer:
	var layer := DrawLayer.on(self,paint)
	_texts.append(layer)
	return layer

func _piece(paint: Callable, at := Vector2.ZERO) -> DrawLayer:
	var layer := DrawLayer.on(_board,paint)
	layer.position = at
	return layer

func _build_board() -> void:
	_sight = DrawLayer.on(self,_paint_sight)
	_board = Node2D.new()
	add_child(_board)
	_piece(func(c: DrawLayer) -> void: c.draw_texture_rect(BASE,Rect2(0,0,1152,264),false)).present()
	_feet = _piece(_paint_feet)
	for dial: Vector3 in [Vector3(128,166,75),Vector3(334,143,93),Vector3(818,143,92)]:
		var at := Vector2(dial.x,dial.y)
		# La sombra cae siempre hacia el mismo lado. Por eso gira aparte.
		var shade := _piece(_paint_shade,at+Vector2(2,3))
		var hand := _piece(_paint_hand,at)
		shade.present([dial.z])
		hand.present([dial.z])
		_piece(_paint_hub,at).present()
		_needles.append([shade,hand])
	var c := Vector2(576,131)
	_piece(func(l: DrawLayer) -> void: l.draw_circle(Vector2.ZERO,90,Color("#486f86"),true,-1,true),c).present()
	_ball = _piece(_paint_ball,c)
	_bank = _piece(_paint_bank,c)
	_bank.present()
	_piece(_paint_symbol,c).present()
	_piece(_paint_tube,c).present()
	_slip = _piece(_paint_slip,c)
	_slip.present()
	c = Vector2(1024,166)
	_rose = _piece(func(l: DrawLayer) -> void: l.draw_texture_rect(ROSE,Rect2(-80,-80,160,160),false),c)
	_rose.present()
	_piece(_paint_heading,c).present()

func _move_board() -> void:
	if state.boresight_on_screen and not instruments_only and state.sortie_leg != Sortie.Leg.DONE:
		_sight.position = state.boresight_screen
		_sight.present([state.store_capacity > 0])
	elif _sight.visible:
		_sight.hide()
	var scale_factor := 1.14 if state.large_panel or state.in_cockpit else .985
	_board.scale = Vector2.ONE*scale_factor
	_board.position = Vector2(size.x*.5 - 576*scale_factor, size.y-264*scale_factor)
	var feet := state.alt_m / .3048
	_feet.present(["%04d" % roundi(feet),20 if feet>=9999.5 else 24])
	_turn(0,state.fuel_pct*2.7-135)
	_turn(1,clampf(state.speed_kn,0,600)*.5-150)
	_turn(2,feet*.36)
	_ball.rotation_degrees = state.bank_deg
	_bank.rotation_degrees = state.bank_deg
	# Un paso de 1/32 de píxel no se distingue y deja quieta la esfera en vuelo recto.
	_ball.present([snappedf(clampf(state.pitch_deg * 3.4,-90,90),1./32.)])
	# El tubo es un arco. La bolita recorre la misma curva.
	_slip.position = Vector2(576,131)+_tube(state.slip)
	_rose.rotation = -state.heading_rad

func _turn(dial: int, degrees: float) -> void:
	for part: DrawLayer in _needles[dial]:
		part.rotation_degrees = degrees

func _paint_sight(c: DrawLayer, stores: bool) -> void:
	c.draw_circle(Vector2.ZERO,10.,DARK,false,3.,true)
	c.draw_circle(Vector2.ZERO,10.,AMBER,false,1.3,true)
	c.draw_circle(Vector2.ZERO,1.8,AMBER)
	if stores:
		for i in 4:
			var dir := Vector2.RIGHT.rotated(i*PI*.5)
			c.draw_line(dir*15.,dir*24.,AMBER,2.,true)

func _paint_feet(c: DrawLayer, text: String, px: int) -> void:
	c.draw_string(NUM,Vector2(784,171),text,HORIZONTAL_ALIGNMENT_CENTER,68,px,WHITE)

func _paint_shade(c: DrawLayer, radius: float) -> void:
	c.draw_line(Vector2(0,16),Vector2(0,-radius),Color("#00000088"),7,true)

func _paint_hand(c: DrawLayer, radius: float) -> void:
	var tip := 14.-radius
	c.draw_colored_polygon(PackedVector2Array([Vector2(4,16),Vector2(4,tip),Vector2(0,-radius),
		Vector2(-4,tip),Vector2(-4,16)]),WHITE)

func _paint_hub(c: DrawLayer) -> void:
	c.draw_circle(Vector2.ZERO,10,INK,true,-1,true)
	c.draw_circle(Vector2.ZERO,6,Color("#77776a"),true,-1,true)

## Tierra y escala de cabeceo en los ejes del avión. El alabeo gira la capa.
func _paint_ball(c: DrawLayer, pitch: float) -> void:
	var edge := asin(pitch / 90)
	var ground := PackedVector2Array()
	for i in range(41):
		ground.append(Vector2.RIGHT.rotated(lerpf(edge, PI-edge, i/40.0))*90)
	if pitch < 89.98 and pitch > -89.98:
		c.draw_colored_polygon(ground, Color("#925e3b"))
	elif pitch <= -89.98:
		c.draw_circle(Vector2.ZERO,90,Color("#925e3b"))
	for k in range(-4,5):
		var y := pitch + 17*k
		if absf(y)>82:
			continue
		var width := 16.0 if k%2 != 0 else 29.0
		if k == 0:
			width = sqrt(8100.0-y*y)
		c.draw_line(Vector2(-width,y),Vector2(width,y),WHITE,2.8,true)

func _paint_bank(c: DrawLayer) -> void:
	for k in [-60,-45,-30,-20,-10,0,10,20,30,45,60]:
		var v := Vector2.UP.rotated(deg_to_rad(k))
		c.draw_line(v*102,v*(87 if k%30==0 else 94),WHITE,2.6,true)
	c.draw_colored_polygon(PackedVector2Array([Vector2(0,-101),Vector2(-6,-85),Vector2(6,-85)]),WHITE)

## Centro de la bolita respecto de la esfera, de -1 a 1.
func _tube(at: float) -> Vector2:
	return Vector2(31.*at,68.-4.*at*at)

func _paint_tube(c: DrawLayer) -> void:
	var curve := PackedVector2Array()
	for i in 17:
		curve.append(_tube(lerpf(-1.14,1.14,i/16.)))
	c.draw_polyline(curve,INK,18.,true)
	c.draw_polyline(curve,Color("#d9d2b4"),13.,true)
	for side: float in [-1.,1.]:
		c.draw_line(Vector2(8.5*side,61.),Vector2(8.5*side,75.),INK,2.,true)

func _paint_slip(c: DrawLayer) -> void:
	c.draw_circle(Vector2.ZERO,5.6,INK,true,-1.,true)

func _paint_symbol(c: DrawLayer) -> void:
	for d in [-1,1]:
		var points := PackedVector2Array([Vector2(68*d,0),Vector2(20*d,0),Vector2(20*d,10)])
		c.draw_polyline(points,INK,10,true)
		c.draw_polyline(points,AMBER,5,true)
	c.draw_circle(Vector2.ZERO,7,INK)
	c.draw_circle(Vector2.ZERO,3,AMBER)

func _paint_heading(c: DrawLayer) -> void:
	c.draw_colored_polygon(PackedVector2Array([Vector2(-6,-77),Vector2(6,-77),Vector2(0,-63)]),AMBER)
	c.draw_line(Vector2(0,-31),Vector2(0,28),AMBER,6,true)
	c.draw_polyline(PackedVector2Array([Vector2(-30,6),Vector2(0,-5),Vector2(30,6)]),AMBER,5,true)
	c.draw_line(Vector2(-10,21),Vector2(10,21),AMBER,4,true)

func _training(feet: float) -> void:
	var text := "POLÍGONO      GAS %d %%     %d m" % [state.throttle_pct,roundi(feet*.3048)]
	var info := "INTEGRIDAD  %d / %d      %s" % [state.hp,state.max_hp,"EMCON" if state.emcon else "ACTIVO"]
	var help := "{toggle_help}  Ayuda    "
	help += "Mantené para volver" if state.use_pad else "{ui_cancel}  Volver"
	if not state.assisted:
		help += "   %+d m/s" % roundi(state.vertical_mps)
	_polygon.present([text,info,help])
	_loads.present(["FIJADO  %.0f m" % state.lock_dist_m if state.lock_valid else "SIN FIJAR",state.bombs,state.exocets])

func _paint_polygon(c: DrawLayer, text: String, info: String, help: String) -> void:
	c.draw_rect(Rect2(36,32,518,136),DARK)
	c.draw_string(NUM,Vector2(57,69),text,HORIZONTAL_ALIGNMENT_LEFT,-1,23,WHITE)
	c.draw_string(NUM,Vector2(57,109),info,HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
	ControlGlyphs.line(c,FACE,Vector2(57,148),help,22,WHITE,476)

func _paint_loads(c: DrawLayer, lock: String, bombs: int, missiles: int) -> void:
	var corner := c.size-Vector2(350,202)
	c.draw_rect(Rect2(corner,Vector2(322,154)),DARK)
	c.draw_string(NUM,corner+Vector2(22,40),lock,HORIZONTAL_ALIGNMENT_LEFT,-1,23,AMBER)
	c.draw_string(NUM,corner+Vector2(22,85),"BOMBAS        %02d" % bombs,HORIZONTAL_ALIGNMENT_LEFT,-1,24,WHITE)
	c.draw_string(NUM,corner+Vector2(22,125),"MISILES       %02d" % missiles,HORIZONTAL_ALIGNMENT_LEFT,-1,24,WHITE)

func _guidance(feet: float) -> void:
	var left := size.x - 553.0
	var turn := state.target_bearing_deg
	var below := feet <= state.observe_ft
	var pull := "{pitch_up}" if state.inverted else "{pitch_down}"
	var push := "{pitch_down}" if state.inverted else "{pitch_up}"
	if state.sortie_leg == Sortie.Leg.FREE_FLIGHT:
		_test_flight(left)
		_warning(left,feet,pull)
		return
	if state.sortie_leg == Sortie.Leg.REFUEL:
		_refuel(pull,push)
		return
	if state.naval:
		return
	if state.store_capacity > 0:
		_arms.present([state.store_label,state.store_capacity,state.bombs,state.gun_rounds])
	var title := "FORMACIÓN" if state.tanker_ahead else "INGRESO"
	var hint := "Mantené el rumbo"
	var leg := state.sortie_leg
	match leg:
		Sortie.Leg.DESCENT, Sortie.Leg.CALL, Sortie.Leg.CHOICE, Sortie.Leg.WAIT, Sortie.Leg.IDENTIFY:
			title = "OBSERVACIÓN" if below else "DESCENSO"
			if below and state.strike:
				title = "APROXIMACIÓN"
			hint = "Nivelá y observá el buque" if below else "%s   Bajá de %d pies" % [push,state.observe_ft]
			if state.release_pitch or (below and state.vertical_mps < -3.0):
				hint = "Soltá para nivelar" if state.assisted else pull+"   Levantá el morro"
			elif not state.assisted and state.vertical_mps < -8.0:
				hint = "Soltá y vigilá la altura"
		Sortie.Leg.FIRST:
			title = "PRIMERA PASADA"
			hint = "{campaign_bomb}   Soltar o pasar de largo" if state.bombs else "Seguí al este con la sección"
		Sortie.Leg.EAST:
			title = "RUMBO AL ESTE"
			hint = "Mantené el rumbo hasta la costa"
		Sortie.Leg.SECOND:
			title = "SEGUNDA PASADA"
			hint = "{campaign_cannon}   Ráfaga o pasar de largo" if state.gun_rounds else "Seguí al oeste"
		Sortie.Leg.PRACTICE:
			title = "ARMAMENTO"
			var drop := "{campaign_bomb}"
			var burst := "{campaign_cannon}"
			hint = drop+"   Soltar      "+burst+"   Ráfaga"
			if state.bombs == 0:
				hint = burst+"   Mantener para disparar" if state.gun_rounds else "Sin munición"
		Sortie.Leg.RETURN:
			title = "REGRESO"
			hint = "%s   Subí a %d pies" % [pull,state.home_ft] if feet < state.home_ft else "Reunite con la sección"
			if state.assisted and state.vertical_mps > 55.0:
				hint = "Soltá para nivelar"
	var course := "EN RUMBO"
	var lesson := state.lesson
	if lesson:
		match lesson.task:
			FlightLesson.Task.BANK_AND_LEVEL:
				title = lesson.title.to_upper()
				hint = "{roll_left} o {roll_right}   Incliná %d°" % lesson.minimum
				if state.banked:
					hint = "Soltá y nivelá las alas" if state.assisted else "Toque opuesto y nivelá"
			FlightLesson.Task.THROTTLE:
				title = lesson.title.to_upper()
				var buttons := "{throttle_up} {throttle_down}"
				hint = "%s   Gas entre %d y %d %%" % [buttons,lesson.minimum,lesson.maximum]
			FlightLesson.Task.LOW_PASS:
				if not state.release_pitch and absf(state.vertical_mps) < 4.:
					if state.alt_m < lesson.minimum:
						hint = "%s   Subí a %d pies" % [pull,ceili(lesson.minimum/.3048)]
					elif state.alt_m <= lesson.maximum:
						title = lesson.title.to_upper()
						hint = "Sostené la altura  %d s" % ceili(lesson.hold_s)
					else:
						hint = "%s   Bajá de %d pies" % [push,floori(lesson.maximum/.3048)]
		if state.lesson_progress >= 1. and not state.release_pitch:
			hint = "Bien. Mantené el rumbo"
	if state.can_look and below and not state.strike and not state.release_pitch:
		title = "CONTACTO"
		hint = "Buscá las grúas del buque" if state.observing else "Mantené {observe_contact} para mirar"
	var power := "GAS  %d %%" % state.throttle_pct
	if not state.assisted:
		power = "%+d m/s  GAS %d %%" % [roundi(state.vertical_mps), state.throttle_pct]
	if state.off_horizon() and not state.release_pitch:
		course = "EN VERTICAL" if absf(state.pitch_deg) > 60.0 else "INVERTIDO"
		hint = "Vigilá la altura"
	elif state.strike and leg in [Sortie.Leg.FIRST, Sortie.Leg.SECOND] and (state.can_look or state.target_dist_m < 350.):
		var view := "{observe_contact}"
		course = "SEGUÍ DERECHO" if not state.can_look else view + ("   SOLTAR" if state.observing else "   MIRAR")
	elif absf(turn)>4.0:
		course = ("DERECHA  %d°  →" if turn>0 else "←  IZQUIERDA  %d°") % roundi(absf(turn))
		if not state.release_pitch and (absf(turn)>26 or (leg == Sortie.Leg.RETURN and feet >= state.home_ft)):
			if absf(state.bank_deg) > 24 and state.bank_deg * turn < 0:
				hint = pull+"   Tirá suavemente"
			else:
				hint = ("{roll_right}" if turn>0 else "{roll_left}")+"   Incliná y tirá  "+pull
	elif leg == Sortie.Leg.RETURN and absf(state.bank_deg) > 18.0:
		hint = "Soltá para nivelar" if state.assisted else "Nivelá las alas"
	if leg == Sortie.Leg.PRACTICE:
		var follow := "{observe_contact}"
		var finish := "{finish_practice}"
		var help := "Mantené %s para ver" % follow
		if state.watching_load:
			help = "Soltá %s para volver" % follow
		elif state.bombs == 0:
			help = "{toggle_camera}   Cambiar vista"
		_practice.present([ceili(state.practice_left),help,finish+"   Terminar y ver parte"])
		if state.watching_load:
			title = "SOPORTE" if state.bombs else "SUELTA"
			hint = "{campaign_bomb}   Soltar las bombas" if state.bombs else "Seguís al mando del avión"
		course = "BLANCO DE PRUEBA"
	if leg == Sortie.Leg.DONE:
		if state.strike:
			return
		title = "FUEGO AMIGO"
		hint = "Misión fallida"
		course = "CESE DE FUEGO"
	_brief.present([left,title,hint])
	if lesson:
		_lesson.present([left,state.lesson_progress])
	_range.present([left,"%.1f KM" % (state.target_dist_m/1000)])
	_course.present([left,course,power])
	if leg in [Sortie.Leg.CHOICE,Sortie.Leg.IDENTIFY]:
		var available := leg == Sortie.Leg.CHOICE or state.can_identify
		var call := "Informá lo que ves" if leg == Sortie.Leg.CHOICE else "Se distingue el mercante" if available else "Acercate y mantené la altura indicada"
		if state.sight > 0. and not available:
			call = "Mantené el buque a la vista"
			_seen.present([state.sight])
		_choice.present(["Esperar" if leg == Sortie.Leg.CHOICE else "Mercante",available,call])
	_warning(left,feet,pull)

func _paint_practice(c: DrawLayer, seconds: int, help: String, finish: String) -> void:
	c.draw_rect(Rect2(60,48,473,142),DARK)
	c.draw_string(NUM,Vector2(86,84),"PRÁCTICA     /     %02d s" % seconds,HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
	ControlGlyphs.line(c,FACE,Vector2(86,129),help,29,WHITE,423)
	ControlGlyphs.line(c,NUM,Vector2(86,169),finish,22,Color("#b8dcef"),423)

func _paint_brief(c: DrawLayer, left: float, title: String, hint: String) -> void:
	c.draw_rect(Rect2(left,48,493,142),DARK)
	c.draw_rect(Rect2(left,48,5,142),AMBER)
	c.draw_string(NUM,Vector2(left+28,84),title,HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
	ControlGlyphs.line(c,FACE,Vector2(left+28,129),hint,30,WHITE,441)

func _paint_lesson(c: DrawLayer, left: float, progress: float) -> void:
	c.draw_rect(Rect2(left,185,493,5),Color("#455565"))
	c.draw_rect(Rect2(left,185,493*progress,5),AMBER)

func _paint_range(c: DrawLayer, left: float, text: String) -> void:
	c.draw_string(NUM,Vector2(left+244,84),text,HORIZONTAL_ALIGNMENT_RIGHT,220,23,WHITE)

func _paint_course(c: DrawLayer, left: float, course: String, power: String) -> void:
	var gap := 416. - NUM.get_string_size(power,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	ControlGlyphs.line(c,NUM,Vector2(left+28,169),course,23,Color("#b8dcef"),gap)
	c.draw_string(NUM,Vector2(left+204,169),power,HORIZONTAL_ALIGNMENT_RIGHT,260,22,WHITE)

func _paint_choice(c: DrawLayer, opt: String, available: bool, call: String) -> void:
	var k := Vector2(c.size.x*.5,86)
	c.draw_rect(Rect2(k-Vector2(344,38),Vector2(688,126)),DARK)
	c.draw_string(FACE,k-Vector2(338,-5),call,HORIZONTAL_ALIGNMENT_CENTER,676,29,WHITE)
	ControlGlyphs.line(c,FACE,k+Vector2(-310,60),"{reply_first}   Sin confirmar",30,AMBER,314)
	ControlGlyphs.line(c,FACE,k+Vector2(35,60),"{reply_second}   "+opt,30,AMBER if available else Color("#adb3b9"),291)

func _paint_seen(c: DrawLayer, sight: float) -> void:
	c.draw_rect(Rect2(c.size.x*.5-344,170,688*sight,4),AMBER)

## Mantener libre el centro de la pantalla. La marca de la palanca se
## adelanta a la barra de la turbina durante un cambio de régimen.
func _test_flight(left: float) -> void:
	var seconds := int(state.mission_time_s)
	_trial.present([left,"%02d:%02d" % [seconds/60,seconds%60],
		"%03d kt    %+.1f G    %+d m/s" % [roundi(state.speed_kn),state.g_load,roundi(state.vertical_mps)],
		state.throttle_pct,snappedf(state.engine_pct,.01)])

func _paint_trial(c: DrawLayer, left: float, time: String, numbers: String, gas: float, engine: float) -> void:
	c.draw_set_transform(Vector2(left,48))
	c.draw_rect(Rect2(0,0,493,142),DARK)
	c.draw_rect(Rect2(0,0,5,142),AMBER)
	c.draw_string(NUM,Vector2(26,35),"VUELO DE PRUEBA",HORIZONTAL_ALIGNMENT_LEFT,-1,21,AMBER)
	c.draw_string(NUM,Vector2(303,35),time,HORIZONTAL_ALIGNMENT_RIGHT,164,21,WHITE)
	c.draw_string(NUM,Vector2(26,76),numbers,HORIZONTAL_ALIGNMENT_LEFT,-1,25,WHITE)
	c.draw_string(NUM,Vector2(26,119),"GAS %3d %%" % roundi(gas),HORIZONTAL_ALIGNMENT_LEFT,-1,21,WHITE)
	c.draw_rect(Rect2(170,104,294,12),Color("#364451"))
	c.draw_rect(Rect2(170,104,2.94*engine,12),Color("#a3d3ed"))
	var at := 170.+2.94*gas
	c.draw_line(Vector2(at,99),Vector2(at,121),AMBER,4)

func _warning(left: float, feet: float, pull: String) -> void:
	var warning := ""
	if state.is_flameout:
		warning = "SIN COMBUSTIBLE"
	elif state.is_fuel_low:
		warning = "RESERVA BAJA"
	if state.is_overspeed:
		warning = "EXCESO DE VELOCIDAD"
	if state.stall_warning:
		warning = "PÉRDIDA"
	if feet < 134:
		warning = "¡ALTURA!    "+pull+"   SUBÍ"
	if warning != "":
		_alert.present([left,warning])

func _paint_alert(c: DrawLayer, left: float, warning: String) -> void:
	c.draw_rect(Rect2(left,196,493,60),Color("#812e20"))
	ControlGlyphs.line(c,FACE,Vector2(left+18,236),warning,29,WHITE,457,HORIZONTAL_ALIGNMENT_CENTER)

## Indicador de práctica inspirado en el tablero. Contador de rodillos,
## lámparas de carga y dos tornillos, con las mismas tintas de las esferas.
func _paint_arms(c: DrawLayer, label: String, capacity: int, bombs: int, rounds: int) -> void:
	var p := Vector2(c.size.x-306.,c.size.y-171.)
	c.draw_rect(Rect2(p-Vector2(4,4),Vector2(274,151)),Color("#090f13"))
	c.draw_rect(Rect2(p,Vector2(266,143)),Color("#272e31"))
	c.draw_rect(Rect2(p,Vector2(266,143)),Color("#596267"),false,2.)
	for x in [15.,251.]:
		for y in [14.,129.]:
			var bolt := p+Vector2(x,y)
			c.draw_circle(bolt,5.,Color("#838885"))
			c.draw_line(bolt-Vector2(3,2),bolt+Vector2(3,2),INK,2.)
	c.draw_string(NUM,p+Vector2(31,46),label,HORIZONTAL_ALIGNMENT_LEFT,84,22,WHITE)
	var count := mini(5,capacity)
	for i in count:
		var lamp := p+Vector2(125.+101.*(i+.5)/count,38.)
		c.draw_circle(lamp,13.,Color("#636867"))
		c.draw_circle(lamp,11.,INK)
		c.draw_circle(lamp,8.,AMBER if i < bombs else Color("#503c29"))
		if i < bombs:
			c.draw_circle(lamp-Vector2(2,2),3.,WHITE)
	c.draw_line(p+Vector2(20,70),p+Vector2(246,70),Color("#5e686c"),1.5)
	c.draw_string(NUM,p+Vector2(31,113),"CAÑÓN",HORIZONTAL_ALIGNMENT_LEFT,-1,22,WHITE)
	var digits := "%03d" % clampi(rounds,0,999)
	for i in 3:
		var origin := p+Vector2(122+36*i,82)
		c.draw_rect(Rect2(origin,Vector2(33,43)),Color("#0b1013"))
		c.draw_string(NUM,origin+Vector2(0,32),digits[i],HORIZONTAL_ALIGNMENT_CENTER,33,30,WHITE if rounds else AMBER)
		c.draw_line(origin+Vector2(0,22),origin+Vector2(33,22),Color("#32332f88"),2.)

func _refuel(pull: String, push: String) -> void:
	var e := state.refuel_error
	var phase := state.refuel_phase
	var gas := state.throttle_pct
	var increase := "{throttle_up}"
	var reduce := "{throttle_down}"
	var side := "{roll_left}" if e.z<0. else "{roll_right}"
	var align := Vector2(e.z,-e.y)
	var shift := align.length()
	var status := "APROXIMACIÓN"
	var cue := "Sostené el rumbo"
	var tone := AMBER
	var lamp := 0
	match phase:
		RefuelFlight.Phase.JOIN:
			status = "MANGUERA DERECHA"
			cue = "Formá detrás del Hércules"
			if state.target_dist_m < 260.:
				cue = "Centrá la cruz con toques suaves"
		RefuelFlight.Phase.APPROACH:
			if gas < 38:
				cue = increase+"   Subí a medio gas"
			elif gas > 65:
				cue = reduce+"   Bajá a medio gas"
			elif shift > state.basket_radius*.83:
				cue = (pull+"   Subí un poco" if e.y>0. else push+"   Bajá un poco") if absf(e.y)>absf(e.z) else side+("   A la izquierda" if e.z<0. else "   A la derecha")
			else:
				cue = "Centrada. Avanzá suave"
		RefuelFlight.Phase.TRANSFER:
			status = "CARGANDO"
			tone = Color("#92ebb4")
			lamp = 1
			cue = "Mantené la posición"
			if gas < 36 or gas > 68:
				cue = (increase if gas<36 else reduce)+"   Volvé a medio gas"
			elif shift > state.basket_radius*1.5:
				cue = ((pull if e.y>0 else push) if absf(e.y)>absf(e.z) else side)+"   Corregí suave"
		RefuelFlight.Phase.RECOVER:
			status = "SIN CONTACTO"
			lamp = 2
			tone = Color("#ff9a83")
			cue = "Soltá y volvé a alinear"
		RefuelFlight.Phase.FULL:
			status = "CARGA COMPLETA"
			lamp = 2
			cue = reduce+"   Reducí para salir"
		RefuelFlight.Phase.DEPART:
			status = "SEPARACIÓN"
			lamp = 2
			cue = "Prepará el descenso" if gas>=45 else increase+"   Volvé a medio gas"
	if phase == RefuelFlight.Phase.JOIN or phase == RefuelFlight.Phase.RECOVER:
		if gas > 65 or gas < 38:
			cue = (increase if gas<38 else reduce)+"   Gas al 50 %"
	# Agujas cruzadas. Cada una indica hacia dónde mover el morro. El
	# círculo corresponde a la tolerancia de captura de este perfil.
	_drogue.present()
	var aim := align.limit_length(1.6*state.basket_radius)*17./state.basket_radius
	aim += align.normalized()*24.*smoothstep(state.basket_radius*1.6,4.,shift)
	_cross.present([aim.snappedf(1./32.),tone])
	var meters := "%.1f m" % maxf(0.,e.x) if e.x<10. else "%d m" % roundi(e.x)
	var data := "GAS %02d %%  %s  %+.1f m/s" % [gas,meters,state.closure_mps]
	if phase in [RefuelFlight.Phase.FULL,RefuelFlight.Phase.TRANSFER,RefuelFlight.Phase.RECOVER,RefuelFlight.Phase.DEPART]:
		data = "GAS %02d %%     CARGA %d %%" % [gas,floori(state.refuel_fraction*100.)]
	_fueling.present([state.refuel_call+"   /   "+status,tone,cue,lamp])
	_flow.present([data,snappedf(state.refuel_fraction,1./2048.)])

const DROGUE := Vector2(92.,90.)

func _paint_drogue(c: DrawLayer) -> void:
	c.draw_set_transform(Vector2(c.size.x-615.,41.))
	c.draw_rect(Rect2(0,0,566,181),INK)
	c.draw_rect(Rect2(3,3,560,175),Color("#303a40"))
	c.draw_rect(Rect2(6,6,554,169),DARK)
	c.draw_circle(DROGUE,76,Color("#647077"),true,-1,true)
	c.draw_circle(DROGUE,73,INK,true,-1,true)
	c.draw_circle(DROGUE,66,Color("#222b2d"),true,-1,true)
	for i in 24:
		var v := Vector2.UP.rotated(i*TAU/24.)
		c.draw_line(DROGUE+v*64.,DROGUE+v*(52. if i%6==0 else 59.),WHITE,2.,true)
	c.draw_circle(DROGUE,17.,Color("#c1bca6"),false,2.,true)

func _paint_cross(c: DrawLayer, aim: Vector2, tone: Color) -> void:
	c.draw_set_transform(Vector2(c.size.x-615.,41.))
	c.draw_line(DROGUE+Vector2(aim.x,-43.),DROGUE+Vector2(aim.x,43.),tone,3.,true)
	c.draw_line(DROGUE+Vector2(-43.,aim.y),DROGUE+Vector2(43.,aim.y),tone,3.,true)
	c.draw_circle(DROGUE,3.,WHITE)

func _paint_fueling(c: DrawLayer, status: String, tone: Color, cue: String, lamp: int) -> void:
	c.draw_set_transform(Vector2(c.size.x-615.,41.))
	c.draw_string(NUM,Vector2(188,41),status,HORIZONTAL_ALIGNMENT_LEFT,359,21,tone)
	ControlGlyphs.line(c,FACE,Vector2(188,89),cue,25,WHITE,356)
	for k in 3:
		var pos := Vector2(198+24*k,154)
		var lens: Color = [AMBER,Color("#71f794"),Color("#ff6648")][k]
		c.draw_circle(pos,9.,Color("#454744"),true,-1,true)
		c.draw_circle(pos,7.,lens if k==lamp else lens.darkened(.81),true,-1,true)

func _paint_flow(c: DrawLayer, data: String, fraction: float) -> void:
	c.draw_set_transform(Vector2(c.size.x-615.,41.))
	c.draw_string(NUM,Vector2(188,131),data,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color("#d0ddd9"))
	c.draw_rect(Rect2(271,151,264,6),Color("#455565"))
	c.draw_rect(Rect2(271,151,264*fraction,6),WHITE)
