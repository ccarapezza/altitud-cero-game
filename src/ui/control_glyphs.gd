class_name ControlGlyphs
extends RefCounted
## Mezcla texto con referencias a acciones de InputMap, por ejemplo
## "Mantené {observe_contact} para mirar". Las posiciones indican la línea base.

enum Device { AUTO, KEYBOARD, PAD }
const FONT := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const INK := Color("#091923")
const PAPER := Color("#f4efdd")
const SKY := Color("#bfe4f6")
const TINTS := [Color("#96e5aa"),Color("#ff9884"),Color("#8acbff"),Color("#ffd478")]
const BUTTONS := ["A","B","X","Y","Back","Guía","Start","L3","R3","LB","RB","↑","↓","←","→","Mic","P1","P2","P3","P4","Panel"]
const PS_BUTTONS := ["×","○","□","△","Share","PS","Options","L3","R3","L1","R1"]
const ARROWS := ["←","→","↑","↓"]
const KEYS := {KEY_ESCAPE:"Esc",KEY_SPACE:"Espacio",KEY_ENTER:"Enter",KEY_KP_ENTER:"Num Enter",
	KEY_TAB:"Tab",KEY_BACKSPACE:"Borrar",KEY_DELETE:"Supr",KEY_UP:"↑",KEY_DOWN:"↓",KEY_LEFT:"←",KEY_RIGHT:"→",
	KEY_PAGEUP:"Re Pág",KEY_PAGEDOWN:"Av Pág",KEY_HOME:"Inicio",KEY_END:"Fin",KEY_INSERT:"Ins",
	KEY_CTRL:"Ctrl",KEY_SHIFT:"Shift",KEY_CAPSLOCK:"Bloq May",KEY_ALT:"Alt",KEY_COMMA:",",KEY_PERIOD:"."}

static func caption(event: InputEvent) -> String:
	if event is InputEventKey:
		var code := Bindings.key_code(event)
		if event.physical_keycode and DisplayServer.get_name() != "headless":
			var local := DisplayServer.keyboard_get_keycode_from_physical(code)
			if local != KEY_NONE:
				code = local
		return KEYS.get(code,OS.get_keycode_string(code).replace("Kp ","Num "))
	if event is InputEventJoypadMotion:
		if event.axis < 4:
			var arrow: int = (2 if event.axis%2 else 0) + (1 if event.axis_value>0. else 0)
			return ("L" if event.axis<2 else "R") + ARROWS[arrow]
		if event.axis == JOY_AXIS_TRIGGER_LEFT:
			return "L2" if Bindings.playstation else "LT"
		if event.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "R2" if Bindings.playstation else "RT"
		return "Eje %d%s" % [event.axis+1,"+" if event.axis_value>0. else "−"]
	if event is InputEventJoypadButton:
		var id: int = event.button_index
		if Bindings.playstation and id < PS_BUTTONS.size():
			return PS_BUTTONS[id]
		return BUTTONS[id] if id < BUTTONS.size() else "B%d" % id
	return "?"

static func _width(event: InputEvent, label: String, h: float) -> float:
	if event is InputEventJoypadMotion and event.axis < 4:
		return h*1.78
	if event is InputEventJoypadButton and (event.button_index < 4 or event.button_index >= JOY_BUTTON_DPAD_UP and event.button_index <= JOY_BUTTON_DPAD_RIGHT):
		return h
	return maxf(h,FONT.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(h*.66)).x + h*.56)

static func _arrow(canvas: CanvasItem, center: Vector2, arrow: String, h: float, ink: Color) -> void:
	var d: Vector2 = [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN][ARROWS.find(arrow)]
	var tip := center+d*h*.27
	var base := tip-d*h*.22
	var side := d.orthogonal()*h*.21
	canvas.draw_line(center-d*h*.27,tip,ink,h*.082,true)
	canvas.draw_polyline(PackedVector2Array([base+side,tip,base-side]),ink,h*.082,true)

static func _face(canvas: CanvasItem, p: Vector2, id: int, h: float) -> void:
	var r := h*.246
	var s := h*.072
	var x := Vector2(r,0)
	var y := Vector2(0,r)
	match id:
		0:
			canvas.draw_line(p-x-y,p+x+y,INK,s,true)
			canvas.draw_line(p+x-y,p-x+y,INK,s,true)
		1:
			canvas.draw_circle(p,r*1.1,INK,false,s,true)
		2:
			canvas.draw_rect(Rect2(p-x-y,2.*(x+y)),INK,false,s,true)
		3:
			canvas.draw_polyline(PackedVector2Array([p-y*1.2,p+x*1.16+y*.87,p-x*1.16+y*.87,p-y*1.2]),INK,s,true)

