extends Node
## Prueba integral en la escena de campaña. No modifica preferencias de usuario.
var game: Campaign
var failures := 0
var trace := OS.get_cmdline_user_args().has("--trace")
var calls: Array[StringName] = []
var results := 0
var completion: Dictionary

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		print("FALLA   ",message)
	else:
		print("OK      ",message)

func key(code: Key) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = true
	Input.parse_input_event(input)
	input = input.duplicate()
	input.pressed = false
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func pad(code: JoyButton) -> void:
	var input := InputEventJoypadButton.new()
	input.button_index = code
	input.pressed = true
	Input.parse_input_event(input)
	input = input.duplicate()
	input.pressed = false
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func _ready() -> void:
	process_physics_priority = 500
	game = preload("res://scenes/Campaign.tscn").instantiate()
	game.missions[0] = preload("res://data/campaign/observacion.tres")
	add_child(game)
	game.settings.assist = true
	game.settings.invert = false
	game.settings.voice = true
	_test.call_deferred()

func _test() -> void:
	await get_tree().process_frame
	check(Campaign.render_scale(Vector2i(3840,2160),1080)==.5
		and Campaign.render_scale(Vector2i(3840,2160),0)==1.
		and Campaign.render_scale(Vector2i(1280,720),1080)==1.,
		"el límite de 3D reduce 4K a 1080p, respeta nativa y nunca amplía ventanas chicas")
	check(game.menu.visible and game.menu.page==&"home" and game.south.showcase.visible,"portada 3D")
	game.menu.buttons[1].mouse_entered.emit()
	check(game.menu.buttons[1].has_focus() and not game.click.playing,
		"la portada puede aparecer bajo el puntero sin disparar la llave")
	game.menu.buttons[0].grab_focus()
	game._tick(true)
	game.menu.highlighted.emit()
	check(game.click.playing and is_equal_approx(game.click.pitch_scale, 1.0),
		"un aviso secundario no interrumpe el sonido de confirmación")
	game.click.stop()
	game.choose(&"brief")
	var loader := game._crew_loader
	var scheduled := loader.loading() and loader._pending.is_empty() and loader._ready.is_empty()
	game.choose(&"back")
	check(scheduled and not loader.loading() and not game.menu.sheet and not get_viewport().disable_3d,
		"volver en el mismo cuadro cancela la precarga y recupera la portada 3D")
	game.choose(&"brief")
	loader.collect()
	game.choose(&"plan")
	game.choose(&"plan")
	check(game._plan_requested and not game.film and game.menu.sheet.loading,
		"pedir dos veces el plan conserva la ficha mientras se lee el elenco")
	game.choose(&"back")
	while loader.loading():
		await get_tree().process_frame
	check(not game._plan_requested and not game.film and loader._ready.is_empty() and game.menu.page==&"home","al salir durante la carga se descarta el cuerpo pendiente")
	await _rehearsal()
	pad(JOY_BUTTON_DPAD_DOWN)
	await get_tree().process_frame
	check(game.menu.buttons[1].has_focus(),"cruceta del mando cambia la opción")
	pad(JOY_BUTTON_DPAD_UP)
	await get_tree().process_frame
	key(KEY_ENTER)
	await get_tree().process_frame
	check(game.menu.page==&"brief","Enter abre el parte")
	var sheet := game.menu.sheet
	var focus := get_viewport().gui_get_focus_owner()
	check(sheet and sheet.index==0 and sheet.plane.has_node("Depositos") and not sheet.plane.has_node("TER"),
		"el tutorial abre la ficha con tanques y sin el soporte central")
	key(KEY_TAB)
	await get_tree().process_frame
	check(sheet.index==1 and not sheet._pins.any(func(p): return p.anchor==AircraftCallout.Anchor.STORE)
		and get_viewport().gui_get_focus_owner()==focus,"Tab cambia la vista sin anunciar bombas ni quitar el foco al plan")
	pad(JOY_BUTTON_X)
	await get_tree().process_frame
	check(sheet.index==0 and sheet.use_pad and not game.film,"X en el mando vuelve a la primera vista")
	pad(JOY_BUTTON_A)
	await get_tree().process_frame
	while game._plan_requested:
		await get_tree().process_frame
	check(game.film != null and game.run==null and not game.south.visible and not game.menu.sheet
		and not get_viewport().disable_3d,"plan en el hangar antes de tomar los mandos")
	var loaded: Dictionary[String, WeakRef] = {}
	for path in game._crew_loader._ready:
		loaded[path] = weakref(game._crew_loader._ready[path])
	key(KEY_ESCAPE)
	await get_tree().process_frame
	check(game.menu.visible and game.menu.page==&"brief" and not game.film and game.south.visible, "cancelar vuelve al parte")
	var reused := loaded.size()==3 and not game._crew_loader.loading()
	for path in loaded:
		reused = reused and game._crew_loader._ready.has(path) and loaded[path].get_ref()==game._crew_loader._ready[path]
	check(reused,"al cancelar se conservan las tres escenas hasta volver a abrir el plan")
	pad(JOY_BUTTON_A)
	await get_tree().process_frame
	pad(JOY_BUTTON_START)
	await get_tree().process_frame
	check(game.run != null and not game.film and game.run.camera.current, "omitir el plan con Start")
	var released := not loader.loading() and loader._ready.is_empty()
	for path in loaded:
		released = released and loaded[path].get_ref()==null
	check(released,"al despegar se liberan las tres escenas del reparto presencial")
	var r := game.run
	check(r.player.exterior == game.mission.airframe.exterior and r.player.bombs_remaining()==0,"modelo y configuración de observación")
	key(KEY_C)
	await get_tree().process_frame
	check(r.camera.is_cockpit() and not r.player._model.visible,"en cabina no se dibuja el exterior")
	key(KEY_C)
	key(KEY_C)
	await get_tree().create_timer(1.32,false,true).timeout
	check(r.radio.key==&"llamada" and r.radio.voice.playing,"primera llamada de Torre")
	key(KEY_ESCAPE)
	await get_tree().process_frame
	var at := r.director.elapsed
	var pose := r.player.transform
	await get_tree().create_timer(.32,false,true).timeout
	check(game.menu.page==&"pause" and r.radio.voice.stream_paused and at==r.director.elapsed and pose==r.player.transform,"pausa detiene radio y física")
	check(r.sound.wind.stream_paused and r.sound.engine.stream_paused, "pausa detiene viento y turbina")
	game.choose(&"help")
	key(KEY_ESCAPE)
	await get_tree().process_frame
	check(game.menu.page==&"pause","volver desde ayuda")
	game.choose(&"resume")
	await get_tree().process_frame
	check(not r.radio.voice.stream_paused and not game.menu.visible,"reanudar conserva la toma")
	check(not r.sound.wind.stream_paused and not r.sound.engine.stream_paused, "se reanudan las dos capas de sonido")
	pad(JOY_BUTTON_Y)
	Input.joy_connection_changed.emit(0,false)
	check(game.menu.visible and game.menu.page==&"pause" and not game.menu.use_pad,"desconectar el mando activo pausa el vuelo y devuelve las ayudas al teclado")
	game.choose(&"resume")
	key(KEY_C)
	key(KEY_C)
	for i in range(10):
		game._pause()
		game.choose(&"restart")
		game.choose(&"accept")
		await get_tree().process_frame
	check(not is_instance_valid(r) and get_tree().get_nodes_in_group("player").size()==1 and game.run.director.elapsed<.2 and game.run.radio.key.is_empty(),"10 reinicios sin duplicar actores o radio")
	await _fly(&"mercante")
	var first := completion
	await _fly(&"duda")
	check(first.seconds > completion.seconds + 3.0 and first.reserve < completion.reserve,"esperar cambia tiempo y reserva reales")
	game.settings.assist = false
	await _fly(&"mercante")
	game.settings.assist = true
	await _fly(&"")
	await _fly(&"fuera")
	await _fly(&"accidente")
	game.choose(&"archive")
	check(game.menu.page==&"archive","archivo accesible después de un accidente")
	game.choose(&"voices")
	key(KEY_ENTER)
	await get_tree().process_frame
	check(game.menu.page==&"voices" and game.menu.memory_index==1,"segundo testimonio del archivo")
	key(KEY_ESCAPE)
	await get_tree().process_frame
	check(game.menu.page==&"archive" and game.menu.memory_index==0,"volver al archivo sin acumular páginas")
	game.choose(&"back")
	game.choose(&"retry")
	game.run.player.reset_state(Vector3.DOWN,Basis.IDENTITY,45.,.5,.7)
	for frame in 3:
		await get_tree().process_frame
	check(game.south.impact != null and not game.menu.visible,"nuevo choque al reintentar la campaña")
	pad(JOY_BUTTON_START)
	for frame in 3:
		await get_tree().process_frame
	check(game.run == null and game.menu.page==&"result" and game.result.get("outcome")==&"estrellado"
		and not game.south.impact and game.south.cover_camera.current, "Start omite el choque y presenta el parte")
	game.choose(&"retry")
	game._pause()
	game.choose(&"abandon")
	game.choose(&"accept")
	await get_tree().process_frame
	check(game.menu.page==&"home" and game.run==null and get_tree().get_nodes_in_group("player").is_empty(),"abandono vuelve al menú y libera el intento")
	# El banco de pruebas permanece fuera de las escenas que se reemplazan.
	var tree := get_tree()
	game.reparent(tree.root)
	tree.current_scene = game
	game.choose(&"practice")
	key(KEY_ENTER)
	await tree.scene_changed
	await tree.process_frame
	check(tree.current_scene.scene_file_path=="res://scenes/Training.tscn" and tree.get_nodes_in_group("player").size()==1,"polígono accesible desde la portada")
	var practice := tree.get_first_node_in_group("player") as Aircraft
	check(practice.store_visual != null and practice.bombs_remaining()>0,"carga de práctica en los soportes")
	var tanks := practice.find_child("Depositos",true,false) as Node3D
	check(tanks != null and not tanks.visible, "los depósitos dejan libre el anclaje de práctica")
	check(practice.jet != null and practice.tuning == preload("res://data/campaign/a4b_flight.tres"),"mismo modelo de vuelo en el polígono")
	await _practice(practice, tree.get_first_node_in_group("mission") as MissionDirector)
	await tree.create_timer(.4).timeout
	key(KEY_ESCAPE)
	await tree.scene_changed
	await tree.process_frame
	game = tree.current_scene as Campaign
	check(game and game.menu.page==&"home" and tree.get_nodes_in_group("player").is_empty(),"salida del polígono a la portada")
	await tree.create_timer(.4).timeout
	game.music.stop()
	game.click.stop()
	# El hilo de mezcla termina el fundido en tiempo real aunque el test avance acelerado.
	var drain := Time.get_ticks_msec()+220
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	print("CampaignSmoke: %d fallo(s)" % failures)
	get_tree().quit(0 if failures==0 else 1)

