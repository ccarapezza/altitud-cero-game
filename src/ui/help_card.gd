class_name HelpCard
extends Control
## Widget: tarjeta de ayuda. Qué hay que hacer en el escenario de prueba, paso a paso, y todos los
## mandos (teclado y joystick). Lee SOLO `state` (`help_open`). El juego sigue corriendo debajo.

var state: HudState
var training := false

const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const FACE := FlightPanel.FACE
const MONO := FlightPanel.NUM
const PAPER := FlightPanel.WHITE
const GOLD := FlightPanel.AMBER
const ICE := Color("#bcdae8")
const EDGE := Color("#bcdae841")
const CARD := Vector2(1536,790)
const STEPS := [
	["01   INGRESO","Volá hacia el rombo amarillo. Para virar, incliná el avión y tirá de la palanca. Para un rulo, mantenela atrás. Para un tonel, al costado."],
	["02   PICADA","Cuando te lo pida la guía, bajá el morro. Con asistencia, soltá al ver el aviso. En manual, levantá el morro a tiempo."],
	["03   RASANTE","Por debajo de 40 m ganás empuje y daño, gastás más combustible y cuesta detectarte. Activá EMCON, fijá un buque y lanzá el Exocet. Sin misiles, soltá bombas al pasar por encima."],
]
const ROWS := [
	["Bajar / subir morro","{pitch_up}   {pitch_down}"],
	["Izquierda / derecha","{roll_left}   {roll_right}"],
	["Timón","{yaw_left}   {yaw_right}"],
	["Más / menos gas","{throttle_up}   {throttle_down}"],
	["Cañón","{fire_cannon}"],["Bomba","{drop_bomb}"],["Fijar blanco","{cycle_lock}"],
	["Exocet","{launch_exocet}"],["EMCON","{toggle_emcon}"],["Cámara","{toggle_camera}"],
	["Reiniciar intento","{restart_mission}"],["Ayuda","{toggle_help}"],
]

var _was_open := false


func _ready() -> void:
	Bindings.changed.connect(queue_redraw)


func _process(_delta: float) -> void:
	if state == null:
		return
	if state.help_open != _was_open:   # sólo se redibuja al abrir o cerrar
		_was_open = state.help_open
		queue_redraw()


func _draw() -> void:
	if state == null or not state.help_open:
		return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#06152377"))
	draw_set_transform((size-CARD)*.5)
	draw_rect(Rect2(Vector2.ZERO,CARD),Color("#091923f7"))
	draw_rect(Rect2(Vector2.ZERO,CARD),EDGE,false,2.)
	draw_string(HEAD,Vector2(44,88),"POLÍGONO",HORIZONTAL_ALIGNMENT_LEFT,-1,71,PAPER)
	draw_string(MONO,Vector2(390,81),"ENTRENAMIENTO DE COMBATE",HORIZONTAL_ALIGNMENT_LEFT,-1,21,ICE)
	ControlGlyphs.line(self,FACE,Vector2(982,79),"{toggle_help}   Cerrar ayuda",25,PAPER,508,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(Vector2(44,118),Vector2(1492,118),EDGE,2.)
	draw_line(Vector2(886,149),Vector2(886,702),EDGE,2.)
	draw_string(MONO,Vector2(44,167),"ACCIÓN",HORIZONTAL_ALIGNMENT_LEFT,-1,20,ICE)
	draw_string(MONO,Vector2(364,167),"TECLADO",HORIZONTAL_ALIGNMENT_LEFT,-1,20,ICE if state.use_pad else GOLD)
	draw_string(MONO,Vector2(622,167),"JOYSTICK",HORIZONTAL_ALIGNMENT_LEFT,-1,20,GOLD if state.use_pad else ICE)
	for i in ROWS.size():
		var y := 214.+42.5*i
		var keys: String = "{pitch_down}   {pitch_up}" if state.inverted and i == 0 else ROWS[i][1]
		draw_string(FACE,Vector2(44,y),ROWS[i][0],HORIZONTAL_ALIGNMENT_LEFT,318,25,PAPER)
		ControlGlyphs.line(self,FACE,Vector2(364,y),keys,24,ICE,242,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.KEYBOARD)
		ControlGlyphs.line(self,FACE,Vector2(622,y),keys,24,ICE,240,HORIZONTAL_ALIGNMENT_LEFT,ControlGlyphs.Device.PAD)
	for i in STEPS.size():
		var pos := Vector2(937,167+i*170)
		draw_string(MONO,pos,STEPS[i][0],HORIZONTAL_ALIGNMENT_LEFT,-1,21,GOLD)
		draw_multiline_string(FACE,pos+Vector2(0,39),STEPS[i][1],HORIZONTAL_ALIGNMENT_LEFT,555,22,-1,PAPER)
	draw_line(Vector2(44,713),Vector2(1492,713),EDGE,2.)
	draw_string(FACE,Vector2(44,760),"El vuelo sigue mientras consultás esta ayuda.",HORIZONTAL_ALIGNMENT_LEFT,-1,22,ICE)
	if training:
		var back := "Mantené {toggle_help} para volver al menú" if state.use_pad else "{ui_cancel}   Volver al menú"
		ControlGlyphs.line(self,FACE,Vector2(740,760),back,22,ICE,750,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform(Vector2.ZERO)
