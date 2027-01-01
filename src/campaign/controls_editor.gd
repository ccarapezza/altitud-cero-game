class_name ControlsEditor
extends Control
## El menú conserva el foco y los botones nativos. Esta capa dibuja las dos
## columnas y recibe la entrada antes que la navegación durante la captura.
signal group_changed(index: int)
signal status_changed

const TEXT := ControlGlyphs.FONT
const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const GOLD := Color("#ffc073")
const PALE := Color("#bcdae8")
const PAPER := Color("#f4efdd")
const INK := Color("#091923")
const RULE := Color("#a1cee252")
const PANEL := Rect2(1001,235,636,595)
const CONFIRM := Rect2(1037,736,566,66)

var tab_width := 948./Bindings.GROUPS.size()
var group := 0
var inverted := false
var focused: StringName
var listening: StringName
var _swap: InputEvent
var _occupied: StringName
var _message := ""
var _cancel_down := 0
var _held := {}

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	size = Vector2(1640,956)
	Bindings.changed.connect(queue_redraw)

## Las filas se ajustan para que los grupos largos no tapen los botones de abajo.
static func row_height(id: int) -> float:
	return minf(54.,495./Bindings.ACTIONS[id].size())

func focus(action: StringName) -> void:
	focused = action
	_message = ""
	queue_redraw()

func navigation() -> String:
	if listening == &"reset_controls" or _swap:
		return "{ui_accept}   Confirmar       {ui_cancel}   Cancelar"
	if listening:
		return "{ui_cancel}   Cancelar"
	return "{ui_up} {ui_down}   Acción      {ui_left} {ui_right}   Grupo      {ui_accept}   Elegir      {ui_cancel}   Volver"

func listen(action: StringName) -> void:
	listening = action
	_held.clear()
	for device in Input.get_connected_joypads():
		for axis in JOY_AXIS_MAX:
			if absf(Input.get_joy_axis(device,axis)) > .38:
				_held[Vector2i(device,axis)] = true
	_notify()

func _notify(message := "") -> void:
	_message = message
	status_changed.emit()
	queue_redraw()

func _finish(message := "") -> void:
	listening = &""
	_swap = null
	_cancel_down = 0
	_notify(message)

func _assign(event: InputEvent, swap := false) -> void:
	var error := Bindings.restriction(listening,event)
	if error.is_empty() and not swap:
		_occupied = Bindings.conflict(listening,event)
		if _occupied:
			_swap = event.duplicate()
			_notify()
			return
	if error.is_empty():
		error = Bindings.assign(listening,event,swap)
	if error.is_empty():
		_finish("Intercambio guardado" if swap else "Asignación guardada")
	else:
		_swap = null
		_notify(error)

func handle(event: InputEvent) -> bool:
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if not listening:
		var next := group
		if click:
			var pos := get_local_mouse_position()
			if Rect2(0,235,948,61).has_point(pos):
				next = floori(pos.x/tab_width)
		elif event is InputEventKey or event is InputEventJoypadButton:
			if event.is_action_pressed(&"ui_left"):
				next = posmod(group-1,Bindings.GROUPS.size())
			elif event.is_action_pressed(&"ui_right"):
				next = (group+1)%Bindings.GROUPS.size()
		if next != group:
			group_changed.emit(next)
			return true
		return false
	if event.is_echo():
		return true
	var confirming := listening == &"reset_controls" or _swap != null
	if event.is_action_pressed(&"ui_cancel"):
		if (event is InputEventJoypadButton or listening == &"pause_flight") and not confirming:
			_cancel_down = Time.get_ticks_msec()
		else:
			_finish()
	elif event.is_action_released(&"ui_cancel") and _cancel_down:
		if Time.get_ticks_msec()-_cancel_down >= 900:
			_cancel_down = 0
			_assign(event)
		else:
			_finish()
	elif confirming:
		if event.is_action_pressed(&"ui_accept") or (click and CONFIRM.has_point(get_local_mouse_position())):
			if _swap:
				_assign(_swap,true)
			else:
				_finish("Controles restablecidos" if Bindings.reset_all() == OK else "No se pudo guardar.")
		elif click:
			_finish()
	elif click:
		_finish()
	elif event is InputEventJoypadMotion:
		var id := Vector2i(event.device,event.axis)
		if absf(event.axis_value) < .22:
			_held.erase(id)
		elif absf(event.axis_value) > .76 and not _held.has(id):
			_assign(event)
	elif (event is InputEventKey or event is InputEventJoypadButton) and event.is_pressed():
		_assign(event)
	return true