func _practice(plane: Aircraft, director: MissionDirector) -> void:
	var pilot := plane.controller as PlayerController
	pilot.assisted = true
	pilot.inverted = false
	var lowering := false
	var recovery := -1.0
	var last: StringName
	for i in range(120*60):
		await get_tree().physics_frame
		if trace and last != director.cue():
			last = director.cue()
			print("Polígono %.1f s, %s, %.1f m, vy %.1f m/s, dist %.0f" % [director.elapsed(),last,plane.altitude_m(),plane.velocity.y*4,director.target_distance()*4])
		if not lowering and director.cue()==&"picar":
			Input.action_press(&"pitch_up")
			lowering = true
		if recovery < 0.0 and director.cue()==&"nivelar":
			recovery = director.elapsed() + .30
		if recovery > 0.0 and director.elapsed() >= recovery:
			Input.action_release(&"pitch_up")
			if director.elapsed() >= recovery + 6.0:
				break
		if director.notice()==&"estrellado":
			break
	Input.action_release(&"pitch_up")
	check(lowering and recovery>0 and director.current_act()==&"rasante" and plane.altitude_m()>10 and plane.altitude_m()<40,
		"siguiendo los avisos se nivela a %.1f m con 300 ms de reacción" % plane.altitude_m())
	director.restart()
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(plane.jet.roll_rate==0.0 and absf(plane.jet.alpha_rate)<.001 and plane.jet.elevator==0.0,"reinicio limpia la inercia de los mandos")
	plane.reset_state(Vector3.DOWN,Basis.IDENTITY,45.,.5,.7)
	for frame in 4:
		await get_tree().process_frame
	check(plane.water_impact and not director.can_process() and not director.combat.can_process(),
		"el polígono detiene la misión y el combate durante el impacto")
	key(KEY_ENTER)
	for frame in 4:
		await get_tree().process_frame
	check(not plane.water_impact and plane.visible and director.can_process() and director.combat.can_process()
		and director.notice()==&"estrellado" and plane.altitude_m()>300. and plane.bombs_remaining()>0,
		"omitir el impacto rearma el avión y reinicia el polígono una sola vez")