static func badge(canvas: CanvasItem, event: InputEvent, rect: Rect2, highlight := false) -> void:
	var h := rect.size.y
	var center := rect.get_center()
	var key := event is InputEventKey
	var paper := PAPER if key else SKY
	if highlight:
		paper = Color("#ffc073")
	var label := caption(event)
	if event is InputEventJoypadButton and event.button_index < 4:
		if not Bindings.playstation and not highlight:
			paper = TINTS[event.button_index]
		canvas.draw_circle(center,h*.5,paper,true,-1.,true)
		if Bindings.playstation:
			_face(canvas,center,event.button_index,h)
			return
	elif event is InputEventJoypadMotion and event.axis < 4:
		center.x = rect.position.x + h*.5
		canvas.draw_circle(center,h*.48,paper,true,-1.,true)
		canvas.draw_circle(center,h*.40,INK,false,h*.045,true)
		_arrow(canvas,center+Vector2(h*.91,0),label.right(1),h,paper)
		label = label.left(1)
	elif event is InputEventJoypadButton and event.button_index >= JOY_BUTTON_DPAD_UP and event.button_index <= JOY_BUTTON_DPAD_RIGHT:
		canvas.draw_rect(rect.grow_individual(-h*.22,0,-h*.22,0),paper)
		canvas.draw_rect(rect.grow_individual(0,-h*.22,0,-h*.22),paper)
	else:
		var d := h*.07 if key else h*.20
		var a := rect.position
		var b := rect.end
		var bottom := h*.075 if key else 0.
		canvas.draw_colored_polygon(PackedVector2Array([
			a+Vector2(d,0),Vector2(b.x-d,a.y),Vector2(b.x,a.y+d),b-Vector2(0,d),
			b-Vector2(d,0),Vector2(a.x+d,b.y),Vector2(a.x,b.y-d),a+Vector2(0,d)]),paper)
		if key:
			canvas.draw_line(Vector2(a.x+d,b.y-bottom),b-Vector2(d,bottom),Color("#a49f94"),bottom,true)
	if label in ARROWS:
		_arrow(canvas,center,label,h,INK)
		return
	var px := roundi(h*.66)
	var baseline := center.y + (FONT.get_ascent(px)-FONT.get_descent(px))*.5 - (h*.04 if key else 0.)
	canvas.draw_string(FONT,Vector2(rect.position.x,baseline),label,HORIZONTAL_ALIGNMENT_CENTER,
		h if event is InputEventJoypadMotion and event.axis < 4 else rect.size.x,px,INK)

static func line(canvas: CanvasItem, font: Font, at: Vector2, pattern: String, px: int, color: Color,
		width: float, align := HORIZONTAL_ALIGNMENT_LEFT, device := Device.AUTO, shadow := false) -> float:
	var pad := Bindings.use_pad if device == Device.AUTO else device == Device.PAD
	var parts := []
	var sizes := PackedFloat32Array()
	var total := 0.
	var h := px*1.32
	var start := 0
	while start < pattern.length():
		var open := pattern.find("{",start)
		if open < 0:
			open = pattern.length()
		if open > start:
			var text := pattern.substr(start,open-start)
			var length := font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x
			parts.append(text)
			sizes.append(length)
			total += length
		var end := pattern.find("}",open)
		if end < 0:
			break
		var event := Bindings.primary(pattern.substr(open+1,end-open-1),pad)
		var space := _width(event,caption(event),h)
		parts.append(event)
		sizes.append(space)
		total += space
		start = end+1
	if total > width and px > 10:
		return line(canvas,font,at,pattern,maxi(10,floori(px*width/total)),color,width,align,device,shadow)
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		at.x += (width-total)*.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		at.x += width-total
	for i in parts.size():
		if parts[i] is InputEvent:
			badge(canvas,parts[i],Rect2(at.x,at.y-px*.36-h*.5,sizes[i],h))
		else:
			if shadow:
				canvas.draw_string(font,at+Vector2.ONE,parts[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
			canvas.draw_string(font,at,parts[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)
		at.x += sizes[i]
	return total
