class_name CampaignMenu
extends Control
## La navegación utiliza botones nativos. Las páginas cambian sin cargar otra escena.
signal selected(action: StringName)
signal highlighted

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
var column: Control
var shade := GradientTexture2D.new()
var buttons: Array[Button] = []
var use_pad := false
var _choice := StringName()
var _actions: Array[StringName] = []
var _hint: Label
var _airframe: Label
var _wide := false
var _focus_sound := false
var memory_index := 0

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
	resized.connect(_layout)
	_layout()

func _layout() -> void:
	column.position = Vector2(maxf(92.,size.x*.073),(size.y-1080)*.5)
	if _hint:
		_hint.position.y = size.y-83
	if _airframe:
		_airframe.position = size-Vector2(770,83)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	if _wide:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#0815205a"))
		w = maxf(size.x,2360.)
	draw_texture_rect(shade,Rect2(0,0,w,size.y),false)
	draw_rect(Rect2(0,size.y-111,size.x,111),Color("#08141db8"))
	draw_line(Vector2(0,size.y-111),Vector2(size.x,size.y-111),Color("#d5dccc4a"),2)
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

func _button(action: StringName, value: String, y: int, width := 576, height := 70) -> void:
	var b := Button.new()
	b.name = action
	b.text = value
	b.position = Vector2(0,y)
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

func _focus(action: StringName) -> void:
	_choice = action
	if _focus_sound:
		highlighted.emit()

func _choose(action: StringName) -> void:
	selected.emit(action)

func activate() -> void:
	if _choice in _actions:
		selected.emit(_choice)

func prompt() -> void:
	if _hint:
		_hint.text = "D-PAD    Mover         A    Elegir         B    Volver" if use_pad else "↑ ↓    Mover         ENTER    Elegir         ESC    Volver"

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
	page = next
	_focus_sound = false
	for item in column.get_children():
		column.remove_child(item)
		item.queue_free()
	buttons.clear()
	_actions.clear()
	if not _hint:
		_hint = _label("",0,21,ICE,MONO,1050)
		_hint.reparent(self,false)
		_hint.position.x = 98
		_airframe = _label("",0,21,PAPER,MONO,675)
		_airframe.reparent(self,false)
		_airframe.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	prompt()
	_airframe.text = (mission.airframe.designation+"    /    "+mission.unit).to_upper()
	_wide = page != &"home"
	_label("MALVINAS    /    1982",77,25,ICE,MONO,680,68)
	match page:
		&"home":
			_label("ALTITUD",104,174,PAPER,HEAD)
			_label("CERO",256,174,AMBER,HEAD)
			_label("FUERZA AÉREA ARGENTINA",501,24,ICE,MONO)
			_button(&"brief","Iniciar misión",576)
			_button(&"practice","Polígono de vuelo",647)
			_button(&"archive","Archivo histórico",718)
			_button(&"settings","Ajustes",789)
			_button(&"quit","Salir",860)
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
			_label("C  /  Y     Cambiar cámara      H  /  Back     Ayuda\nB  /  LB    Suelta del A-4B     F  /  RB       Ráfaga",515,24,ICE,MONO,872)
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
		&"settings":
			_label("AJUSTES",123,93,PAPER,HEAD)
			var y := 294
			for k: StringName in OPTIONS:
				_button(k,OPTIONS[k],y,709,62)
				_label("SÍ" if settings[k] else "NO",y+11,24,AMBER if settings[k] else ICE,MONO,90,630)
				y += 64
			_button(&"volume","Volumen general",y,709,62)
			_label("%d %%" % settings.volume,y+11,24,AMBER,MONO,130,576)
			_button(&"back","Volver",y+89,709)
		&"help":
			_label("CONTROLES",136,99,PAPER,HEAD)
			var pitch := "Subir / bajar" if settings.invert else "Bajar / subir"
			var rows := [
				[pitch,"W / S","Stick ↑ / ↓"],["Inclinar","A / D","Stick ← / →"],
				["Más / menos gas","E / Q","RT / LT"],["Observar al esperar","Espacio","X"],["Responder","1 / 2","A / B"],
				["Cañón · fuego prohibido","F","RB"],["Cambiar vista","C","Y"],["Ayuda","H","Back"],["Pausa","Esc","Start"]]
			if mission.weapons_practice:
				rows[3] = ["Seguir la carga","Espacio","X"]
				rows[4] = ["Soltar bombas","B","LB"]
				rows[5] = ["Ráfaga de cañón","F","RB"]
				rows[7] = ["Terminar y ver parte","Enter","A"]
			elif mission.strike:
				rows[3] = ["Observar el buque","Espacio","X"]
				rows[4] = ["1ª pasada · Bombas","B","LB"]
				rows[5] = ["2ª pasada · Cañones","F","RB"]
			elif mission.weapons().store:
				rows[3] = ["Soltar bombas","B","LB"]
				rows[5] = ["Ráfaga de cañón","F","RB"]
			for i in rows.size():
				_label(rows[i][0],284+i*46,28,PAPER,TEXT,350)
				_label(rows[i][1],284+i*46,26,AMBER,MONO,188,366)
				_label(rows[i][2],284+i*46,26,ICE,MONO,258,575)
			var tip := "Para virar, incliná un instante y tirá de la palanca. "
			tip += "Para nivelar, soltá ambos mandos." if settings.assist else "En manual, enderezá las alas con un toque opuesto."
			if mission.weapons_practice:
				tip = "Las bombas son inertes. Mantené Espacio o X durante la suelta para ver la caída. Seguís pilotando. El parte registra los contactos con la réplica del buque."
			if mission.strike:
				tip = "Podés pasar de largo en ambas ocasiones. Volvé con la escuadrilla."
			if mission.refuel:
				tip += " Alineá con toques cortos y medio gas. Con luz verde, mantené la posición. Al completar la carga, reducí gas."
			_label(tip,712,24,ICE,TEXT,808)
			_button(&"back","Volver",861)
		&"result":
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
	var pick := maxi(0,_actions.find(preferred))
	if completed and preferred.is_empty():
		pick = 1
	_layout()
	show()
	buttons[pick].grab_focus()
	_focus_sound = true
