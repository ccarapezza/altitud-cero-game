extends Node
## F6 sobre tests/Personal.tscn. Reproduce el plan en bucle sin iniciar una partida.
## Se conservan cámara, audio y decorado para poder comparar en un mismo fotograma.
# El banco de 17 voces de relevo corresponde al guion del tutorial.
const MISSION := preload("res://data/campaign/observacion.tres")
const Actor := preload("res://src/world/hangar_actor.gd")
const MODELS := {
	&"uno": preload("res://tests/personal/uno.glb"),
	&"dos": preload("res://tests/personal/dos.glb"),
	&"jefe": preload("res://tests/personal/jefe.glb")
}
const PLANS := ["Hangar", "Carta", "Pilotos", "Operaciones", "Salida"]

const Studio := preload("res://tests/personal/vestuario.gd")
const Recast := preload("res://tests/personal/relevo.gd")
var suite: Studio
var film: MissionFilm
var sea := SouthAtlantic.new()
var mission: MissionDef = MISSION
var height := .99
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
var last_shot: FilmShot
var nape := false

func _ready() -> void:
	add_child(sea)
	sea.set_airframe(MISSION.airframe)
	_load_film()
	info.layer = 12
	add_child(info)
	info.add_child(strip)
	strip.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.draw.connect(_draw_strip)
	process_priority = 1

func _load_film() -> void:
	if film:
		film.stop()
		film.hide()
		signals.hide()
		film.queue_free()
		crew.clear()
	film = MissionFilm.new()
	add_child(film)
	film.begin(mission.briefing,mission,sea,Campaign.load_settings(),false)
	film.finished.connect(_select.bind(0))
	if mission!=MISSION:
		film.stage.get_node("Mesa").position = Recast.OFFSET
	actors = film.stage.get("crew")
	for id in MODELS:
		var actor := Actor.new()
		(film.stage as FilmStage).people.add_child(actor)
		actor.transform = actors[id].transform
		var post := mission.roster.at(id)
		actor.setup(post,actors[id].place,MODELS[post.member.body.get_file().get_basename()])
		crew[id] = actor
	# Ocultar las indicaciones de la campaña que no se usan en esta escena.
	signals = film.radio.get_parent() as CanvasLayer
	film._overlay.hide()
	signals.visible = info.visible
	_select(0)
	_switch(true)

func _switch(use_candidate: bool) -> void:
	candidate = use_candidate
	for id in actors:
		crew[id].visible = not candidate
		actors[id].visible = candidate
	strip.queue_redraw()

func _select(index: int, question := false) -> void:
	nape = false
	film.shot_index = index-1
	film.elapsed = 0.
	for i in index:
		film.elapsed += film.shot_length(film.sequence.shots[i])
	film.set_paused(false)
	film._next()
	var start := film._reverse_at if question and is_finite(film._reverse_at) else 0.
	if start > 0.:
		# Reconstruir la mirada a la carta y la pausa antes del contraplano.
		# Un único salto aplicaría todo ese tiempo al primer gesto de Uno.
		var volume := film.radio.voice.volume_db
		film.radio.voice.volume_db = -80.
		for at: float in [start-film.radio.bank.gap-.8,start-.008]:
			var step := at-film._shot_time
			if step > 0.:
				film.radio._process(step)
				film._process(step)
		film.radio.voice.volume_db = volume
		start -= film._shot_time
		film.radio._process(start)
	film._process(start)
	angle = Vector2.ZERO
	zoom = 1.
	last_shot = null

func _inspect(index: int) -> void:
	if not suite:
		film.set_paused(true)
		film.stage.hide()
		signals.hide()
		suite = Studio.new()
		add_child(suite)
	suite.display(mission.roster.at([&"uno",&"dos",&"jefe"][index]))
	angle = Vector2.ZERO
	zoom = 1.
	height = .99
	strip.queue_redraw()

func _leave_studio() -> void:
	if not suite:
		return
	suite.free()
	suite = null
	film.stage.show()
	film.camera.make_current()
	signals.visible = info.visible
	strip.queue_redraw()

func _process(_delta: float) -> void:
	if suite:
		suite.frame(angle,zoom,height)
		return
	if not film.paused or last_shot != film.camera_shot():
		var shot := film.camera_shot()
		if last_shot != shot:
			angle = Vector2.ZERO
			zoom = 1.
			nape = nape and shot == film.sequence.shots[0].reverse
			last_shot = shot
			strip.queue_redraw()
		if nape:
			_frame_nape()
		else:
			original = film.camera.transform
			if mission!=MISSION:
				original.origin += Recast.OFFSET
			var distance := film.camera.position.distance_to(shot.target.lerp(shot.end_target,.5))
			focus = original.origin-original.basis.z*distance
		_pose()
	var orbit := Basis(Vector3.UP,angle.x)*original.basis*Basis(Vector3.RIGHT,angle.y)
	film.camera.transform = Transform3D(orbit,focus+orbit.z*original.origin.distance_to(focus)*zoom)