func _draw() -> void:
	for i in Bindings.GROUPS.size():
		var x := i*tab_width
		var tint := GOLD if i == group else PALE
		if i == group:
			draw_rect(Rect2(x,235,tab_width,59),Color(tint,.10))
		draw_string(TEXT,Vector2(x,274),Bindings.GROUPS[i],HORIZONTAL_ALIGNMENT_CENTER,tab_width,21,tint)
		draw_line(Vector2(x,294),Vector2(x+tab_width,294),GOLD if i == group else RULE,3. if i == group else 1.)
	draw_string(MONO,Vector2(26,332),"ACCIÓN",HORIZONTAL_ALIGNMENT_LEFT,-1,20,PALE)
	draw_string(MONO,Vector2(481,332),"TECLADO",HORIZONTAL_ALIGNMENT_CENTER,213,20,PALE if Bindings.use_pad else GOLD)
	draw_string(MONO,Vector2(709,332),"JOYSTICK",HORIZONTAL_ALIGNMENT_CENTER,213,20,GOLD if Bindings.use_pad else PALE)
	var row := row_height(group)
	var y := 353.+row*.5
	for action: StringName in Bindings.ACTIONS[group]:
		var pattern := "{"+String(action)+"}"
		ControlGlyphs.line(self,TEXT,Vector2(481,y),pattern,25,PAPER,213,HORIZONTAL_ALIGNMENT_CENTER,ControlGlyphs.Device.KEYBOARD)
		ControlGlyphs.line(self,TEXT,Vector2(709,y),pattern,25,PAPER,213,HORIZONTAL_ALIGNMENT_CENTER,ControlGlyphs.Device.PAD)
		y += row
	_panel()

func _panel() -> void:
	draw_rect(PANEL,Color("#0a1c29f5"))
	draw_rect(PANEL,RULE,false,1.5)
	draw_line(Vector2(1037,304),Vector2(1602,304),RULE,1.5)
	draw_string(MONO,Vector2(1037,280),"JOYSTICK    /    "+Bindings.GROUPS[group].to_upper(),HORIZONTAL_ALIGNMENT_LEFT,568,21,PALE)
	var action := listening if listening else focused
	var current := Bindings.primary(action,true) if Bindings.NAMES.has(action) else null
	_gamepad(current)
	var title := "Controles originales" if action == &"reset_controls" else "Volver"
	if current:
		title = Bindings.title(action,inverted)
	draw_string(HEAD,Vector2(1035,665),title.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,567,44,PAPER)
	var info := "Elegí una acción y pulsá la tecla o el botón que quieras usar."
	var confirm := ""
	if action == &"reset_controls":
		info = "Vas a recuperar las asignaciones originales de teclado y joystick de los cuatro grupos."
		if listening:
			info = "Se van a borrar tus cambios en todos los grupos."
			confirm = "Restablecer"
	elif _swap:
		info = "En uso por «"+Bindings.title(_occupied,inverted)+"»."
		confirm = "Intercambiar controles"
	elif listening:
		info = "Pulsá una tecla o un botón."
		if action in Bindings.AXIS_ACTIONS:
			info += " También podés mover una palanca o un gatillo."
		if _message:
			info = _message
	elif not current:
		info = "Los cambios se guardan en este equipo."
	elif action in Bindings.AXIS_ACTIONS and group == 0:
		info = "Elegí la acción. Después pulsá una tecla, un botón o mové la palanca o el gatillo."
	elif action == &"finish_practice":
		info = "Cierra la práctica de armamento y muestra el parte de impactos."
	elif action in [&"reply_first",&"reply_second"]:
		info = "Elegí esta respuesta cuando Torre te pida un informe en el tutorial de observación."
	elif group == 2:
		info = "Estas asignaciones se usan en el polígono de vuelo libre y la pasada rasante."
	elif group == 1:
		info = "Para las salidas de campaña y las prácticas de armamento y observación."
	draw_multiline_string(TEXT,Vector2(1037,707),info,HORIZONTAL_ALIGNMENT_LEFT,564,23,3,GOLD if listening else PALE)
	if confirm:
		draw_rect(CONFIRM,GOLD)
		draw_string(TEXT,CONFIRM.position+Vector2(0,42),confirm,HORIZONTAL_ALIGNMENT_CENTER,CONFIRM.size.x,26,INK)
	elif listening:
		var device := ControlGlyphs.Device.AUTO if action == &"pause_flight" else ControlGlyphs.Device.PAD
		ControlGlyphs.line(self,TEXT,Vector2(1037,798),"Para asignar {ui_cancel} mantené 1 s.",21,PALE,560,HORIZONTAL_ALIGNMENT_LEFT,device)
	draw_rect(Rect2(1001,850,636,106),Color("#0a1c29de"))
	var status := "Esperando control…" if listening else "Guardado automático"
	if confirm:
		status = "Confirmá el cambio"
	if _message and not listening:
		status = _message
	draw_circle(Vector2(1048,903),6.,GOLD if listening else Color("#94e1af"),true,-1.,true)
	draw_string(MONO,Vector2(1070,911),status.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,540,22,PAPER)

