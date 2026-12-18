extends Node
## F6 sobre tests/Personal.tscn. Reproduce el plan en bucle sin iniciar una partida.
## Se conservan cámara, audio y decorado para poder comparar en un mismo fotograma.
const MISSION := preload("res://data/campaign/trueno.tres")
const Actor := preload("res://src/world/hangar_actor.gd")
const MODELS := {
	&"uno": preload("res://tests/personal/uno.glb"),
	&"dos": preload("res://tests/personal/dos.glb"),
	&"jefe": preload("res://tests/personal/jefe.glb")
}
const PLANS := ["Hangar", "Carta", "Pilotos", "Operaciones"]

var film := MissionFilm.new()
var actors: Dictionary
var crew: Dictionary[StringName, Actor] = {}
var candidate := true
var info := CanvasLayer.new()
var strip := Control.new()
var signals: CanvasLayer
var angle := Vector2.ZERO
var zoom := 1.
var original: Transform3D
var focus: Vector3
var last_shot := -1

func _ready() -> void:
	var sea := SouthAtlantic.new()
	add_child(sea)
	sea.set_airframe(MISSION.airframe)
	add_child(film)
	var sequence := MISSION.briefing.duplicate() as FilmSequence
	sequence.shots = sequence.shots.slice(0,4)
	film.begin(sequence,MISSION,sea,Campaign.load_settings(),false)
	film.finished.connect(_select.bind(0))
	actors = film.stage.get("crew")
	for id in MODELS:
		var actor := Actor.new()
		(film.stage as FilmStage).people.add_child(actor)
		actor.transform = actors[id].transform
		actor.setup(id,MODELS[id])
		crew[id] = actor
	# Ocultar las indicaciones de la campaña que no se usan en esta escena.
	signals = film.radio.get_parent() as CanvasLayer
	film._overlay.hide()
	info.layer = 12
	add_child(info)
	info.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(_draw_strip)
	process_priority = 1
	_select(2)
	_switch(true)

func _switch(use_candidate: bool) -> void:
	candidate = use_candidate
	for id in actors:
		crew[id].visible = not candidate
		actors[id].visible = candidate
	strip.queue_redraw()

func _select(index: int) -> void:
	film.shot_index = index-1
	film.elapsed = 0.
	for i in index:
		film.elapsed += film.sequence.shots[i].seconds
	film.set_paused(false)
	film._next()
	film._process(0.)
	angle = Vector2.ZERO
	zoom = 1.
	last_shot = -1

func _process(_delta: float) -> void:
	if not film.paused or last_shot != film.shot_index:
		var shot := film.camera_shot()
		if last_shot != film.shot_index:
			angle = Vector2.ZERO
			zoom = 1.
			last_shot = film.shot_index
			strip.queue_redraw()
		original = film.camera.transform
		var distance := original.origin.distance_to(shot.target.lerp(shot.end_target,.5))
		focus = original.origin-original.basis.z*distance
		_pose()
	var orbit := Basis(Vector3.UP,angle.x)*original.basis*Basis(Vector3.RIGHT,angle.y)
	film.camera.transform = Transform3D(orbit,focus+orbit.z*original.origin.distance_to(focus)*zoom)

func _pose() -> void:
	# Ambas versiones usan la misma actuación. Sólo cambia el vestuario.
	for id in actors:
		var actor := actors[id] as Actor
		var base := crew[id]
		for bone in actor.rig.get_bone_count():
			base.rig.set_bone_pose_rotation(bone,actor.rig.get_bone_pose_rotation(bone))
		for shape in actor.face.get_blend_shape_count():
			base.face.set_blend_shape_value(shape,actor.face.get_blend_shape_value(shape))
		base.contact_shadows()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle.x -= event.relative.x*.006
		angle.y = clampf(angle.y-event.relative.y*.005,-1.1,1.1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(.3,zoom*.89)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(1.65,zoom/.89)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4:
				_select(event.keycode-KEY_1)
			KEY_TAB:
				film.toggle_portraits()
				angle = Vector2.ZERO
				zoom = 1.
				last_shot = -1
			KEY_V:
				if not film.portraits_only:
					_switch(not candidate)
			KEY_SPACE:
				film.set_paused(not film.paused)
				strip.queue_redraw()
			KEY_R:
				angle = Vector2.ZERO
				zoom = 1.
			KEY_H:
				info.visible = not info.visible
				signals.visible = info.visible
			KEY_ESCAPE:
				set_process_input(false)
				set_process(false)
				film.set_paused(false)
				film.stop()
				# Dar tiempo al mezclador de audio para soltar las voces incluso a paso fijo.
				var end := Time.get_ticks_msec()+220
				while Time.get_ticks_msec()<end:
					await get_tree().process_frame
				get_tree().quit()

func _draw_strip() -> void:
	var w := strip.size.x
	strip.draw_rect(Rect2(0,0,w,67),Color("#081015ed"))
	var caption := "B   /   Uniformes" if candidate else "A   /   Base"
	if film.portraits_only:
		caption = "Retratos"
	strip.draw_string(FlightRadio.MONO,Vector2(36,44),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,26,FlightRadio.GOLD)
	strip.draw_string(FlightRadio.FACE,Vector2(366,44),PLANS[film.shot_index],HORIZONTAL_ALIGNMENT_LEFT,-1,26,FlightRadio.PAPER)
	var toggle := "Seguir" if film.paused else "Pausa"
	var swap := "Tab  Modelos 3D" if film.portraits_only else "Tab  Retratos   V  Ropa"
	var keys := "1–4  Plano   "+swap+"   Espacio  "+toggle+"   Ratón  Girar / zoom   R  Centrar   H  Ocultar"
	strip.draw_string(FlightRadio.MONO,Vector2(575,44),keys,HORIZONTAL_ALIGNMENT_RIGHT,w-611,21,FlightRadio.ICE)
