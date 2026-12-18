extends Node
## Contrato de los recursos de diálogo, la secuencia y la entrega de mandos.
const Actor := preload("res://src/world/hangar_actor.gd")
var failures := 0
var game: Campaign

func _ready() -> void:
	_test.call_deferred()

func _check(ok: bool, what: String) -> void:
	print("OK     " if ok else "FALLA  ",what)
	if not ok:
		failures += 1

func _channel() -> void:
	var bank := DialogueBank.new()
	var title := RadioCue.new()
	title.id = &"primera"
	title.track = &"prueba"
	title.text = "Una línea sin grabación"
	title.at = 1.
	title.minimum = 3.
	title.side = RadioCue.Side.RIGHT
	var second := title.duplicate() as RadioCue
	second.id = &"segunda"
	second.at = 1.25
	bank.cues = [title,second]
	var schedule := bank.schedule(&"prueba")
	_check(schedule.size()==2 and schedule[1].start >= schedule[0].end+bank.gap,
		"dos voces en el mismo canal se separan incluso con tiempos superpuestos")
	var channel := FlightRadio.new()
	channel.bank = bank
	add_child(channel)
	channel.set_process(false)
	channel.play(&"prueba")
	channel._process(.9)
	_check(not channel.current,"el comienzo diferido respeta el silencio")
	channel._process(.3)
	_check(channel.key==title.id and not channel.voice.playing and not channel.portrait,
		"admite una línea sin audio ni retrato")
	channel._process(3.4)
	_check(channel.key==second.id,"avanza al siguiente texto sin consultar un reloj de audio")
	channel.play(&"ausente")
	_check(not channel.current and not channel.voice.playing,"cambiar de bloque libera voz y texto")
	channel.queue_free()

func _uniform(actor: Actor) -> bool:
	var suit := actor.rig.get_node("Uniforme") as MeshInstance3D
	var fabric := suit.material_override as ShaderMaterial
	var trim := actor.rig.get_node("Herrajes") as MeshInstance3D
	var metal := trim.get_active_material(0) as StandardMaterial3D
	if not fabric or fabric.shader!=preload("res://shaders/indumentaria.gdshader"):
		return false
	for layer in [&"tejido",&"pliegues",&"oclusion"]:
		if not fabric.get_shader_parameter(layer) is Texture2D:
			return false
	# La mitad superior del atlas contiene insignias. Nunca va sobre las mangas.
	var uv2: PackedVector2Array = suit.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV2]
	var leather := false
	for uv in uv2:
		if uv.y<.5:
			return false
		leather = leather or uv.x>.5
	var skin := actor.face.material_override as ShaderMaterial
	return not uv2.is_empty() and leather==(actor.id==&"jefe") and metal.metallic>.6 \
			and actor.rig.get_bone_count()==53 and actor.face.get_blend_shape_count()==2 \
			and skin.shader==preload("res://shaders/piel_hangar.gdshader") and skin.get_shader_parameter(&"albedo")!=null

func _tab() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_TAB
	key.pressed = true
	game._input(key)

func _supports(actor: Actor) -> bool:
	var r := actor._joint("hand_r")
	var l := actor._joint("hand_l")
	if absf(r.y-1.099)>.002:
		return false
	if actor.id==&"dos":
		return l.distance_to(Vector3(.526,1.3815,.183))<.001
	return absf(l.y-1.099)<.002

func _test_reduced_plan() -> void:
	game._play_film(game.mission.briefing)
	var crew: Dictionary = game.film.stage.get("crew")
	var chief := crew[&"jefe"] as Actor
	var wrist := chief._joint("hand_r")
	var shoulder := chief._joint("upperarm_l")
	for i in 52:
		await get_tree().process_frame
	_check(game.film.radio.key==&"previa" and wrist.is_equal_approx(chief._joint("hand_r"))
			and shoulder.is_equal_approx(chief._joint("upperarm_l")),
			"reducir movimiento conserva la postura durante el diálogo del hangar")
	game._finish_film()

func _test_portraits(film: MissionFilm) -> void:
	var radio := film.radio
	var cam := film.camera.transform
	var voice := radio.voice.stream
	var progress := radio.progress()
	var people := (film.stage as FilmStage).people
	_tab()
	await get_tree().process_frame
	_check(film.paused and film.portraits_only and not people.visible and cam!=film.camera.transform
			and radio.voice.stream==voice and radio.voice.stream_paused and radio.progress()==progress,
			"Tab durante la pausa cambia el plano sin reiniciar la frase")
	_check(radio.portrait and radio._photo.visible and not radio._screen
			and radio.portrait.sheet==preload("res://assets/textures/hangar/jefe.png")
			and radio._photo.material.shader==preload("res://shaders/retrato_hangar.gdshader"),
			"Operaciones usa su silueta sin señal de cinta ni ventana 3D")
	_tab()
	_check(not film.portraits_only and people.visible and cam.is_equal_approx(film.camera.transform)
			and not radio.portrait and not radio._photo.visible,"Tab recupera el elenco y el plano original")

