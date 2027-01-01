class_name CampaignMenu
extends Control
## La navegación utiliza botones nativos. Las páginas cambian sin cargar otra escena.
signal selected(action: StringName)
signal highlighted
signal preview_requested(data: MissionDef)

const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const TEXT := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const PAPER := Color("#f4efdd")
const AMBER := Color("#ffc073")
const ICE := Color("#bcdae8")
const INK := Color("#0a161f")
const OPTIONS := {
	&"assist":"Mandos asistidos", &"invert":"Invertir cabeceo", &"large":"Instrumentos grandes",
	&"subtitles":"Subtítulos", &"faces":"Retratos de radio", &"voice":"Voces", &"reduced":"Reducir movimiento"
}

var page: StringName
var departures: Array[MissionDef] = []
var column: Control
var shade := GradientTexture2D.new()
var buttons: Array[Button] = []
var use_pad: bool:
	get: return Bindings.use_pad
var _choice := StringName()
var _actions: Array[StringName] = []
var editor: ControlsEditor
var _group := 0
var _help_rows := []
var _airframe: Label
var _wide := false
var memory_index := 0
var sheet: AircraftSheet
var deck: BriefingDeck

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	shade.gradient = Gradient.new()
	shade.width = 512
	shade.height = 4
	shade.gradient.offsets = PackedFloat32Array([0,.26,.49,.73,1])
	shade.gradient.colors = PackedColorArray([Color("#05111cf9"),Color("#081722df"),Color("#0e202b80"),Color("#1422310b"),Color("#0b192316")])
	column = Control.new()
	column.size = Vector2(880,1080)
	add_child(column)
	Bindings.changed.connect(queue_redraw)
	resized.connect(_layout)
	hidden.connect(_close_sheet)
	_layout()

func _close_sheet() -> void:
	if deck:
		remove_child(deck)
		deck.queue_free()
		deck = null
	if sheet:
		remove_child(sheet)
		sheet.queue_free()
		sheet = null

func _layout() -> void:
	if sheet:
		column.position = (size-AircraftSheet.PAGE)*.5
	else:
		column.position = Vector2(maxf(92.,size.x*.073),(size.y-1080)*.5)
	if _airframe:
		_airframe.position = size-Vector2(770,83)
	queue_redraw()

func _draw() -> void:
	if sheet or deck:
		return
	var w := size.x
	if _wide:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#0815205a"))
		w = maxf(size.x,2360.)
	draw_texture_rect(shade,Rect2(0,0,w,size.y),false)
	draw_rect(Rect2(0,size.y-111,size.x,111),Color("#08141db8"))
	draw_line(Vector2(0,size.y-111),Vector2(size.x,size.y-111),Color("#d5dccc4a"),2)
	var at := Vector2(column.position.x,size.y-47)
	var nav := "{ui_up} {ui_down}   Mover       {ui_accept}   Elegir       {ui_cancel}   Volver"
	if editor:
		nav = editor.navigation()
		ControlGlyphs.line(self,TEXT,at,nav,24,ICE,1090)
	elif page == &"home":
		# Se pueden descubrir ambos esquemas sin tocar primero el joystick.
		ControlGlyphs.line(self,TEXT,at,nav,22,ICE,515,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.KEYBOARD)
		draw_line(at+Vector2(545,-31),at+Vector2(545,14),Color(ICE,.36),1.)
		ControlGlyphs.line(self,TEXT,at+Vector2(578,0),nav,22,ICE,488,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.PAD)
	else:
		ControlGlyphs.line(self,TEXT,at,nav,24,ICE,1000)
	if page == &"practice":
		var first := "{toggle_camera}   Cambiar cámara        {toggle_help}   Ayuda"
		var second := "{drop_bomb}   Soltar bomba        {fire_cannon}   Cañón"
		match _choice:
			&"sea_pass":
				first = "{toggle_camera}   Cambiar cámara        {toggle_help}   Tablero"
				second = "{restart_mission}   Repetir        "
				second += "Mantené {toggle_help} para volver" if use_pad else "{ui_cancel}   Volver al menú"
			&"weapons":
				second = "{campaign_bomb}   Suelta del A-4B        {campaign_cannon}   Ráfaga"
			&"observation":
				second = "{observe_contact}   Observar        {reply_first} {reply_second}   Responder"
		ControlGlyphs.line(self,TEXT,column.position+Vector2(0,534),first,24,ICE,779)
		ControlGlyphs.line(self,TEXT,column.position+Vector2(0,580),second,24,ICE,779)
	if page == &"help":
		var origin := column.position+Vector2(0,289)
		draw_string(MONO,origin+Vector2(409,-39),"TECLADO",HORIZONTAL_ALIGNMENT_LEFT,-1,20,AMBER if not use_pad else ICE)
		draw_string(MONO,origin+Vector2(669,-39),"JOYSTICK",HORIZONTAL_ALIGNMENT_LEFT,-1,20,AMBER if use_pad else ICE)
		var step := minf(42.,378./maxf(1.,_help_rows.size()-1))
		for row: Array in _help_rows:
			draw_string(TEXT,origin,row[0],HORIZONTAL_ALIGNMENT_LEFT,400,26,PAPER)
			ControlGlyphs.line(self,TEXT,origin+Vector2(409,0),row[1],24,ICE,238,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.KEYBOARD)
			ControlGlyphs.line(self,TEXT,origin+Vector2(669,0),row[1],24,ICE,248,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.PAD)
			origin.y += step
	var p := column.position+Vector2(0,83)
	for j in range(3):
		draw_rect(Rect2(p+Vector2(0,j*9),Vector2(47,9)),PAPER if j==1 else Color("#80badd"))
	draw_circle(p+Vector2(23.5,13.5),3.6,Color("#cf983a"),true,-1,true)

