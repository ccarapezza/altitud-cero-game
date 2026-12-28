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

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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
	queue_redraw()

func _needle(c: Vector2, value: float, radius: float) -> void:
	var direction := Vector2.UP.rotated(deg_to_rad(value))
	var side := direction.orthogonal()
	var point := c + direction * radius
	draw_line(c - 16*direction + Vector2(2,3),point + Vector2(2,3),Color("#00000088"),7,true)
	draw_colored_polygon(PackedVector2Array([c-16*direction-4*side,point-14*direction-4*side,point,
		point-14*direction+4*side,c-16*direction+4*side]),WHITE)
	draw_circle(c,10,INK,true,-1,true)
	draw_circle(c,6,Color("#77776a"),true,-1,true)

func _attitude(c: Vector2) -> void:
	var radians := deg_to_rad(state.bank_deg)
	var pitch := clampf(state.pitch_deg * 3.4,-90,90)
	var side := Vector2.RIGHT.rotated(radians)
	# La escala y la línea de tierra deben desplazarse juntas al cabecear.
	var down := Vector2.DOWN.rotated(radians)
	var center := c + down * pitch
	draw_circle(c,90,Color("#486f86"),true,-1,true)
	var edge := asin(pitch / 90)
	var ground := PackedVector2Array()
	for i in range(41):
		ground.append(c + Vector2.RIGHT.rotated(radians + lerpf(edge, PI-edge, i/40.0))*90)
	if pitch < 89.98 and pitch > -89.98:
		draw_colored_polygon(ground, Color("#925e3b"))
	elif pitch <= -89.98:
		draw_circle(c,90,Color("#925e3b"))
	for k in range(-4,5):
		var y := pitch + 17*k
		if absf(y)>82:
			continue
		var width := 16.0 if k%2 != 0 else 29.0
		if k == 0:
			width = sqrt(8100.0-y*y)
		draw_line(center+down*17*k-side*width,center+down*17*k+side*width,WHITE,2.8,true)
	for k in [-60,-45,-30,-20,-10,0,10,20,30,45,60]:
		var v := Vector2.UP.rotated(radians+deg_to_rad(k))
		draw_line(c+v*102,c+v*(87 if k%30==0 else 94),WHITE,2.6,true)
	draw_colored_polygon(PackedVector2Array([c-down*101,c-down*85-side*6,c-down*85+side*6]),WHITE)
	for d in [-1,1]:
		var points := PackedVector2Array([c+Vector2(68*d,0),c+Vector2(20*d,0),c+Vector2(20*d,10)])
		draw_polyline(points,INK,10,true)
		draw_polyline(points,AMBER,5,true)
	draw_circle(c,7,INK)
	draw_circle(c,3,AMBER)

func _draw() -> void:
	if not state:
		return
	if state.boresight_on_screen and not instruments_only and state.sortie_leg != Sortie.Leg.DONE:
		draw_circle(state.boresight_screen,10.,DARK,false,3.,true)
		draw_circle(state.boresight_screen,10.,AMBER,false,1.3,true)
		draw_circle(state.boresight_screen,1.8,AMBER)
		if state.store_capacity > 0:
			for i in 4:
				var dir := Vector2.RIGHT.rotated(i*PI*.5)
				draw_line(state.boresight_screen+dir*15.,state.boresight_screen+dir*24.,AMBER,2.,true)
	var scale_factor := 1.14 if state.large_panel or state.in_cockpit else .985
	var origin := Vector2(size.x*.5 - 576*scale_factor, size.y-264*scale_factor)
	draw_set_transform(origin,0,Vector2.ONE*scale_factor)
	draw_texture_rect(BASE,Rect2(0,0,1152,264),false)
	var feet := state.alt_m / .3048
	draw_string(NUM,Vector2(784,171),"%04d" % roundi(feet),HORIZONTAL_ALIGNMENT_CENTER,68,20 if feet>=9999.5 else 24,WHITE)
	_needle(Vector2(128,166),state.fuel_pct*2.7-135,75)
	_needle(Vector2(334,143),clampf(state.speed_kn,0,600)*.5-150,93)
	_needle(Vector2(818,143),feet*.36,92)
	_attitude(Vector2(576,131))
	var c := Vector2(1024,166)
	draw_set_transform(origin+c*scale_factor,-state.heading_rad,Vector2.ONE*scale_factor)
	draw_texture_rect(ROSE,Rect2(-80,-80,160,160),false)
	draw_set_transform(origin+c*scale_factor,0,Vector2.ONE*scale_factor)
	draw_colored_polygon(PackedVector2Array([Vector2(-6,-77),Vector2(6,-77),Vector2(0,-63)]),AMBER)
	draw_line(Vector2(0,-31),Vector2(0,28),AMBER,6,true)
	draw_polyline(PackedVector2Array([Vector2(-30,6),Vector2(0,-5),Vector2(30,6)]),AMBER,5,true)
	draw_line(Vector2(-10,21),Vector2(10,21),AMBER,4,true)
	draw_set_transform(Vector2.ZERO)
	if instruments_only:
		return
	if state.mission_on:
		_training(feet)
	else:
		_guidance(feet)