func _rehearsal() -> void:
	const PREPASS := "rendering/driver/depth_prepass/enable"
	var depth: bool = ProjectSettings.get_setting(PREPASS,true)
	var warmup := game._warmup
	game.choose(&"brief")
	while warmup._steps.size()>8 or game._crew_loader.loading():
		await get_tree().process_frame
	var copy: WeakRef = weakref(warmup._stage)
	check(warmup.busy() and not warmup._stage.visible and ProjectSettings.get_setting(PREPASS,true)==depth,
		"el ensayo del hangar no se ve ni cambia la pasada de profundidad")
	game.choose(&"back")
	for i in 2:
		await get_tree().process_frame
	check(not warmup.busy() and not copy.get_ref() and not game.film,"volver a mitad del ensayo lo descarta")

## Piloto de teclado: pulsa o suelta según lo que marcan los instrumentos. Anticipa
## el recorrido de la palanca, en grados de inclinación a la derecha y de trayectoria.
func _handle(p: Aircraft, bank: float, path: float) -> void:
	var t := p.jet.profile
	var turn := bank - (-p.bank_deg() + rad_to_deg(p.jet.roll_rate)*.14)
	var rate := p.jet.elevator * (t.pull_g if p.jet.elevator>0. else t.push_g) * t.gravity / p.speed
	var rise := path - rad_to_deg(p.jet.path + rate*.14)
	_hold(&"roll_right", turn > 5.)
	_hold(&"roll_left", turn < -5.)
	_hold(&"pitch_down", rise > .5)
	_hold(&"pitch_up", rise < -.5 and absf(p.bank_deg()) < 40.)