func _label(value: String, y: int, px: int, color: Color, font: Font = TEXT, width := 880, x := 0) -> Label:
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = value
	label.position = Vector2(x,y)
	label.size.x = width
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_override(&"font",font)
	label.add_theme_font_size_override(&"font_size",px)
	label.add_theme_color_override(&"font_color",color)
	label.add_theme_constant_override(&"line_spacing",2)
	column.add_child(label)
	return label

func _button(action: StringName, value: String, y: int, width := 576, height := 70, x := 0) -> void:
	var b := Button.new()
	b.name = action
	b.text = value
	b.position = Vector2(x,y)
	b.size = Vector2(width,height)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_override(&"font",TEXT)
	b.add_theme_font_size_override(&"font_size",29)
	b.add_theme_color_override(&"font_color",PAPER)
	for kind in ["hover","focus","pressed","hover_pressed"]:
		b.add_theme_color_override("font_"+kind+"_color",AMBER)
	var line := StyleBoxFlat.new()
	line.bg_color = Color.TRANSPARENT
	line.content_margin_left = 26
	line.border_color = Color("#d8ede433")
	line.border_width_bottom = 1
	var focus := line.duplicate() as StyleBoxFlat
	focus.bg_color = Color("#a2c4cb18")
	focus.border_width_left = 5
	focus.border_color = AMBER
	focus.border_width_bottom = 0
	if sheet:
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.add_theme_font_size_override(&"font_size",26)
		line.content_margin_left = 0
		focus.content_margin_left = 0
		focus.border_width_left = 0
		focus.bg_color = AMBER
		for kind in ["hover","focus","pressed","hover_pressed"]:
			b.add_theme_color_override("font_"+kind+"_color",INK)
	b.add_theme_stylebox_override(&"normal",line)
	b.add_theme_stylebox_override(&"focus",focus)
	b.add_theme_stylebox_override(&"hover",focus)
	b.add_theme_stylebox_override(&"pressed",focus)
	b.mouse_entered.connect(b.grab_focus)
	b.focus_entered.connect(_focus.bind(action))
	b.pressed.connect(_choose.bind(action))
	column.add_child(b)
	buttons.append(b)
	_actions.append(action)

func departure_index(action: StringName) -> int:
	for i in range(1,departures.size()):
		if departures[i].id == action:
			return i
	return 0

func _focus(action: StringName) -> void:
	# El puntero puede quedar sobre un botón al abrir la ventana sin que haya una acción.
	_choice = action
	if page == &"home" and not departures.is_empty():
		var data := departures[departure_index(action)]
		_airframe.text = (data.airframe.designation+"    /    "+("Vuelo de prueba" if data.free_flight else data.unit)).to_upper()
		preview_requested.emit(data)
	if page == &"practice":
		queue_redraw()
	if editor:
		editor.focus(action)