func _frame_nape() -> void:
	# El eje del giro pasa por el cráneo aunque el actor se incline sobre la mesa.
	var actor := actors[&"uno"] as Actor
	var rig := actor.rig
	var head := rig.find_bone("head")
	var frame := film.global_transform.affine_inverse()*rig.global_transform \
			*rig.get_bone_global_pose(head)*rig.get_bone_global_rest(head).affine_inverse()
	focus = frame*(rig.get_bone_global_rest(head).origin+Vector3.UP*.043)
	var offset := frame.basis*Vector3(.27,.21,-.416)
	original = Transform3D(Basis.looking_at(-offset,Vector3.UP),focus+offset)

func _pose() -> void:
	# La base conserva la apertura por volumen aunque el guía use visemas.
	if candidate or film.portraits_only:
		return
	for id in actors:
		var actor := actors[id] as Actor
		var base := crew[id]
		base.transform = actor.transform
		base.departure = actor.departure
		for bone in actor.rig.get_bone_count():
			base.rig.set_bone_pose_rotation(bone,actor.rig.get_bone_pose_rotation(bone))
		var line := film.radio.current
		base.face.set_blend_shape_value(0,film.radio.strength() if line and line.role and line.role.id==id else 0.)
		base.face.set_blend_shape_value(1,actor.face.get_blend_shape_value(1))
		base.contact_shadows()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and suite and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		height = clampf(height+event.relative.y*.003*zoom,.06,1.84)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		angle.x -= event.relative.x*.006
		angle.y = clampf(angle.y-event.relative.y*.005,-1.1,1.1)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:
			zoom = maxf(.13 if suite else .3,zoom*.89)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:
			zoom = minf(1.65,zoom/.89)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_0,KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_S,KEY_TAB]:
			_leave_studio()
		match event.keycode:
			KEY_0:
				mission = Recast.recast(MISSION) if mission==MISSION else MISSION
				_load_film()
			KEY_7, KEY_8, KEY_9:
				_inspect(event.keycode-KEY_7)
			KEY_C:
				if suite:
					suite.cycle()
					strip.queue_redraw()
			KEY_F:
				if suite:
					var eyes := suite.figure.rig.get_node("Ojos") as MeshInstance3D
					height = eyes.get_aabb().get_center().y-.046
					angle = Vector2.ZERO
					zoom = .19
			KEY_U:
				if suite:
					height = suite.figure._rest("upperarm_l").y+.045
					angle = Vector2(.33,-.18)
					zoom = .26
			KEY_1, KEY_2, KEY_3, KEY_4:
				_select(event.keycode-KEY_1)
			KEY_S:
				if film.portraits_only:
					film.toggle_portraits()
				_select(4)
			KEY_5, KEY_6:
				if event.keycode==KEY_6 and film.portraits_only:
					film.toggle_portraits()
				_select(0,true)
				nape = event.keycode==KEY_6
			KEY_TAB:
				film.toggle_portraits()
				angle = Vector2.ZERO
				zoom = 1.
				last_shot = null
			KEY_V:
				if not film.portraits_only and not suite:
					_switch(not candidate)
					_pose()
			KEY_SPACE:
				if suite:
					return
				film.set_paused(not film.paused)
				strip.queue_redraw()
			KEY_R:
				height = .99
				angle = Vector2.ZERO
				zoom = 1.
			KEY_H:
				info.visible = not info.visible
				signals.visible = info.visible and not suite
			KEY_M:
				film.radio.voice.volume_db = -1. if film.radio.voice.volume_db<=-80. else -80.
				strip.queue_redraw()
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
	var scale_ui := clampf(w/1470.,.62,1.)
	strip.draw_rect(Rect2(0,0,w,78*scale_ui),Color("#081015ed"))
	var title: String = "Trueno Uno" if film.camera_shot()==film.sequence.shots[0].reverse else PLANS[film.shot_index]
	if nape:
		title = "Uno · Nuca"
	var caption := "Campaña" if candidate else "Base"
	if film.portraits_only:
		caption = "Retratos"
	var options := "Tab Retratos  ·  V Versión  ·  Espacio Pausa  ·  M Voz  ·  H Texto"
	if suite:
		title = suite.subject.callsign+"   /   "+suite.variants[suite.index].resource_path.get_file().get_basename().capitalize()
		caption = "Vestuario"
		options = ("C Equipo  ·  " if suite.variants.size()>1 else "")+"U Uniforme  ·  F Rostro  ·  Botón derecho Altura"
	if mission!=MISSION:
		caption = "Relevo"
	var keys := "1–4 Planos   S Salida   5 Pregunta   6 Nuca   7–9 Cuerpo entero   0 Reparto   Arrastrar Giro   Rueda Zoom   R Centrar"
	var font_size := roundi(22*scale_ui)
	strip.draw_string(FlightRadio.FACE,Vector2(26,30)*scale_ui,caption+"    /    "+title,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,FlightRadio.GOLD)
	strip.draw_string(FlightRadio.MONO,Vector2(w*.43,29*scale_ui),options,HORIZONTAL_ALIGNMENT_RIGHT,w*.57-25,roundi(18*scale_ui),FlightRadio.PAPER)
	strip.draw_string(FlightRadio.MONO,Vector2(26,60)*scale_ui,keys,HORIZONTAL_ALIGNMENT_LEFT,w-42,roundi(18*scale_ui),FlightRadio.ICE)