func _training(feet: float) -> void:
	var text := "POLÍGONO      GAS %d %%     %d m" % [state.throttle_pct,roundi(feet*.3048)]
	var info := "INTEGRIDAD  %d / %d      %s" % [state.hp,state.max_hp,"EMCON" if state.emcon else "ACTIVO"]
	var help := "{toggle_help}  Ayuda    "
	help += "Mantené para volver" if state.use_pad else "{ui_cancel}  Volver"
	if not state.assisted:
		help += "   %+d m/s" % roundi(state.vertical_mps)
	draw_rect(Rect2(36,32,518,136),DARK)
	draw_string(NUM,Vector2(57,69),text,HORIZONTAL_ALIGNMENT_LEFT,-1,23,WHITE)
	draw_string(NUM,Vector2(57,109),info,HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
	ControlGlyphs.line(self,FACE,Vector2(57,148),help,22,WHITE,476)
	var corner := size-Vector2(350,202)
	draw_rect(Rect2(corner,Vector2(322,154)),DARK)
	var lock := "FIJADO  %.0f m" % state.lock_dist_m if state.lock_valid else "SIN FIJAR"
	draw_string(NUM,corner+Vector2(22,40),lock,HORIZONTAL_ALIGNMENT_LEFT,-1,23,AMBER)
	draw_string(NUM,corner+Vector2(22,85),"BOMBAS        %02d" % state.bombs,HORIZONTAL_ALIGNMENT_LEFT,-1,24,WHITE)
	draw_string(NUM,corner+Vector2(22,125),"MISILES       %02d" % state.exocets,HORIZONTAL_ALIGNMENT_LEFT,-1,24,WHITE)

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
		_armament()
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
		draw_rect(Rect2(60,48,473,142),DARK)
		draw_string(NUM,Vector2(86,84),"PRÁCTICA     /     %02d s" % ceili(state.practice_left),HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
		ControlGlyphs.line(self,FACE,Vector2(86,129),help,29,WHITE,423)
		ControlGlyphs.line(self,NUM,Vector2(86,169),finish+"   Terminar y ver parte",22,Color("#b8dcef"),423)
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
	draw_rect(Rect2(left,48,493,142),DARK)
	draw_rect(Rect2(left,48,5,142),AMBER)
	if lesson:
		draw_rect(Rect2(left,185,493,5),Color("#455565"))
		draw_rect(Rect2(left,185,493*state.lesson_progress,5),AMBER)
	draw_string(NUM,Vector2(left+28,84),title,HORIZONTAL_ALIGNMENT_LEFT,-1,22,AMBER)
	draw_string(NUM,Vector2(left+244,84),"%.1f KM" % (state.target_dist_m/1000),HORIZONTAL_ALIGNMENT_RIGHT,220,23,WHITE)
	ControlGlyphs.line(self,FACE,Vector2(left+28,129),hint,30,WHITE,441)
	var gap := 416. - NUM.get_string_size(power,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x
	ControlGlyphs.line(self,NUM,Vector2(left+28,169),course,23,Color("#b8dcef"),gap)
	draw_string(NUM,Vector2(left+204,169),power,HORIZONTAL_ALIGNMENT_RIGHT,260,22,WHITE)
	if leg in [Sortie.Leg.CHOICE,Sortie.Leg.IDENTIFY]:
		var opt := "Esperar" if leg == Sortie.Leg.CHOICE else "Mercante"
		var available := leg == Sortie.Leg.CHOICE or state.can_identify
		var k := Vector2(size.x*.5,86)
		draw_rect(Rect2(k-Vector2(344,38),Vector2(688,126)),DARK)
		var call := "Informá lo que ves" if leg == Sortie.Leg.CHOICE else "Se distingue el mercante" if available else "Acercate y mantené la altura indicada"
		if state.sight > 0. and not available:
			call = "Mantené el buque a la vista"
			draw_rect(Rect2(k+Vector2(-344,84),Vector2(688*state.sight,4)),AMBER)
		draw_string(FACE,k-Vector2(338,-5),call,HORIZONTAL_ALIGNMENT_CENTER,676,29,WHITE)
		ControlGlyphs.line(self,FACE,k+Vector2(-310,60),"{reply_first}   Sin confirmar",30,AMBER,314)
		ControlGlyphs.line(self,FACE,k+Vector2(35,60),"{reply_second}   "+opt,30,AMBER if available else Color("#adb3b9"),291)
	_warning(left,feet,pull)

## Mantener libre el centro de la pantalla. La marca de la palanca se
## adelanta a la barra de la turbina durante un cambio de régimen.
func _test_flight(left: float) -> void:
	var seconds := int(state.mission_time_s)
	draw_set_transform(Vector2(left,48))
	draw_rect(Rect2(0,0,493,142),DARK)
	draw_rect(Rect2(0,0,5,142),AMBER)
	draw_string(NUM,Vector2(26,35),"VUELO DE PRUEBA",HORIZONTAL_ALIGNMENT_LEFT,-1,21,AMBER)
	draw_string(NUM,Vector2(303,35),"%02d:%02d" % [seconds/60,seconds%60],HORIZONTAL_ALIGNMENT_RIGHT,164,21,WHITE)
	draw_string(NUM,Vector2(26,76),"%03d kt    %+.1f G    %+d m/s" % [roundi(state.speed_kn),state.g_load,roundi(state.vertical_mps)],HORIZONTAL_ALIGNMENT_LEFT,-1,25,WHITE)
	draw_string(NUM,Vector2(26,119),"GAS %3d %%" % roundi(state.throttle_pct),HORIZONTAL_ALIGNMENT_LEFT,-1,21,WHITE)
	draw_rect(Rect2(170,104,294,12),Color("#364451"))
	draw_rect(Rect2(170,104,2.94*state.engine_pct,12),Color("#a3d3ed"))
	var at := 170.+2.94*state.throttle_pct
	draw_line(Vector2(at,99),Vector2(at,121),AMBER,4)
	draw_set_transform(Vector2.ZERO)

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
		draw_rect(Rect2(left,196,493,60),Color("#812e20"))
		ControlGlyphs.line(self,FACE,Vector2(left+18,236),warning,29,WHITE,457,HORIZONTAL_ALIGNMENT_CENTER)

## Indicador de práctica inspirado en el tablero. Contador de rodillos,
## lámparas de carga y dos tornillos, con las mismas tintas de las esferas.
func _armament() -> void:
	var p := Vector2(size.x-306.,size.y-171.)
	draw_rect(Rect2(p-Vector2(4,4),Vector2(274,151)),Color("#090f13"))
	draw_rect(Rect2(p,Vector2(266,143)),Color("#272e31"))
	draw_rect(Rect2(p,Vector2(266,143)),Color("#596267"),false,2.)
	for x in [15.,251.]:
		for y in [14.,129.]:
			var bolt := p+Vector2(x,y)
			draw_circle(bolt,5.,Color("#838885"))
			draw_line(bolt-Vector2(3,2),bolt+Vector2(3,2),INK,2.)
	draw_string(NUM,p+Vector2(31,46),state.store_label,HORIZONTAL_ALIGNMENT_LEFT,84,22,WHITE)
	var count := mini(5,state.store_capacity)
	for i in count:
		var lamp := p+Vector2(125.+101.*(i+.5)/count,38.)
		draw_circle(lamp,13.,Color("#636867"))
		draw_circle(lamp,11.,INK)
		draw_circle(lamp,8.,AMBER if i < state.bombs else Color("#503c29"))
		if i < state.bombs:
			draw_circle(lamp-Vector2(2,2),3.,WHITE)
	draw_line(p+Vector2(20,70),p+Vector2(246,70),Color("#5e686c"),1.5)
	draw_string(NUM,p+Vector2(31,113),"CAÑÓN",HORIZONTAL_ALIGNMENT_LEFT,-1,22,WHITE)
	var digits := "%03d" % clampi(state.gun_rounds,0,999)
	for i in 3:
		var origin := p+Vector2(122+36*i,82)
		draw_rect(Rect2(origin,Vector2(33,43)),Color("#0b1013"))
		draw_string(NUM,origin+Vector2(0,32),digits[i],HORIZONTAL_ALIGNMENT_CENTER,33,30,WHITE if state.gun_rounds else AMBER)
		draw_line(origin+Vector2(0,22),origin+Vector2(33,22),Color("#32332f88"),2.)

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
	var origin := Vector2(size.x-615.,41.)
	draw_set_transform(origin)
	draw_rect(Rect2(0,0,566,181),INK)
	draw_rect(Rect2(3,3,560,175),Color("#303a40"))
	draw_rect(Rect2(6,6,554,169),DARK)
	var c := Vector2(92.,90.)
	draw_circle(c,76,Color("#647077"),true,-1,true)
	draw_circle(c,73,INK,true,-1,true)
	draw_circle(c,66,Color("#222b2d"),true,-1,true)
	for i in 24:
		var v := Vector2.UP.rotated(i*TAU/24.)
		draw_line(c+v*64.,c+v*(52. if i%6==0 else 59.),WHITE,2.,true)
	draw_circle(c,17.,Color("#c1bca6"),false,2.,true)
	var aim := align.limit_length(1.6*state.basket_radius)*17./state.basket_radius
	aim += align.normalized()*24.*smoothstep(state.basket_radius*1.6,4.,shift)
	draw_line(c+Vector2(aim.x,-43.),c+Vector2(aim.x,43.),tone,3.,true)
	draw_line(c+Vector2(-43.,aim.y),c+Vector2(43.,aim.y),tone,3.,true)
	draw_circle(c,3.,WHITE)
	draw_string(NUM,Vector2(188,41),state.refuel_call+"   /   "+status,HORIZONTAL_ALIGNMENT_LEFT,359,21,tone)
	ControlGlyphs.line(self,FACE,Vector2(188,89),cue,25,WHITE,356)
	var meters := "%.1f m" % maxf(0.,e.x) if e.x<10. else "%d m" % roundi(e.x)
	var data := "GAS %02d %%  %s  %+.1f m/s" % [gas,meters,state.closure_mps]
	if phase in [RefuelFlight.Phase.FULL,RefuelFlight.Phase.TRANSFER,RefuelFlight.Phase.RECOVER,RefuelFlight.Phase.DEPART]:
		data = "GAS %02d %%     CARGA %d %%" % [gas,floori(state.refuel_fraction*100.)]
	draw_string(NUM,Vector2(188,131),data,HORIZONTAL_ALIGNMENT_LEFT,-1,21,Color("#d0ddd9"))
	for k in 3:
		var pos := Vector2(198+24*k,154)
		var lens: Color = [AMBER,Color("#71f794"),Color("#ff6648")][k]
		draw_circle(pos,9.,Color("#454744"),true,-1,true)
		draw_circle(pos,7.,lens if k==lamp else lens.darkened(.81),true,-1,true)
	draw_rect(Rect2(271,151,264,6),Color("#455565"))
	draw_rect(Rect2(271,151,264*state.refuel_fraction,6),WHITE)
	draw_set_transform(Vector2.ZERO)