func _choose(action: StringName) -> void:
	if editor and action != &"back":
		editor.listen(action)
	else:
		selected.emit(action)

func activate() -> void:
	if _choice in _actions:
		_choose(_choice)

func _change_group(group: int, mission: MissionDef, settings: Dictionary) -> void:
	_group = group
	highlighted.emit()
	display(&"controls",mission,settings,{})

func _controls(mission: MissionDef, settings: Dictionary) -> void:
	_label("CONTROLES",113,85,PAPER,HEAD)
	editor = ControlsEditor.new()
	editor.group = _group
	editor.inverted = settings.invert
	editor.group_changed.connect(_change_group.bind(mission,settings))
	editor.status_changed.connect(queue_redraw)
	var row := ControlsEditor.row_height(_group)
	var y := 345.
	for id: StringName in Bindings.ACTIONS[_group]:
		_button(id,Bindings.title(id,settings.invert),roundi(y),948,roundi(row)-1)
		buttons.back().add_theme_font_size_override(&"font_size",25)
		y += row
	_button(&"reset_controls","Restablecer todos los controles",850,948,52)
	_button(&"back","Volver",904,948,52)
	column.add_child(editor)

func _help(mission: MissionDef, settings: Dictionary) -> void:
	_label("CONTROLES",111,83,PAPER,HEAD)
	_help_rows = [
		["Bajar / subir el morro","{pitch_down}   {pitch_up}" if settings.invert else "{pitch_up}   {pitch_down}"],
		["Izquierda / derecha","{roll_left}   {roll_right}"],["Timón","{yaw_left}   {yaw_right}"],["Más / menos gas","{throttle_up}   {throttle_down}"]]
	if mission.naval:
		_help_rows.append_array([
			["Tren / flaps / freno","{gear} {flaps_more} {flaps_less} {brake}"],
			["Emisión / ampliar","{radar_emit} {scope_zoom}"],
			["Selector / ajustar","{radar_prev} {radar_next} {radar_up} {radar_down}"],
			["Cursor del radar","{cursor_left} {cursor_up} {cursor_down} {cursor_right}"],
			["Designar / borrar","{designate} {erase_echo}"],
			["Señal / lanzar / volver","{section_call} {missile_order} {go_home}"],
			["Cámara / pausa","{toggle_camera} {pause_flight}"]])
		_label("Buscá a 180–360 m. Si queda en blanco, bajá de 140 m, avisale al Dos y seguí bajo hasta la próxima subida.",699,23,ICE,TEXT,912)
		if mission.handbook and not mission.handbook.cards.is_empty():
			_button(&"cards",mission.handbook.menu_title,776,709,58)
		_button(&"controls","Configurar controles",837,709,58)
		_button(&"back","Volver",897,709,58)
		return
	if not mission.free_flight:
		_help_rows.append(["Seguir la carga" if mission.weapons_practice else "Observar el buque","{observe_contact}"])
	var tip := "Para virar, incliná un instante y tirá de la palanca. "
	tip += "Para nivelar, soltá ambos mandos." if settings.assist else "En manual, enderezá las alas con un toque opuesto."
	if mission.weapons().store:
		_help_rows.append(["1ª pasada · Bombas" if mission.strike else "Soltar bombas","{campaign_bomb}"])
		_help_rows.append(["2ª pasada · Cañones" if mission.strike else "Ráfaga de cañón","{campaign_cannon}"])
	elif not mission.free_flight:
		_help_rows.append(["Cañón · fuego prohibido","{campaign_cannon}"])
	if mission.free_flight:
		tip += " En la prueba volás solo y con la carga asegurada. Desde pausa podés volver al menú o repetir el vuelo."
	elif mission.weapons_practice:
		_help_rows.append(["Terminar y ver parte","{finish_practice}"])
		tip = "Mantené el control de observación durante la suelta para seguir las bombas inertes. Seguís pilotando."
	elif mission.strike:
		tip = "Podés pasar de largo en ambas ocasiones. Volvé con la escuadrilla."
	else:
		_help_rows.append(["Responder por radio","{reply_first}   {reply_second}"])
	_help_rows.append_array([["Cambiar vista","{toggle_camera}"],["Ayuda","{toggle_help}"],["Pausa","{pause_flight}"]])
	if mission.refuel:
		tip += " Alineá con toques cortos y medio gas. Con luz verde, mantené la posición. Al completar la carga, reducí gas."
	_label(tip,706,24,ICE,TEXT,893)
	_button(&"controls","Configurar controles",837,709,58)
	_button(&"back","Volver",897,709,58)

