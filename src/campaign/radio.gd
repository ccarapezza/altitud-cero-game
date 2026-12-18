class_name FlightRadio
extends Control
## Un canal compartido por el vuelo y las secuencias. Cada disparo sustituye
## el bloque anterior. El reloj avanza incluso sin tarjeta de sonido.

const FACE := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const PAPER := Color("#f6f0dd")
const GOLD := Color("#ffc174")
const ICE := Color("#b5dbeb")

var bank: DialogueBank
var voice := AudioStreamPlayer.new()
var portraits := true
var subtitles := true
var reduced := false
var cinematic := false
var in_person := false
var key: StringName
var current: RadioCue
var portrait: RadioPortrait
var _screen: SubViewport
var _photo := TextureRect.new()
var _signal := ShaderMaterial.new()
var _cutouts := false
var _silhouette := ShaderMaterial.new()
var _entries: Array[DialogueBank.Entry] = []
var _cursor := 0
var _clock := 0.
var _level := 0.
var _cast := {}

func _ready() -> void:
	add_child(voice)
	_signal.shader = preload("res://shaders/senal.gdshader")
	_silhouette.shader = preload("res://shaders/retrato_hangar.gdshader")
	_photo.material = _signal
	_photo.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_photo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_photo.size = Vector2(214,214)
	_photo.mouse_filter = MOUSE_FILTER_IGNORE
	_photo.show_behind_parent = true
	_photo.hide()
	add_child(_photo)
	mouse_filter = MOUSE_FILTER_IGNORE

func strength() -> float:
	return _level

func progress() -> float:
	if not current:
		return 0.
	var entry := _entries[_cursor]
	return clampf((_clock-entry.start)/(entry.end-entry.start),0.,1.)

func configure(settings: Dictionary) -> void:
	portraits = settings.faces
	subtitles = settings.subtitles or not settings.voice
	reduced = settings.reduced
	voice.volume_db = -1. if settings.voice else -80.
	if current:
		_show_actor()
		queue_redraw()

func _studio() -> void:
	_screen = SubViewport.new()
	_screen.size = Vector2i(320,320)
	_screen.own_world_3d = true
	_screen.msaa_3d = Viewport.MSAA_2X
	_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_screen)
	var camera := Camera3D.new()
	camera.position = Vector3(0.,-.19,5.4)
	camera.fov = 36.5
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#273f50")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#bbd3fa")
	env.ambient_light_energy = .67
	camera.environment = env
	_screen.add_child(camera)
	for rim in [false,true]:
		var light := DirectionalLight3D.new()
		light.light_energy = 2.1 if rim else 1.7
		light.light_color = Color("#9ddafb" if rim else "#ffdfb8")
		light.rotation_degrees = Vector3(-20,137,0) if rim else Vector3(-28,-39,0)
		_screen.add_child(light)

func show_cutouts(active: bool) -> void:
	if not in_person:
		return
	_cutouts = active
	_show_actor()
	queue_redraw()

func _show_actor() -> void:
	_photo.hide()
	if portrait:
		portrait.hide()
		portrait = null
	if _screen:
		_screen.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not current or not current.role:
		return
	if in_person:
		var sheet := current.role.cutout
		if not _cutouts or not sheet:
			return
		if not _cast.has(sheet):
			var bust := RadioPortrait.new()
			bust.sheet = sheet
			add_child(bust)
			_cast[sheet] = bust
		portrait = _cast[sheet]
		_photo.material = _silhouette
		_photo.flip_h = current.side==RadioCue.Side.RIGHT
	else:
		var scene := current.role.avatar
		if not portraits or not scene:
			return
		if not _cast.has(scene):
			var head := scene.instantiate()
			if not head is RadioPortrait:
				head.free()
				push_warning("El retrato requiere RadioPortrait en la raíz.")
				return
			if head.sheet:
				add_child(head)
			else:
				if not _screen:
					_studio()
				_screen.add_child(head)
			_cast[scene] = head
		portrait = _cast[scene]
	portrait.show()
	var age := maxf(0.,_clock-_entries[_cursor].start)
	portrait.speak(age,_level,reduced)
	if portrait.sheet:
		_photo.texture = portrait.sheet
		_photo.show()
		if not in_person:
			_signal.set_shader_parameter(&"motion",0. if reduced else 1.)
		_tune(age)
	else:
		_screen.render_target_update_mode = SubViewport.UPDATE_ONCE if reduced else SubViewport.UPDATE_ALWAYS

func _tune(age: float) -> void:
	_photo.material.set_shader_parameter(&"cell",Vector2(portrait.pose % 2, floori(portrait.pose*.5)))
	if not in_person:
		_signal.set_shader_parameter(&"frame",floorf(age*24.))

func play(track: StringName) -> void:
	clear()
	if bank:
		_entries = bank.schedule(track)
		_process(0.)

func _silence() -> void:
	voice.stop()
	key = &""
	current = null
	_level = 0.
	_show_actor()
	queue_redraw()

func clear() -> void:
	_entries.clear()
	_cursor = 0
	_clock = 0.
	if current:
		_silence()

