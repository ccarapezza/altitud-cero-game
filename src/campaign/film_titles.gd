extends RefCounted
## Presentación de las escenas presenciales. Las leyendas usan el mismo
## diccionario de entradas que el vuelo y la pantalla de configuración.

const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const FACE := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const WHITE := Color("#fff6e1")
const GOLD := Color("#ffc374")
const BLUE := Color("#92c6dc")
const SHADE := Color("#04101bac")
const GUTTER := 66.
const FOOT := 68.

static func matte(layer: CanvasLayer) -> void:
	var frame := ColorRect.new()
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.material = ShaderMaterial.new()
	frame.material.shader = preload("res://shaders/marco_cine.gdshader")
	layer.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

static func _legend(c: Control, font: Font, at: Vector2, text: String, px: int,
		tint: Color, limit: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	c.draw_string_outline(font,at+Vector2.DOWN*2.,text,align,limit,px,5,SHADE)
	c.draw_string(font,at,text,align,limit,px,tint)

static func _caption(c: Control, caption: String, appear: float) -> void:
	var block := caption.split("/",false,1)
	if block.is_empty():
		return
	var shift := roundf(14.*(1.-appear))
	# Escarapela y filete vertical a la izquierda de la cartela.
	var center := Vector2(GUTTER+21.,74.)
	c.draw_circle(center,24.,SHADE,true,-1.,true)
	for i in 3:
		c.draw_circle(center,21.-i*7.,WHITE if i==1 else BLUE,true,-1.,true)
	c.draw_line(Vector2(GUTTER+66,43),Vector2(GUTTER+66,106),Color(WHITE,.42),2.)
	var span := c.size.x-GUTTER*2.-460.
	var title := block[0].strip_edges().to_upper()
	var px := mini(49,floori(49.*span/maxf(1.,HEAD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,49).x)))
	_legend(c,HEAD,Vector2(GUTTER+90.+shift,77.),title,px,WHITE,span)
	if block.size()>1:
		_legend(c,MONO,Vector2(GUTTER+91.+shift,109.),block[1].strip_edges().to_upper(),22,WHITE,span)

static func _progress(c: Control, index: int, total: int, fraction: float, paused: bool) -> void:
	var step := minf(39.,249./total)
	var right := c.size.x-GUTTER
	var start := right-total*step
	var mark := start+(index+fraction)*step
	var label := "%02d   /   %02d" % [index+1,total]
	if paused:
		label = "EN PAUSA     "+label
	_legend(c,MONO,Vector2(right-382.,66.),label,22,GOLD if paused else WHITE,382.,HORIZONTAL_ALIGNMENT_RIGHT)
	c.draw_line(Vector2(start,91),Vector2(right,91),Color(WHITE,.48),2.)
	c.draw_line(Vector2(start,91),Vector2(mark,91),GOLD,3.)
	for i in total+1:
		var p := Vector2(start+step*i,91.)
		c.draw_circle(p,5.,SHADE,true,-1.,true)
		c.draw_circle(p,3.5,GOLD if i<=index else WHITE,true,-1.,true)
	var point := Vector2(mark,91)
	c.draw_colored_polygon(PackedVector2Array([point+Vector2.UP*7.,point+Vector2.RIGHT*6.,
			point+Vector2.DOWN*7.,point+Vector2.LEFT*6.]),GOLD)

static func overlay(c: Control, shot: FilmShot, prompt: String, index: int, count: int,
		age: float, duration: float, paused: bool, reduced: bool) -> void:
	_caption(c,shot.caption,1. if reduced else smoothstep(0.,.46,age))
	_progress(c,index,count,clampf(age/duration,0.,1.),paused)
	var y := c.size.y-FOOT
	c.draw_rect(Rect2(0,y,c.size.x,FOOT),Color("#050e14d9"))
	c.draw_line(Vector2(GUTTER,y),Vector2(c.size.x-GUTTER,y),Color("#acced348"),1.)
	var note := shot.note.replace("    ","  ")
	var space := c.size.x-2.*GUTTER
	var width := clampf(space-80.-FACE.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x,695.,1070.)
	var taken := ControlGlyphs.line(c,FACE,Vector2(c.size.x-GUTTER-width,y+42.),prompt,23,
			WHITE,width,HORIZONTAL_ALIGNMENT_RIGHT)
	if not note.is_empty():
		var available := space-taken-82.
		var px := mini(24,floori(24.*available/maxf(1.,FACE.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,24).x)))
		c.draw_rect(Rect2(GUTTER,y+25,4,19),GOLD)
		c.draw_string(FACE,Vector2(GUTTER+21,y+42),note,HORIZONTAL_ALIGNMENT_LEFT,available,px,Color("#d6e1df"))

static func dialogue(c: Control, badge: String, words: String, side := 0, portrait := 0.) -> void:
	# La última línea siempre termina a la misma altura. Las líneas nuevas
	# crecen hacia arriba. En modo retrato se reserva la silueta completa.
	var margin := GUTTER if side!=0 else 106.
	var width := minf(c.size.x-2.*margin-portrait,1320. if side!=0 else 1550.)
	var x := (c.size.x-width)*.5
	var align := HORIZONTAL_ALIGNMENT_CENTER
	if side!=0:
		align = HORIZONTAL_ALIGNMENT_LEFT if side<0 else HORIZONTAL_ALIGNMENT_RIGHT
		x = portrait+margin if side<0 else c.size.x-portrait-margin-width
	var px := 37
	var base := c.size.y-FOOT-40.
	var height := FACE.get_multiline_string_size(words,align,width,px).y
	var row := Vector2(x,base-height+FACE.get_height(px))
	if not badge.is_empty():
		var tag := Vector2(x,row.y-48. if not words.is_empty() else base)
		_legend(c,MONO,tag,badge,24,GOLD,width,align)
		if side==0:
			var half := MONO.get_string_size(badge,align,-1,24).x*.5+17.
			for s in [-1.,1.]:
				var at := Vector2(c.size.x*.5+s*half,tag.y-8.)
				c.draw_line(at,at+Vector2.RIGHT*s*40.,Color(GOLD,.69),1.8)
	if not words.is_empty():
		c.draw_multiline_string_outline(FACE,row+Vector2.DOWN*2.,words,align,width,px,-1,7,Color("#04090ede"))
		c.draw_multiline_string(FACE,row,words,align,width,px,-1,Color("#fffaf0"))