## Esquema de referencia. Comparte los símbolos con el HUD y señala también
## el sentido cuando el control es media palanca.
func _gamepad(current: InputEvent) -> void:
	draw_set_transform(Vector2(1319,463))
	var button: int = current.button_index if current is InputEventJoypadButton else -1
	var axis: int = current.axis if current is InputEventJoypadMotion else -1
	var edge := Color("#7898aa")
	var body := Color("#233e50")
	var shape := PackedVector2Array([Vector2(0,-70)])
	var curves := [
		[Vector2(85,-70),Vector2(169,-107),Vector2(203,-49)],
		[Vector2(232,-4),Vector2(256,144),Vector2(208,143)],
		[Vector2(170,143),Vector2(144,61),Vector2(99,61)],
		[Vector2(60,61),Vector2(44,55),Vector2(0,55)]]
	for c: Array in curves:
		var from := shape[-1]
		for i in range(1,17):
			shape.append(from.bezier_interpolate(c[0],c[1],c[2],i/16.))
	for i in range(shape.size()-2,-1,-1):
		shape.append(Vector2(-shape[i].x,shape[i].y))
	draw_colored_polygon(shape,body)
	draw_polyline(shape,edge,2.,true)
	for side in [-1,1]:
		var x: float = 145.*side
		var shoulder := InputEventJoypadButton.new()
		shoulder.button_index = JOY_BUTTON_LEFT_SHOULDER if side < 0 else JOY_BUTTON_RIGHT_SHOULDER
		var trigger := InputEventJoypadMotion.new()
		trigger.axis = JOY_AXIS_TRIGGER_LEFT if side < 0 else JOY_AXIS_TRIGGER_RIGHT
		ControlGlyphs.badge(self,trigger,Rect2(x-30,-138,60,30),axis == trigger.axis)
		ControlGlyphs.badge(self,shoulder,Rect2(x-44,-103,88,32),button == shoulder.button_index)
		var joy := Vector2(side*78.,23.)
		if side < 0 and not Bindings.playstation:
			joy = Vector2(-145,-17)
		var stick: int = 0 if side < 0 else 2
		var press := button == (JOY_BUTTON_LEFT_STICK if side < 0 else JOY_BUTTON_RIGHT_STICK)
		var lit := axis in [stick,stick+1] or press
		draw_circle(joy,37.,INK,true,-1.,true)
		draw_circle(joy,34.,GOLD if lit else edge,false,2.5,true)
		if lit and not press:
			var d := (Vector2.RIGHT if axis%2==0 else Vector2.DOWN)*signf(current.axis_value)
			var tip := joy+d*54.
			draw_colored_polygon(PackedVector2Array([tip,tip-d*14.+d.orthogonal()*10.,tip-d*14.-d.orthogonal()*10.]),GOLD)
			joy += d*7.
		draw_circle(joy,25.,GOLD if lit else body,true,-1.,true)
		var code := "L" if side < 0 else "R"
		draw_string(TEXT,joy+Vector2(-24,7),code+"3" if press else code,HORIZONTAL_ALIGNMENT_CENTER,48,19,INK if lit else PALE)
		var select := button == (JOY_BUTTON_BACK if side < 0 else JOY_BUTTON_START)
		var center := Vector2(side*48.,-23)
		draw_circle(center,15.,GOLD if select else INK,true,-1.,true)
		var paint := INK if select else PALE
		if side < 0:
			draw_rect(Rect2(center-Vector2(7,6),Vector2(10,8)),paint,false,1.5)
			draw_rect(Rect2(center-Vector2(3,2),Vector2(10,8)),paint,false,1.5)
		else:
			for j in [-5,0,5]:
				draw_line(center+Vector2(-7,j),center+Vector2(7,j),paint,1.7,true)
	var cross := Vector2(-145,-17) if Bindings.playstation else Vector2(-81,28)
	for id in 4:
		var d: Vector2 = [Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT,Vector2.UP][id]
		var face := InputEventJoypadButton.new()
		face.button_index = id as JoyButton
		var pos := Vector2(152,-12)+d*34.
		if id == button:
			draw_circle(pos,23.,GOLD,false,2.8,true)
		ControlGlyphs.badge(self,face,Rect2(pos-Vector2(18,18),Vector2(36,36)))
		var index: int = [JOY_BUTTON_DPAD_DOWN,JOY_BUTTON_DPAD_RIGHT,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_UP][id]
		draw_rect(Rect2(cross+d*16.-Vector2(10,10),Vector2(20,20)),GOLD if button == index else INK)
	draw_rect(Rect2(cross-Vector2(10,10),Vector2(20,20)),INK)
	draw_set_transform(Vector2.ZERO)
