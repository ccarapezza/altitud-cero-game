extends Control
## Original de imprenta de la mesa. La base costera se genera con tools/costa_carta.py.
const INK := Color("#213637")
const RED := Color("#992d1c")
const BLUE := Color("#456372")
const PAPER := Color("#ede1bc")
const SEA := Color("#c0d0c8")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const TITLE := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const COAST := preload("res://assets/textures/hangar/costa.svg")
const AREA := Rect2(52,108,1432,702)
var _mission: MissionDef

func _init(mission: MissionDef) -> void:
	_mission = mission

func _label(at: Vector2, text: String, px: int, color: Color, font: Font = MONO) -> void:
	var span := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x + 6.
	var base := at+Vector2(-span*.5,px*.36)
	draw_string_outline(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,span,px,5,Color(PAPER,.77))
	draw_string(font,base,text,HORIZONTAL_ALIGNMENT_CENTER,span,px,color)

func _grid() -> void:
	draw_rect(Rect2(Vector2.ZERO,Vector2(1536,896)),PAPER)
	draw_rect(AREA,SEA)
	draw_texture_rect(COAST,AREA,false)
	for i in 2:
		draw_rect(AREA.grow(i*8.),INK,false,3.-i)
	var step_x := AREA.size.x/17.5
	var step_y := AREA.size.y/5.35
	for axis in 2:
		var d := Vector2.RIGHT if not axis else Vector2.DOWN
		var cross := Vector2.DOWN if not axis else Vector2.RIGHT
		var reach := AREA.size.dot(cross)
		var start := Vector2(52.+.8*step_x,108.) if not axis else Vector2(52.,108.+.8*step_y)
		for k in range(-4,85 if not axis else 28):
			var a := start+d*(step_x if not axis else step_y)*k*.2
			var major := k%5==0
			var b := a+cross*reach
			var tick := cross*(17. if major else 7.)
			draw_line(a,a+tick,INK,2.)
			draw_line(b,b-tick,INK,2.)
			if not major:
				continue
			draw_line(a,b,Color(BLUE,.41),1.55)
			var value := 72-k/5 if not axis else 50+k/5
			if axis or value%2==0:
				for p: Vector2 in [a+cross*32.,b-cross*32.]:
					_label(p,"%d°"%value,18,BLUE)
	for lat in 5:
		for lon in 17:
			var p := Vector2(52.+(lon+.8)*step_x,108.+(lat+.8)*step_y)
			draw_line(p-Vector2.UP*5.,p+Vector2.UP*5.,BLUE,1.5)
			draw_line(p-Vector2.RIGHT*5.,p+Vector2.RIGHT*5.,BLUE,1.5)

func _compass(c: Vector2) -> void:
	draw_circle(c,64.,BLUE,false,2.,true)
	draw_circle(c,46.,BLUE,false,1.25,true)
	for i in 32:
		var d := Vector2.UP.rotated(i*TAU/32.)
		draw_line(c+d*55.,c+d*64.,BLUE,1.5,true)
	for i in 8:
		var d := Vector2.UP.rotated(i*PI*.25)
		var edge := d.orthogonal()*9.
		var tip := c+d*(72. if i%2==0 else 46.)
		draw_colored_polygon(PackedVector2Array([c,tip,c+edge]),INK)
		draw_colored_polygon(PackedVector2Array([c,tip,c-edge]),PAPER)
		draw_polyline(PackedVector2Array([c,c-edge,tip,c+edge,c]),INK,1.7,true)
	_label(c+Vector2.UP*89.,"N",29,INK,TITLE)

func _route() -> void:
	var route := PackedVector2Array([Vector2(291,439),Vector2(643,399),Vector2(879,476),
			Vector2(1169,602),Vector2(701,651),Vector2(291,439)])
	for i in route.size()-1:
		var a := route[i]
		var b := route[i+1]
		var p := a.lerp(b,.53)
		var d := a.direction_to(b)
		draw_line(a-d*12.,b+d*10.,Color(RED,.55),7.,true)
		draw_line(a,b,RED,3.,true)
		draw_polyline(PackedVector2Array([p-d.rotated(.5)*23.,p,p-d.rotated(-.5)*23.]),RED,5.,true)
		draw_circle(a,12.,RED)
		draw_circle(a,5.,PAPER)
	draw_arc(route[3],50.,-.26,6.38,54,RED,4.,true)
	draw_arc(route[3]+Vector2(-4.,3.),46.,2.15,6.84,44,Color(RED,.68),2.,true)
	draw_circle(route[0],20.,RED,false,3.,true)
	for note in [[248,386,_mission.station.to_upper()],[624,345,"REABASTECIMIENTO"],[867,427,"DESCENSO"],
			[1175,692,"CONTACTO" if _mission.strike else "OBSERVACIÓN"],[704,710,"REGRESO"]]:
		_label(Vector2(note[0],note[1]),note[2],32,INK,TITLE)

func _draw() -> void:
	_grid()
	_compass(Vector2(1378,269))
	_label(Vector2(1140,337),"ISLAS MALVINAS",28,INK)
	_label(Vector2(175,227),"SANTA CRUZ",24,BLUE)
	_label(Vector2(764,223),"A T L Á N T I C O    S U R",22,BLUE)
	_label(Vector2(399,752),"TIERRA DEL FUEGO",18,INK)
	_label(Vector2(1200,406),"Soledad",16,BLUE)
	_label(Vector2(1016,406),"Gran Malvina",15,BLUE)
	_route()
	draw_string(TITLE,Vector2(48,78),_mission.title.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,245,67,INK)
	draw_line(Vector2(287,24),Vector2(287,84),INK,3.)
	draw_string(TITLE,Vector2(312,75),"PLAN DE VUELO",HORIZONTAL_ALIGNMENT_LEFT,500,52,INK)
	draw_string(MONO,Vector2(768,70),_mission.unit.to_upper(),HORIZONTAL_ALIGNMENT_RIGHT,429,28,INK)
	# Fechador de goma, ligeramente desalineado.
	draw_set_transform(Vector2(1347,54),-.032)
	draw_rect(Rect2(-120,-28,240,56),RED,false,3.)
	draw_rect(Rect2(-115,-23,230,46),Color(RED,.71),false,1.5)
	_label(Vector2.ZERO,_mission.date.to_upper(),28,RED)
	draw_set_transform(Vector2.ZERO)
	draw_string(MONO,Vector2(46,864),"CROQUIS DE INSTRUCCIÓN   /   SIN ESCALA",HORIZONTAL_ALIGNMENT_LEFT,-1,23,INK)
	draw_string(MONO,Vector2(860,864),"FUERZA AÉREA ARGENTINA",HORIZONTAL_ALIGNMENT_RIGHT,624,23,BLUE)
