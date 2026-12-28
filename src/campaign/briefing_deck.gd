class_name BriefingDeck
extends Control
## Visor de láminas. La carga es pasiva, recibe el avance real del dueño de
## la escena y nunca decide cuánto esperar ni cuándo cambiar de escena.
signal closed
signal turned
const HEAD := CampaignMenu.HEAD
const TEXT := CampaignMenu.TEXT
const MONO := CampaignMenu.MONO
const PAPER := CampaignMenu.PAPER
const GOLD := CampaignMenu.AMBER
const ICE := CampaignMenu.ICE
const SKY := AgavePlot.SKY
const INK := Color("091a26")
const RULE := Color("81c4d858")
const PAGE := Vector2(1920,1080)
const NAV := [Rect2(88,974,260,70),Rect2(370,974,280,70),Rect2(1590,974,242,70)]
var book: BriefingBook
var index := 0
var reduced := false
var loading := false
var progress := -1.
var _age := 0.
var _hover := -1
var _paper := ShaderMaterial.new()
var _offset: Vector2
var _scale := 1.
var _was_2d := false

func setup(data: BriefingBook, still: bool, passive := false, first := 0) -> void:
	book = data
	reduced = still
	loading = passive
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var paper := ColorRect.new()
	paper.show_behind_parent = true
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.shader = preload("res://shaders/lamina.gdshader")
	paper.material = _paper
	add_child(paper)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_resize)
	_resize()
	Bindings.changed.connect(queue_redraw)
	select(first)

func _enter_tree() -> void:
	_was_2d = get_viewport().disable_3d
	get_viewport().disable_3d = true

func _exit_tree() -> void:
	get_viewport().disable_3d = _was_2d

func _resize() -> void:
	_scale = maxf(.01,minf(size.x/PAGE.x,size.y/PAGE.y))
	_offset = (size-PAGE*_scale)*.5
	_paper.set_shader_parameter(&"extent",size/_scale)
	queue_redraw()

func select(page: int) -> void:
	index = posmod(page,book.cards.size())
	_age = 0.
	queue_redraw()

func _process(dt: float) -> void:
	if not book:
		return
	_age += dt
	if loading and _age>=book.seconds_per_card:
		select(index+1)
	if not reduced or loading:
		queue_redraw()

func _turn(dir: int) -> void:
	select(index+dir)
	turned.emit()

func _marker(i: int) -> Rect2:
	var w := minf(65.,750./book.cards.size())
	return Rect2(1110+(i-book.cards.size()*.5)*w,974,w,70)

func handle(event: InputEvent) -> bool:
	if loading:
		return false
	if event is InputEventMouse:
		var at: Vector2 = (event.position-_offset)/_scale
		_hover = -1
		for i in NAV.size():
			if NAV[i].has_point(at):
				_hover = i
		for i in book.cards.size():
			if _marker(i).has_point(at):
				_hover = i+3
		queue_redraw()
		if event is InputEventMouseButton and event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_DOWN: _turn(1)
				MOUSE_BUTTON_WHEEL_UP: _turn(-1)
				MOUSE_BUTTON_LEFT:
					match _hover:
						-1: pass
						0: _turn(-1)
						1: _turn(1)
						2: closed.emit()
						_: _turn(_hover-3-index)
	elif event.is_action_pressed(&"ui_cancel"):
		closed.emit()
	elif not event is InputEventJoypadMotion:
		if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_up"):
			_turn(-1)
		elif event.is_action_pressed(&"ui_right") or event.is_action_pressed(&"ui_down") or event.is_action_pressed(&"ui_accept") or event.is_action_pressed(&"switch_presentation"):
			_turn(1)
	return true