func _naval_report(result: Dictionary) -> void:
	_label("PARTE PERSONAL   /   RÍO GRANDE",129,24,AMBER,MONO)
	_label("EN TIERRA" if result.arrived else "INTERRUMPIDA",155,94,PAPER,HEAD)
	var causes := {&"golpe":"Toque demasiado brusco. Suavizá el descenso antes de tocar.",
		&"sin_tren":"El tren no terminó de bajar antes del toque.",
		&"ala":"Llegaste con demasiada inclinación. Nivelá las alas.",
		&"excursion":"Quedaste fuera de pista. Cuidá el eje y la frenada.",
		&"estrellado":"El avión tocó el agua.",&"rumbo":"Se agotó el tiempo disponible."}
	if result.arrived:
		var report := "Regreso anticipado." if result.report==&"early" else "Sin contacto. Volviste sin lanzar."
		if result.report==&"lost":
			report = "Contacto sin designación final. Volviste con la carga."
		if result.report==&"launch":
			report = "Lanzamiento del guía. Al virar, el resultado aún era incierto."
		_label(report,322,29,PAPER)
		var outcome := "Impacto en el Sheffield." if result.impact else "Sin impacto en el Sheffield."
		if result.stores == [1,1]:
			outcome = "Sin lanzamientos. Regreso de la sección."
		_label("Simulación    /    "+outcome,423,27,AMBER)
		_label("AM39 A BORDO     202   × %d      203   × %d" % result.stores,496,24,ICE,MONO)
	else:
		_label(causes.get(result.outcome,"La misión se interrumpió."),337,30,PAPER)
	var sec := int(result.seconds)
	_label("%02d:%02d   /   RESERVA  %d %%" % [sec/60,sec%60,roundi(result.reserve)],555,26,ICE,MONO)
	if result.can_retry:
		_button(&"approach","Repetir aproximación",645)
	_button(&"retry","Reiniciar misión",716)
	_button(&"archive","Leer el archivo histórico",787)
	_button(&"home","Volver al menú",858)

func _practice_report(result: Dictionary) -> void:
	var log: Dictionary = result.weapons
	var title := "FIN DE PRÁCTICA" if result.outcome == &"practica" else "INTERRUMPIDA"
	_label("POLÍGONO    /    A-4B",169,25,AMBER,MONO)
	_label(title,201,95,PAPER,HEAD)
	_label("BOMBAS INERTES",378,24,AMBER,MONO)
	_label("Soltadas   %d       Al agua   %d       Al buque   %d" % [log.dropped,log.splashes,log.bomb_hits],426,29,PAPER)
	_label("CAÑONES",508,24,AMBER,MONO)
	_label("Proyectiles   %d       Al buque   %d" % [log.rounds,log.gun_hits],556,29,PAPER)
	var note := "El avión tocó el agua." if result.outcome == &"estrellado" else "La réplica queda a flote. Se cuentan los contactos hasta el cierre."
	_label(note,636,23,ICE)
	_button(&"retry","Repetir con carga completa",740)
	_button(&"home","Volver al menú",811)
	_finish_layout(&"",false)

func _passes(result: Dictionary) -> void:
	var log: Dictionary = result.weapons
	var outbound := "Conservaste las bombas."
	if log.dropped > 0:
		outbound = "Soltaste %d bombas. " % log.dropped
		outbound += "Contactos con el casco  %d" % log.bomb_hits if log.bomb_hits else "Ninguna tocó el buque."
	var inbound := "Pasaste sin abrir fuego."
	if log.rounds > 0:
		inbound = "Disparaste %d proyectiles. " % log.rounds
		inbound += "Contactos con el casco  %d" % log.gun_hits if log.gun_hits else "Ninguno tocó el buque."
	_label("PRIMERA PASADA    /    ESTE",365,22,AMBER,MONO)
	_label(outbound,400,28,PAPER,TEXT,840)
	_label("SEGUNDA PASADA    /    OESTE",473,22,AMBER,MONO)
	_label(inbound,508,28,PAPER,TEXT,840)
	var others: int = result.wing_weapons.dropped + result.third_weapons.dropped
	_label("DOS Y TRES    /    BOMBAS SOLTADAS   %d" % others,559,22,ICE,MONO)