func _fly(plan: StringName) -> void:
	if not game.run:
		game.choose(&"retry")
	var r := game.run
	var d := r.director
	calls.clear()
	d.transmission.connect(_spoken)
	d.finished.connect(_record)
	var shot_count := results
	var previous_leg := -1
	var next_print := 0.0
	var release_at := -1.0
	var descent_start := -1.0
	var levelled := false
	var return_start := -1.0
	var descended := false
	var responded := false
	var covered := false
	var station := Wingman.State.FORMATION
	var gap := INF
	var practice: bool = game.settings.assist and plan==&"mercante"
	if plan==&"accidente":
		# El ensayo de impacto arranca en la pasada baja para evitar un rulo en altura.
		r.player.reset_state(Vector3.UP*300./r.player.tuning.meters_per_unit,Basis.IDENTITY,45.,.5,.7)
	var montage := false
	var over_cloud := false
	var charged := false
	var observed := false
	for i in range(56000):
		if not is_instance_valid(d) or d.leg==Sortie.Leg.DONE:
			break
		if descent_start>=0. and not levelled and d.leg!=Sortie.Leg.DESCENT:
			# El piloto suelta la palanca al terminar el descenso. Si no, la última tecla queda apretada.
			levelled = true
			for action: StringName in [&"pitch_up",&"pitch_down",&"roll_right",&"roll_left"]:
				_hold(action,false)
		station = r.wingman.state
		gap = r.wingman.position.distance_to(r.player.position) * r.player.tuning.meters_per_unit
		if d.leg==Sortie.Leg.CHOICE and station==Wingman.State.COVER:
			covered = r.wingman.position.y > r.player.position.y
		if trace and (d.elapsed>=next_print or previous_leg!=d.leg):
			var p := r.player
			print("  %.1fs leg%d pos %.0f %.0f h %.0f vy %.1f bank %.1f turn %.1f dist %.0f %s %.1f m" % [d.elapsed,d.leg,p.position.x*4,p.position.z*4,p.altitude_m(),p.velocity.y*4,p.bank_deg(),d.deviation_deg,d.distance_m,Wingman.State.keys()[station],gap])
			if d.leg==Sortie.Leg.REFUEL:
				var f := d.refueling
				print("  ",RefuelFlight.Phase.keys()[f.phase]," error ",f.error_m," v ",f.relative_mps," fuel ",p.fuel," gas ",p.throttle," Dos ",r.wingman.connected)
			previous_leg = d.leg
			next_print = d.elapsed+2
		if game.film and not montage:
			montage = true
			var before := r.player.transform
			var time := d.elapsed
			var fuel := r.player.fuel
			for j in 6:
				await get_tree().process_frame
			check(r.player.transform==before and d.elapsed==time and r.player.fuel==fuel and not r.hud.visible,
					"la elipsis detiene los mandos, la reserva y el reloj")
			if practice:
				key(KEY_ENTER)
				check(game.film == null and r.camera.current and r.hud.visible, "omitir el cruce recupera el vuelo")
		if d.leg==Sortie.Leg.REFUEL:
			over_cloud = over_cloud or (r.player.altitude_m()>2800. and d.refueling.phase==RefuelFlight.Phase.JOIN)
			charged = charged or (d.refueling.phase==RefuelFlight.Phase.FULL and r.player.fuel>.97)
			preload("res://tests/campaign/refuel_pilot.gd").steer(r)
		elif practice and d.leg==Sortie.Leg.INBOUND:
			_hold(&"roll_left", d.elapsed>9.0 and d.elapsed<9.11)
			_hold(&"throttle_up", d.elapsed>22. and d.elapsed<22.2)
			_hold(&"throttle_down", d.elapsed>28. and d.elapsed<28.2)
		elif plan==&"fuera":
			_hold(&"roll_right", d.elapsed < .40)
			_hold(&"pitch_down", d.elapsed >= .40 and d.elapsed < 2.5)
		elif plan==&"accidente":
			Input.action_press("pitch_up")
		elif d.leg==Sortie.Leg.DESCENT and not game.settings.assist:
			# Con las teclas, mirando altura y trayectoria, sin tocar la pose.
			if descent_start < 0.0:
				descent_start = d.elapsed + .30
				check(not r.player.intent.assisted, "salida completa con mandos manuales")
			if d.elapsed >= descent_start:
				var goal := d.definition.observation_height*.75
				_handle(r.player, 0., clampf((goal-r.player.altitude_m())*.06,-9.,6.))
		elif d.leg==Sortie.Leg.DESCENT and not descended:
			if release_at < 0.0 and r.hud.state.release_pitch:
				release_at = d.elapsed + .30
			descended = release_at >= 0.0 and d.elapsed >= release_at
			_hold(&"pitch_up", not descended)
			if descended:
				check(r.player.altitude_m() > d.definition.observation_height, "aviso de nivelación antes de la altura de observación")
		elif d.leg==Sortie.Leg.CHOICE and not plan.is_empty() and not responded:
			key(KEY_1 if plan==&"duda" else KEY_2)
			responded = true
		elif d.leg==Sortie.Leg.WAIT and plan==&"mercante":
			_hold(&"observe_contact",true)
		elif d.can_identify() and plan==&"mercante":
			observed = r.camera.observation_target == r.merchant and r.camera.fov<12.
			pad(JOY_BUTTON_B)
		elif d.leg==Sortie.Leg.RETURN:
			_hold(&"observe_contact",false)
			if return_start < 0.0:
				return_start = d.elapsed + .30
			if d.elapsed >= return_start:
				# Ganar altura y virar hacia la referencia, como indica la guía.
				var climb := 9. if r.player.altitude_m() < d.definition.return_height+60. else 0.
				_handle(r.player, clampf(d.deviation_deg*2.,-70.,70.), climb)
		await get_tree().physics_frame
	for action in ["pitch_up","pitch_down","roll_right","roll_left","throttle_up","throttle_down","observe_contact"]:
		Input.action_release(action)
	if plan==&"accidente":
		var point := r.player.position
		check(game.south.impact != null and r.player.water_impact and not r.hud.visible and not game.menu.visible,
			"el impacto interrumpe el vuelo antes de mostrar el resultado")
		for i in 120:
			if not game.south.impact:
				break
			if i==15:
				check(game.south.impact.camera.current and r.player.position==point and game.result.is_empty(),
					"la cámara del impacto conserva el lugar del accidente")
			await get_tree().process_frame
		check(game.south.impact == null,"la toma del accidente termina sola")
	await get_tree().process_frame
	await get_tree().process_frame
	completion = game.result
	check(results==shot_count+1 and game.menu.page==&"result","resultado único para "+str(plan))
	if completion.is_empty():
		get_tree().quit(1)
		return
	print("  ",completion," · ",calls)
	var expected: StringName = {&"":&"incompleta",&"accidente":&"estrellado",&"fuera":&"rumbo"}.get(plan,&"completa")
	check(completion.outcome==expected and (expected!=&"completa" or completion.report==plan),"desenlace esperado · "+str(expected))
	if expected == &"completa":
		if practice:
			check(completion.training==["Alabeo","Motor","Rasante"] and montage,
				"las tres prácticas se completan con entradas de vuelo y hay un tramo abreviado")
		if plan==&"mercante":
			check(observed, "la mirada ampliada sigue el mercante durante la identificación")
		check(over_cloud and charged and completion.refuel.complete and completion.refuel.disconnects==0,
			"cita en altura, transferencia real al depósito y salida limpia")
		var screening: float = completion.seconds+_film_seconds(montage)
		check(screening>300. and screening<360. and completion.reserve>15.,
			"plan, vuelo y cruce en %.1f s con margen de combustible" % screening)
		check(covered, "el escolta cubre el reconocimiento desde arriba")
		check(station == Wingman.State.FORMATION and gap < 70.0, "regreso en formación a %.1f m" % gap)
		var sequence: Array[StringName] = [&"llamada",&"motor",&"descenso",&"contacto",&"informe"]
		if plan==&"mercante":
			sequence.append(&"repetir")
		sequence.append_array([plan,&"recibido",&"reunion"])
		check(calls==sequence,"orden de los bloques de radio")

func _film_seconds(montage: bool) -> float:
	var total := 0.
	var lines := game.mission.cast_dialogue()
	for shot in game.mission.briefing.shots:
		total += maxf(shot.seconds,lines.duration(shot.track)+.42)
	if montage:
		for shot in game.mission.passage.shots:
			total += shot.seconds
	return total

func _hold(action: StringName, active: bool) -> void:
	if active and not Input.is_action_pressed(action):
		Input.action_press(action)
	elif not active and Input.is_action_pressed(action):
		Input.action_release(action)

func _spoken(id: StringName) -> void:
	calls.append(id)

func _record(_result: Dictionary) -> void:
	results += 1