func _label(x: float, y: float, text: String, px: int, tint := ICE, font: Font = MONO, span := 900., align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var width := font.get_string_size(text,align,-1,px).x
	if width>span:
		px = floori(px*span/width)
	draw_string(font,Vector2(x,y),text,align,span,px,tint)

func _line(a: Vector2, b: Vector2, color := RULE, width := 2.) -> void:
	draw_line(a,b,color,width,true)

func _roundel(at: Vector2, r: float) -> void:
	draw_circle(at,r,SKY,true,-1.,true)
	draw_circle(at,r*.65,PAPER,true,-1.,true)
	draw_circle(at,r*.33,SKY,true,-1.,true)

func _draw() -> void:
	if not book:
		return
	draw_set_transform(_offset,0.,Vector2.ONE*_scale)
	var card := book.cards[index]
	_roundel(Vector2(112,80),24)
	_label(161,93,book.title,43,PAPER,HEAD,270)
	_label(390,89,book.label,24,ICE)
	_label(1390,89,"LÁMINA    %02d  /  %02d" % [index+1,book.cards.size()],26,GOLD,MONO,442,HORIZONTAL_ALIGNMENT_RIGHT)
	_line(Vector2(88,134),Vector2(1832,134))
	_line(Vector2(88,134),Vector2(88+1744.*(index+1)/book.cards.size(),134),GOLD,4.)
	_label(86,271,card.heading.to_upper(),93,PAPER,HEAD,800)
	draw_multiline_string(TEXT,Vector2(90,344),card.caption,HORIZONTAL_ALIGNMENT_LEFT,760,32,-1,ICE)
	for i in card.actions.size():
		var y := 552.+68*i
		_line(Vector2(90,y-43),Vector2(850,y-43))
		_label(92,y,"0%d" % (i+1),21,GOLD)
		ControlGlyphs.line(self,TEXT,Vector2(163,y),card.actions[i],28,PAPER,685)
	if card.figure:
		var frame := Rect2(940,184,872,461)
		var pixels := card.figure.get_size()
		var scaled := pixels*minf(frame.size.x/pixels.x,frame.size.y/pixels.y)
		draw_texture_rect(card.figure,Rect2(frame.get_center()-scaled*.5,scaled),false)
		_label(940,697,card.figure_label,21,ICE,MONO,872,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		_diagram(card.art)
	draw_rect(Rect2(88,762,1744,173),Color("122e3b"))
	draw_rect(Rect2(88,762,7,173),SKY)
	_label(125,812,"ARCHIVO",24,SKY)
	_label(342,812,card.credit,22,ICE,MONO,1450)
	draw_multiline_string(TEXT,Vector2(125,858),card.fact,HORIZONTAL_ALIGNMENT_LEFT,1660,27,-1,PAPER)
	if loading:
		_label(90,1020,"CARGANDO",24,ICE)
		_line(Vector2(324,1012),Vector2(1710,1012),RULE,5.)
		if progress>=0.:
			var fraction := clampf(progress,0.,1.)
			_line(Vector2(324,1012),Vector2(324+1386*fraction,1012),GOLD,5.)
			_label(1732,1020,"%d %%" % roundi(fraction*100),23,GOLD,MONO,100,HORIZONTAL_ALIGNMENT_RIGHT)
		return
	for i in NAV.size():
		var rect: Rect2 = NAV[i]
		var text: String = ["{ui_left}   Anterior","{ui_right}   Siguiente","{ui_cancel}   Volver"][i]
		draw_rect(rect,Color("234555") if i==_hover else INK)
		draw_rect(rect,GOLD if i==_hover else RULE,false,1.8)
		ControlGlyphs.line(self,TEXT,rect.position+Vector2(27,44),text,26,PAPER,int(rect.size.x)-43)
	for i in book.cards.size():
		var rect := _marker(i)
		_label(rect.position.x,1015,"%02d" % (i+1),23,GOLD if index==i or _hover==3+i else ICE,MONO,rect.size.x,HORIZONTAL_ALIGNMENT_CENTER)
		if index==i:
			_line(rect.position+Vector2(8,60),rect.end-Vector2(8,10),GOLD,3.)

func _diagram(art: BriefingCard.Illustration) -> void:
	var phase := .66 if reduced else fmod(_age/5.,1.)
	var mid := Vector2(1376,445)
	for x in [936,1820]:
		for y in [186,704]:
			_line(Vector2(x-9,y),Vector2(x+9,y))
			_line(Vector2(x,y-9),Vector2(x,y+9))
	match art:
		BriefingCard.Illustration.PROFILE:
			var rect := Rect2(970,262,812,325)
			draw_rect(Rect2(969,270,815,100),Color(SKY,.09))
			_line(Vector2(969,270),Vector2(1784,270))
			_line(Vector2(969,370),Vector2(1784,370))
			draw_dashed_line(Vector2(969,459),Vector2(1784,459),RULE,2.,12.,true,true)
			_label(1020,248,"01  /  BARRIDO",21,GOLD)
			_label(1472,248,"02  /  BARRIDO",21,GOLD)
			_label(1260,326,"180–360 m",23,PAPER)
			_label(1260,445,"140 m",21,ICE)
			_label(1244,559,"TRAMO BAJO",20,ICE)
			var pos := AgavePlot.profile(self,rect,phase*7.,4.)
			_plane(pos+Vector2(0,-22),.53,PAPER)
			_label(971,672,"PERFIL DE JUEGO     /     ALTURA SOBRE EL MAR",21,ICE)
		BriefingCard.Illustration.PAIR:
			_label(986,252,"GUÍA    3-A-202",22,PAPER)
			_plane(Vector2(1177,354),1.26,PAPER)
			_plane(Vector2(1578,440),1.26,SKY)
			_label(1511,518,"DOS    3-A-203",22,SKY)
			for i in 3:
				var r := 56.+i*22.
				draw_arc(Vector2(1310,350),r,-.47,1.36,44,Color(GOLD,1. if reduced else .53+.45*sin(phase*TAU*2.-i)),3.,true)
			_line(Vector2(1000,609),Vector2(1750,609),RULE)
			for i in 2:
				var x := 1060.+i*119
				_label(x-27,673,"CLIC",19,GOLD)
				for k in 19:
					var a := 4.+absf(sin(k*2.))*47.*exp(-k*.12)
					_line(Vector2(x+k*3.,609-a),Vector2(x+k*3.,609+a),GOLD,2.)
			_label(1444,649,"UNA PULSACIÓN",21,ICE)
		BriefingCard.Illustration.SWEEP,BriefingCard.Illustration.DIALS:
			var dials := art==BriefingCard.Illustration.DIALS
			for i in 2:
				var pt := Vector2(1148+456*i,414)
				var gain := (10 if i==0 else 5) if dials else 5
				AgavePlot.tube(self,pt,171.,.24,gain,Vector2.ZERO,false,not dials and i==0,false)
				var ratio := gain/10. if dials else 1. if i else .37
				var line := Vector2(pt.x-154,634)
				_line(line,line+Vector2(308,0),RULE,6.)
				_line(line,line+Vector2(308*ratio,0),AgavePlot.MINT if i else GOLD,6.)
				if dials:
					_echoes(pt,171.,false)
				var name_id := (["RUIDO  /  G 10","NORMAL  /  G 5"] if dials else ["INTERRUMPIDO","COMPLETO"])[i] as String
				_label(line.x,684,name_id,22,GOLD if i==0 else PAPER,MONO,308,HORIZONTAL_ALIGNMENT_CENTER)
		_:
			var chosen := art==BriefingCard.Illustration.ECHO
			AgavePlot.tube(self,mid,231.,phase,5,Vector2(.4,-.47),true,not chosen,reduced)
			if chosen:
				_echoes(mid,231.,true)
				AgavePlot.cross(self,mid+Vector2(-69,-44),15.,false)
				_leader(mid+Vector2(127,-121),Vector2(1722,255),"MARCA",true)
				_leader(mid+Vector2(-92,-44),Vector2(1023,332),"CRUZ",false)
				_leader(mid+Vector2(44,88),Vector2(1720,535),"ECO",true)
			else:
				_leader(mid+Vector2(126,-99),Vector2(1716,267),"ZONA",true)
				_leader(mid+Vector2(-14,166),Vector2(1015,585),"VOS",false)
				_leader(mid+Vector2(-16,-196),Vector2(1023,265),"LEJOS",false)
				_leader(mid+Vector2(16,75),Vector2(1716,574),"CERCA",true)

func _leader(start: Vector2, end: Vector2, text: String, right: bool) -> void:
	var elbow := end+Vector2(-107 if right else 107,0)
	_line(start,elbow,GOLD,1.7)
	_line(elbow,end,GOLD,1.7)
	draw_circle(start,4.,GOLD)
	_label(end.x-82,end.y-17,text,21,PAPER,MONO,164,HORIZONTAL_ALIGNMENT_CENTER)

func _echoes(pt: Vector2, radius: float, marked: bool) -> void:
	for echo in [Vector3(.42,-.52,1.),Vector3(-.30,-.19,.45),Vector3(.11,.38,.28)]:
		AgavePlot.echo(self,pt+Vector2(echo.x,echo.y)*radius,12.,echo.z,marked and echo.z==1.)

func _plane(at: Vector2, zoom: float, color: Color) -> void:
	# Silueta lateral para el perfil de altura y la posición de la sección.
	var hull := PackedVector2Array([Vector2(-113,4),Vector2(-111,-7),Vector2(-128,-46),Vector2(-111,-46),
		Vector2(-73,-10),Vector2(29,-15),Vector2(46,-24),Vector2(63,-24),Vector2(79,-14),
		Vector2(111,-7),Vector2(138,0),Vector2(73,8),Vector2(-20,12)])
	for i in hull.size():
		hull[i] = at+hull[i]*zoom
	draw_colored_polygon(hull,color)
	draw_colored_polygon(PackedVector2Array([at+Vector2(39,-15)*zoom,at+Vector2(48,-22)*zoom,at+Vector2(62,-22)*zoom,at+Vector2(71,-15)*zoom]),INK)
	_line(at+Vector2(-75,5)*zoom,at+Vector2(16,-4)*zoom,Color("536f7d"),4.*zoom)
	_line(at+Vector2(-134,-23)*zoom,at+Vector2(-93,-23)*zoom,color,4.*zoom)
	_roundel(at+Vector2(-44,-4)*zoom,5.*zoom)