func display(next: StringName, mission: MissionDef, settings: Dictionary, result: Dictionary, preferred: StringName = &"") -> void:
	_close_sheet()
	if page != &"controls":
		_group = 0
	editor = null
	page = next
	for item in column.get_children():
		column.remove_child(item)
		item.queue_free()
	buttons.clear()
	_actions.clear()
	if not _airframe:
		_airframe = _label("",0,21,PAPER,MONO,675)
		_airframe.reparent(self,false)
		_airframe.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if page==&"cards" and mission.handbook and not mission.handbook.cards.is_empty():
		_airframe.hide()
		deck = BriefingDeck.new()
		add_child(deck)
		deck.setup(mission.handbook,settings.reduced)
		deck.closed.connect(_choose.bind(&"back"))
		deck.turned.connect(highlighted.emit)
		show()
		queue_redraw()
		return
	var illustrated := page==&"brief" and mission.airframe.has_sheet()
	_airframe.visible = not illustrated and page != &"controls"
	column.mouse_filter = MOUSE_FILTER_IGNORE if illustrated else MOUSE_FILTER_STOP
	if illustrated:
		sheet = AircraftSheet.new()
		add_child(sheet)
		move_child(sheet,0)
		sheet.setup(mission,settings.reduced)
		sheet.view_changed.connect(highlighted.emit)
		var x := 72
		if mission.briefing and mission.briefing.playable():
			_button(&"plan","Ver el plan y volar",978,365,72,x)
			x += 381
		if mission.handbook and not mission.handbook.cards.is_empty():
			_button(&"launch","Ir directo al vuelo",978,251,72,x)
			_button(&"cards",mission.handbook.menu_title,978,283,72,x+261)
			_button(&"help","Controles",978,184,72,x+554)
			_button(&"back","Volver",978,154,72,x+748)
		else:
			_button(&"launch","Ir directo al vuelo",978,342,72,x)
			_button(&"help","Ver controles",978,275,72,x+358)
			_button(&"back","Volver",978,190,72,x+649)
		_finish_layout(preferred,false)
		return
	_airframe.text = (mission.airframe.designation+"    /    "+mission.unit).to_upper()
	_wide = page != &"home"
	_label("MALVINAS    /    1982",77,25,ICE,MONO,680,68)
	match page:
		&"home":
			_label("ALTITUD",104,174,PAPER,HEAD)
			_label("CERO",256,174,AMBER,HEAD)
			_label("ATLÁNTICO SUR   /   CAMPAÑA",485,24,ICE,MONO)
			var y := 509
			for i in departures.size():
				var data := departures[i]
				var name_label := data.airframe.designation if data.free_flight else data.title
				var title := "Vuelo libre  ·  "+name_label if data.free_flight else "Misión %d  ·  %s" % [i+1,name_label]
				_button(&"brief" if i==0 else data.id,title,y,630,61)
				y += 61
			_button(&"practice","Polígono de vuelo",y,603,67)
			_button(&"archive","Archivo histórico",y+68,603,67)
			_button(&"settings","Ajustes",y+136,603,67)
			_button(&"quit","Salir",y+204,603,67)
		&"brief":
			_label("PARTE DE VUELO    /    "+mission.date,174,25,AMBER,MONO)
			_label(mission.title.to_upper(),199,97 if mission.title.length()>9 else 117,PAPER,HEAD)
			_label((mission.station+"   ·   "+mission.unit).to_upper(),373,25,ICE,MONO)
			_label(mission.brief,423,29,PAPER,TEXT,820)
			_label((mission.airframe.designation.get_slice(" ",0)+"    /    "+mission.configuration).to_upper(),635,23,ICE,MONO)
			if mission.briefing and mission.briefing.playable():
				_button(&"plan","Ver el plan y volar",684)
			_button(&"launch","Ir directo al vuelo",758)
			_button(&"help","Ver controles",831)
			_button(&"back","Volver",901,576,54)
		&"practice":
			_label("ENTRENAMIENTO    /    VUELO LIBRE",174,25,AMBER,MONO)
			_label("POLÍGONO",199,117,PAPER,HEAD)
			var mode := "asistidos" if settings.assist else "manuales"
			_label("Mandos %s. Practicá el vuelo, probá el armamento con bombas inertes o aprendé a observar e informar por radio." % mode,362,30,PAPER,TEXT,806)
			_button(&"training","Entrar al polígono",611)
			_button(&"sea_pass","Pasada rasante · 5 m",682)
			_button(&"weapons","Armamento · A-4B",753)
			_button(&"observation","Observación · Tutorial",824)
			_button(&"back","Volver",895)
		&"pause":
			_label("EN PAUSA",145,105,PAPER,HEAD)
			_label(mission.title.to_upper()+"    /    "+mission.station.to_upper(),315,24,ICE,MONO)
			_button(&"resume","Seguir volando",411)
			_button(&"help","Controles",482)
			_button(&"settings","Ajustes",553)
			_button(&"restart","Reiniciar misión",624)
			_button(&"abandon","Volver al menú",695)
			if mission.handbook and not mission.handbook.cards.is_empty():
				_button(&"cards",mission.handbook.menu_title,766)
		&"settings":
			_label("AJUSTES",123,93,PAPER,HEAD)
			var y := 236
			for k: StringName in OPTIONS:
				_button(k,OPTIONS[k],y,709,62)
				_label("SÍ" if settings[k] else "NO",y+11,24,AMBER if settings[k] else ICE,MONO,90,630)
				y += 64
			_button(&"volume","Volumen general",y,709,62)
			_label("%d %%" % settings.volume,y+11,24,AMBER,MONO,130,576)
			y += 64
			_button(&"render_height","Resolución 3D máxima",y,709,62)
			var limit := "%d p" % settings.render_height if settings.render_height else "NATIVA"
			_label(limit,y+11,24,AMBER,MONO,144,576)
			_button(&"controls","Configurar controles",y+64,709,62)
			_button(&"back","Volver",y+145,709,62)
		&"controls":
			_controls(mission,settings)
		&"help":
			_help(mission,settings)
		&"result":
			if mission.naval:
				_naval_report(result)
				_finish_layout(preferred,false)
				return
			if mission.free_flight:
				_label("VUELO DE PRUEBA    /    "+mission.airframe.designation.to_upper(),170,25,AMBER,MONO)
				_label("IMPACTO EN EL MAR",211,88,PAPER,HEAD)
				_label("Tiempo de vuelo    %02d:%02d" % [int(result.seconds)/60,int(result.seconds)%60],375,30,ICE)
				_button(&"retry","Repetir vuelo",553)
				_button(&"home","Volver al menú",624)
				_finish_layout(preferred,false)
				return
			if mission.weapons_practice:
				_practice_report(result)
				return
			var complete: bool = result.outcome == &"completa"
			var headline := "DE REGRESO" if complete else "SIN INFORME" if result.outcome == &"incompleta" else "INTERRUMPIDA"
			if result.outcome == &"fuego_amigo":
				headline = "FALLIDA"
			_label("TU VUELO    /    "+mission.title.to_upper(),169,25,AMBER,MONO)
			_label(headline,204,103,PAPER,HEAD)
			var story := "Volviste con la sección. Tu informe dejó la identidad del buque sin confirmar."
			match result.outcome:
				&"fuego_amigo":
					story = "Fuego amigo. Hundiste al ELMA Formosa." if result.get("sunk",false) else "Fuego amigo. Alcanzaste al ELMA Formosa."
					story += " La orden era observar, informar y volver sin abrir fuego."
				&"estrellado":
					story = "El avión tocó el agua. "
					story += "Soltá el mando antes de alcanzar la altura indicada para recuperar el vuelo nivelado." if settings.assist else "Nivelá las alas y tirá suavemente de la palanca antes de llegar a la altura indicada."
				&"cita": story = "No pudiste completar la carga. Llegá nivelado al Hércules, centrá la sonda y mantené el gas a media potencia."
				&"rumbo": story = "Perdiste contacto con la sección. Usá la guía de rumbo para volver al corredor."
				&"incompleta": story = "La sección volvió a salvo. El informe quedó pendiente."
				_:
					if result.report == &"mercante":
						story = "Informaste que era un mercante. La sección está de regreso."
			if mission.strike and complete:
				_passes(result)
			else:
				_label(story,391,30,PAPER,TEXT,803)
			if not (mission.strike and complete) and not mission.lessons.is_empty() and result.has("training"):
				var done: Array = result.training
				var practice := "PRÁCTICA   %d/%d" % [done.size(),mission.lessons.size()]
				if not done.is_empty():
					practice += "     "+ "  ·  ".join(done).to_upper()
				_label(practice,555,23,AMBER,MONO,836)
			var sec := int(result.seconds)
			_label("%02d:%02d   /   RESERVA  %d %%" % [sec/60,sec%60,roundi(result.reserve)],608,27,ICE,MONO)
			if result.has("refuel"):
				var fuel: Dictionary = result.refuel
				_label("CARGA   +%.1f %%    /    CORTES   %d" % [100.*fuel.delivered,fuel.disconnects],653,23,AMBER,MONO)
			if (complete or result.outcome in [&"incompleta",&"fuego_amigo"]) and not mission.historical_note.is_empty():
				var margin := 907
				var panel := ColorRect.new()
				panel.color = Color("#0a1822ed")
				panel.position = Vector2(margin,365)
				panel.size = Vector2(711,318)
				panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
				column.add_child(panel)
				_label("ARCHIVO    /    "+mission.date,395,23,AMBER,MONO,622,margin+39)
				_label(mission.historical_note,449,27,PAPER,TEXT,635,margin+39)
			_button(&"retry","Reintentar",716)
			_button(&"archive","Leer el archivo",787)
			_button(&"home","Volver al menú",858)
		&"archive":
			_label("REGISTRO HISTÓRICO    /    "+mission.date,160,24,AMBER,MONO)
			_label(mission.archive_title.to_upper(),196,100,PAPER,HEAD)
			_label(mission.record,365,27,PAPER,TEXT,852)
			_label(mission.testimony,566,37,AMBER,TEXT,835)
			_label(mission.source,635,23,ICE,TEXT,820)
			_label("El diálogo en vuelo es una dramatización.",719,26,PAPER,TEXT,818)
			memory_index = 0
			if not mission.memories.is_empty():
				_button(&"voices","Voces de la Fuerza Aérea",792)
			_button(&"back","Volver",866)
		&"voices":
			var memory := mission.memories[memory_index]
			_label("MEMORIA    /    %s     ·     %d DE %d" % [memory.date,memory_index+1,mission.memories.size()],146,24,AMBER,MONO)
			_label(memory.title.to_upper(),180,100,PAPER,HEAD)
			_label(memory.context,341,31,PAPER,TEXT,828)
			_label(memory.quote,548,33,AMBER,TEXT,834)
			_label(memory.source,627,23,ICE,TEXT,836)
			_label(memory.note,697,25,PAPER,TEXT,860)
			if memory_index+1 < mission.memories.size():
				_button(&"next_memory","Siguiente testimonio",792)
			_button(&"back","Volver al archivo",866)
		&"restart", &"abandon", &"quit":
			var title := "¿REINICIAR?" if page == &"restart" else "¿DEJAR EL VUELO?" if page == &"abandon" else "¿SALIR DEL JUEGO?"
			_label(title,211,92,PAPER,HEAD)
			if page != &"quit":
				_label("Se perderá el avance de esta salida.",399,32,ICE)
			_button(&"back","Cancelar",553)
			_button(&"accept","Confirmar",624)
	_finish_layout(preferred,page == &"result" and result.get("outcome")==&"completa")

func _finish_layout(preferred: StringName, completed: bool) -> void:
	for i in buttons.size():
		var b := buttons[i]
		b.focus_neighbor_top = buttons[posmod(i-1,buttons.size())].get_path()
		b.focus_neighbor_bottom = buttons[(i+1)%buttons.size()].get_path()
		if sheet:
			b.focus_neighbor_left = b.focus_neighbor_top
			b.focus_neighbor_right = b.focus_neighbor_bottom
	var pick := maxi(0,_actions.find(preferred))
	if completed and preferred.is_empty():
		pick = 1
	_layout()
	show()
	buttons[pick].grab_focus()