func _process(delta: float) -> void:
	if _cursor >= _entries.size():
		return
	_clock += delta
	while _clock >= _entries[_cursor].end:
		if current:
			_silence()
		_cursor += 1
		if _cursor == _entries.size():
			return
	var entry := _entries[_cursor]
	var age := _clock-entry.start
	if age < 0.:
		return
	if not current:
		current = entry.cue
		key = current.id
		if current.audio and age < current.audio.get_length():
			voice.stream = current.audio
			voice.play(age)
		_show_actor()
	var spoken := age
	# En el hangar la actuación sigue el reloj del plano, también al grabar a paso fijo.
	if voice.playing and not in_person:
		spoken = voice.get_playback_position()+AudioServer.get_time_since_last_mix()
	_level = current.level(spoken)
	if portrait and not reduced:
		portrait.speak(age,_level,false)
		if portrait.sheet:
			_tune(age)
	modulate.a = 1. if reduced else clampf(minf(age,entry.end-_clock)/.11,0.,1.)
	queue_redraw()

func _draw() -> void:
	if not current:
		return
	var side := current.side == RadioCue.Side.RIGHT
	var caption := subtitles or not current.audio or not portrait and voice.volume_db <= -80.
	var badge := current.role.badge.to_upper() if current.role else ""
	if in_person:
		if portrait:
			_conversation(badge,side,caption)
		elif caption:
			_subtitle(badge)
		return
	var width := minf(680.,size.x-420.)
	var span := (224. if portrait else 0.) + (width if caption else 0.)
	var x := size.x-span-64. if side else 64.
	var y := size.y-328. if cinematic else (282. if side else 48.)
	if portrait:
		var origin := Vector2(x+(span-214. if side else 0.),y)
		draw_rect(Rect2(origin-Vector2.ONE,Vector2(216,216)),Color("#abc1c7"),false,2.)
		if portrait.sheet:
			_photo.position = origin
		else:
			draw_texture_rect(_screen.get_texture(),Rect2(origin,Vector2(214,214)),false)
		if not caption:
			draw_rect(Rect2(origin+Vector2(0,168),Vector2(214,46)),Color("#091620dc"))
			draw_string(MONO,origin+Vector2(9,200),badge,HORIZONTAL_ALIGNMENT_LEFT,198,22,GOLD)
		if not side:
			x += 224.
	if caption:
		var shown := Vector2(x,y+(40. if cinematic else 0.))
		var rows := ceili(FACE.get_multiline_string_size(current.text,HORIZONTAL_ALIGNMENT_LEFT,width-54.,30).y/FACE.get_height(30))
		var height := 78.+maxi(2,rows)*FACE.get_height(30)
		draw_rect(Rect2(shown,Vector2(width,height)),Color("#08141df0"))
		draw_rect(Rect2(shown,Vector2(5,height)),GOLD)
		var line := badge
		if current.role and not current.role.location.is_empty():
			line += "   /   "+current.role.location.to_upper()
		draw_string(MONO,shown+Vector2(25,42),line,HORIZONTAL_ALIGNMENT_LEFT,width-115,22,ICE)
		for i in 9:
			var color := GOLD if i < roundi(9.*_level) else Color("#485860")
			draw_rect(Rect2(shown+Vector2(width-82+7*i,26),Vector2(4,16)),color)
		draw_multiline_string(FACE,shown+Vector2(25,92),current.text,HORIZONTAL_ALIGNMENT_LEFT,width-54.,30)

func _conversation(badge: String, right: bool, caption: bool) -> void:
	var base := size.y-79.
	var extent := minf(size.x*.248,(base-74.)*.6)
	_photo.size = Vector2.ONE*extent
	_photo.position = Vector2(size.x-extent if right else 0.,base-extent)
	var limit := minf(size.x-extent-158.,1160.)
	var align := HORIZONTAL_ALIGNMENT_RIGHT if right else HORIZONTAL_ALIGNMENT_LEFT
	var area := FACE.get_multiline_string_size(current.text,align,limit,36) if caption else Vector2.ZERO
	var width := maxf(area.x,MONO.get_string_size(badge,align,-1,25).x)+80.
	var height := area.y+76.
	var x := size.x-extent-width-20. if right else extent+20.
	var y := base-height-42.
	draw_rect(Rect2(x,y,width,height),Color("#081017e6"))
	draw_rect(Rect2(x+width-5. if right else x,y,5.,height),GOLD)
	draw_string(MONO,Vector2(x+38.,y+42.),badge,align,width-76.,25,GOLD)
	if caption:
		draw_multiline_string(FACE,Vector2(x+38.,y+93.),current.text,align,width-76.,36,-1,PAPER)

func _subtitle(badge: String) -> void:
	var w := minf(size.x-166.,1470.)
	var text_size := FACE.get_multiline_string_size(current.text,HORIZONTAL_ALIGNMENT_CENTER,w,34)
	var h := text_size.y + (58. if badge else 24.)
	var y := size.y-105.-h
	var span := maxf(text_size.x, MONO.get_string_size(badge,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)+70.
	draw_rect(Rect2((size.x-span)*.5,y,span,h),Color("#090e12cc"))
	if badge:
		draw_string(MONO,Vector2(0,y+32),badge,HORIZONTAL_ALIGNMENT_CENTER,size.x,23,GOLD)
	draw_multiline_string(FACE,Vector2((size.x-w)*.5,y+(73. if badge else 45.)),current.text,HORIZONTAL_ALIGNMENT_CENTER,w,34,-1,PAPER)