func _test() -> void:
	_channel()
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	game._apply()
	var bank := game.mission.dialogue
	var valid := true
	var roles := {}
	var ids := {}
	for cue in bank.cues:
		valid = valid and not ids.has(cue.id) and not cue.text.is_empty() and cue.audio != null and not cue.audio.has_loop()
		valid = valid and cue.role != null and not cue.role.id.is_empty() and not cue.levels.is_empty()
		ids[cue.id] = true
		roles[cue.role] = true
	_check(valid and ids.size()==24 and roles.size()==4,"24 tomas, cuatro identidades y audios de una sola reproducción")
	game.choose(&"brief")
	game.choose(&"plan")
	var film := game.film
	for i in 32:
		await get_tree().process_frame
	var cam := film.camera.transform
	var time := film.elapsed
	var crew: Dictionary = film.stage.get("crew")
	for id in crew:
		_check(_uniform(crew[id]),"piel, vestuario, herrajes y esqueleto de "+String(id))
	var rig := (crew[&"jefe"] as Actor).rig
	var head := rig.find_bone("head")
	var pose := rig.get_bone_global_pose(head)
	var left := rig.get_bone_global_pose(rig.find_bone("hand_l")).origin
	var right := rig.get_bone_global_pose(rig.find_bone("hand_r")).origin
	_check(absf(left.y-1.098)<.002 and absf(right.y-1.098)<.002 and left.x-right.x>.38,
		"Operaciones apoya las dos manos a la altura de la mesa")
	_check(not film.ambience.playing and not film.ambience.stream,"el hangar no reproduce la turbina")
	var parked := 0
	for child in film.stage.get_children():
		if child is JetExterior and child.get_node("Puesto").visible and not child.get_node("Piloto").visible:
			parked += 1
	_check(parked==2 and crew.size()==3 and crew.has(&"uno") and crew.has(&"dos"),
		"tres personas en la mesa y dos aviones sin tripulantes en el hangar")
	_check(film.camera.current and film.radio.in_person and film.radio.key==&"previa"
			and not film.radio.portrait and not film.radio._photo.visible and not film.radio._screen,
			"conversación en persona sin retrato de radio")
	film.set_paused(true)
	for i in 8:
		await get_tree().process_frame
	_check(time==film.elapsed and cam==film.camera.transform and film.radio.voice.stream_paused
			and pose.is_equal_approx(rig.get_bone_global_pose(head))
			and right.is_equal_approx(rig.get_bone_global_pose(rig.find_bone("hand_r")).origin),
			"la pausa conserva cámara, poses y audio del plan")
	await _test_portraits(film)
	film.set_paused(false)
	var spoken := {}
	var mouths := {}
	var shots := {}
	var acts := false
	var in_person := true
	var cutouts := {}
	var wrists := {}
	var gestures := {}
	var supports := true
	var bending := false
	var flexing := false
	var chest := rig.find_bone("spine_03")
	var finger := rig.find_bone("index_01_r")
	var start_chest := rig.get_bone_global_pose(chest).basis
	var start_finger := rig.get_bone_pose_rotation(finger)
	for actor: Actor in crew.values():
		wrists[actor.id] = actor._joint("hand_r")
	for i in 1250:
		if not game.film:
			break
		shots[film.shot_index] = true
		for actor: Actor in crew.values():
			supports = supports and _supports(actor)
			if actor._joint("hand_r").distance_to(wrists[actor.id])>.009:
				gestures[actor.id] = true
		bending = bending or start_chest.z.distance_to(rig.get_bone_global_pose(chest).basis.z)>.014
		flexing = flexing or start_finger.angle_to(rig.get_bone_pose_rotation(finger))>.065
		if film.radio.current:
			if not spoken.has(film.radio.key):
				_tab()
				var image := film.radio.portrait
				if image and image.sheet and image.sheet==film.radio.current.role.cutout:
					cutouts[film.radio.key] = true
				_tab()
			spoken[film.radio.key] = true
			in_person = in_person and crew.has(film.radio.current.role.id) and not film.radio.portrait
			acts = acts or not pose.is_equal_approx(rig.get_bone_global_pose(head))
			for actor: Actor in crew.values():
				if actor.face.get_blend_shape_value(0)>.05:
					mouths[actor.id] = true
		await get_tree().process_frame
	_check(shots.size()==5 and spoken.size()==8 and acts and in_person,
		"cinco planos, ocho parlamentos presenciales y movimiento de los actores")
	_check(mouths.size()==3,"los tres personajes articulan sus líneas en la mesa")
	_check(gestures.size()==3 and bending and flexing,"los tres gesticulan y Operaciones articula tronco y dedos")
	_check(supports,"las manos conservan sus apoyos en la mesa y el casco en todos los planos")
	_check(cutouts.size()==8,"las ocho líneas tienen retrato de tierra")
	_check(game.run!=null and game.run.camera.current and not game.film and game.south.visible,
			"el plan termina solo y entrega el control una vez")
	if game.run:
		var pilot_plane := game.run.player
		_check(pilot_plane.jet_exterior.get_node("Piloto").visible,"el piloto ocupa la cabina al iniciar el vuelo")
		var director := game.run.director
		pilot_plane.reset_state(Vector3.UP*20.,Basis.IDENTITY,45.,.5,.75)
		var x := director.definition.passage_at+10.
		var stable := director.definition.passage_stable_s
		var can_cut := director._passage_ready(x,stable*.75)
		pilot_plane.intent.roll = .4
		can_cut = can_cut or director._passage_ready(x,stable)
		pilot_plane.intent.roll = 0.
		can_cut = can_cut or director._passage_ready(x,stable*.75)
		_check(not can_cut and director._passage_ready(x,stable*.3), "el cruce exige un tramo estable después de maniobrar")
		_check(not director._passage_ready(director.definition.report_at,stable), "no hay corte al llegar al contacto")
		director._practice(director.definition.descent_at,.01)
		_check(director.lesson != null and director.lesson.task == FlightLesson.Task.LOW_PASS,
			"al retomar más adelante se descartan las prácticas vencidas")
		var radio := game.run.radio
		radio.play(&"llamada")
		var tower := radio.portrait
		tower.speak(.42,.84,false)
		_check(tower.sheet==preload("res://assets/textures/torre.png") and tower.pose==2
				and radio._photo.visible and radio._photo.material.shader==preload("res://shaders/senal.gdshader"),
				"Torre recupera su hoja original y abre la boca con la señal de voz")
		radio.play(&"motor")
		_check(radio.portrait.sheet==preload("res://assets/textures/numeral.png"),"Dos tiene una hoja propia")
		radio.play(&"mercante")
		var pilot := radio.portrait
		pilot.speak(1.,.8,false)
		_check(pilot.sheet==preload("res://assets/textures/piloto.png") and pilot.masked
				and pilot.pose==2 and not radio._screen, "el guía enmascarado mira los instrumentos sin renderizar otro mundo")
		pilot.speak(1.52,.5,false)
		_check(pilot.pose==3,"el piloto parpadea")
		game.settings.reduced = true
		game.settings.voice = false
		game._apply()
		_check(pilot.pose==0 and radio._signal.get_shader_parameter(&"motion")==0.
				and radio.subtitles and radio.voice.volume_db<=-70.,
			"movimiento reducido congela la cinta y la cara, el silencio conserva el texto")
		game.settings.faces = false
		game._apply()
		_check(not radio.portrait and not radio._photo.visible and not radio._screen,
			"al ocultar los retratos desaparece la señal VHS")
		await _test_reduced_plan()
		game._play_film(game.mission.passage)
		var fixed := game.film.camera.transform
		_tab()
		_check(not game.film.portraits_only,"Tab no cambia el cruce en vuelo")
		for i in 18:
			await get_tree().process_frame
		_check(fixed==game.film.camera.transform, "el cruce admite plano fijo")
		game._finish_film()
		game._dispose()
		var copy := game.mission.duplicate() as MissionDef
		copy.dialogue = null
		copy.briefing = null
		copy.passage = null
		copy.lessons = []
		game.mission = copy
		game._play_film(copy.briefing)
		game.run.radio.play(&"llamada")
		await get_tree().process_frame
		_check(game.run.camera.current and not game.film and not game.run.radio.current and not game.run.director.lesson,
			"una salida sin secuencias, prácticas ni banco se puede volar")
		game._dispose()
	game.music.stop()
	game.click.stop()
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end:
		await get_tree().process_frame
	print("FilmSmoke: %d fallo(s)" % failures)
	get_tree().quit(0 if failures==0 else 1)
