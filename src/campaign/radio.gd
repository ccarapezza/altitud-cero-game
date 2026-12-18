class_name FlightRadio
extends Control
## Un canal por salida. La animación sigue la posición de la toma aun a volumen cero.

const PILOT := preload("res://assets/textures/piloto.png")
const TOWER := preload("res://assets/textures/torre.png")
const FACE := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const PAPER := Color("#f6f0dd")
const GOLD := Color("#ffc174")

var definition: MissionDef
var voice := AudioStreamPlayer.new()
var portraits := true
var subtitles := true
var reduced := false
var key: StringName
var pose := 0
var level := 0
var _time := 0.0
var _line: Dictionary

func _ready() -> void:
	texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(voice)
	mouse_filter = MOUSE_FILTER_IGNORE

func play(id: StringName) -> void:
	_line = definition.dialogue.LINES[id]
	key = id
	_time = 0
	pose = 0
	voice.stream = _line.audio
	voice.play()
	queue_redraw()

func clear() -> void:
	if not key.is_empty():
		voice.stop()
		key = &""
		queue_redraw()

func _process(delta: float) -> void:
	if key.is_empty():
		return
	var duration := voice.stream.get_length()
	_time = voice.get_playback_position() + AudioServer.get_time_since_last_mix() if voice.playing else _time+delta
	if _time >= duration:
		key = &""
		queue_redraw()
		return
	var levels: String = _line.levels
	var index := clampi(int(_time/duration * levels.length()),0,levels.length()-1)
	level = levels.unicode_at(index) - 48
	var blink_at: float = {&"llamada":1.13,&"respuesta":1.84,&"duda":1.73,&"recibido":1.3}.get(key,-2.0)
	var down := key != &"repetir" and _time>.84 and _time<1.21
	if reduced:
		pose = 0
	elif _time>=blink_at and _time<blink_at+.11:
		pose = 3
	elif _line.speaker == "piloto":
		pose = 2 if down else int(_time>.18 and _time<duration-.28)
	else:
		pose = 2 if level>=7 else int(level>=2)
	modulate.a = 1.0 if reduced else clampf(minf(_time,duration-_time)/.11,0,1)
	queue_redraw()

func _draw() -> void:
	if key.is_empty():
		return
	var pilot: bool = _line.speaker == "piloto"
	var speaker := str(definition.callsign).to_upper() if pilot else "TORRE"
	var x := 56.0
	if portraits:
		draw_rect(Rect2(x-2,46,224,266),Color("#a4a7a1"))
		draw_rect(Rect2(x,48,220,262),Color("#151b20"))
		var sheet := PILOT if pilot else TOWER
		var half := sheet.get_width()*.5
		draw_texture_rect_region(sheet,Rect2(x+2,50,216,216),Rect2((pose%2)*half,floorf(pose*.5)*half,half,half))
		draw_circle(Vector2(x+19,287),6,GOLD)
		draw_string(MONO,Vector2(x+37,295),speaker,HORIZONTAL_ALIGNMENT_LEFT,-1,23,PAPER)
		for i in range(level):
			draw_rect(Rect2(x+146+i*7,280,4,15),GOLD)
		x += 240
	if subtitles:
		var location := definition.unit+"  ·  "+definition.airframe.designation if pilot else definition.station
		if not portraits:
			location = speaker+"  /  "+location
		draw_rect(Rect2(x,48,604,157),Color("#0b161ee8"))
		draw_rect(Rect2(x,48,5,157),GOLD)
		draw_string(MONO,Vector2(x+26,86),location.to_upper(),HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color("#bbdaec"))
		draw_multiline_string(FACE,Vector2(x+26,132),_line.line,HORIZONTAL_ALIGNMENT_LEFT,550,31,2)
