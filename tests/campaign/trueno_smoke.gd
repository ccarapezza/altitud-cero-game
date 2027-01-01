extends Node
## Vuelo integral con los mandos de campaña. --muestra permite grabar la
## misma salida con --write-movie, sin las pruebas de reintentos.
const Tutor := preload("res://tests/campaign/refuel_pilot.gd")
const Exercise := preload("res://tests/campaign/trueno_exercise.gd")
const Leg := Sortie.Leg
const LightRig := preload("res://src/world/hangar_light.gd")
var game: Campaign
var failures := 0
var calls: Array[StringName] = []
var movie := OS.get_cmdline_user_args().has("--muestra")
var skip := OS.get_cmdline_user_args().has("--corto")

func check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FALLA   ",what)
	if not ok:
		failures += 1

func _ready() -> void:
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_test.call_deferred()

func _test() -> void:
	await get_tree().process_frame
	var m := game.mission
	check(m.id == &"trueno" and m.strike.valid() and m.roster.issues(m.dialogue).is_empty(),"portada y reparto histórico")
	var clean := not "Formosa" in m.brief and not "Formosa" in m.briefing_note
	for cue in m.cast_dialogue().cues:
		clean = clean and cue.audio != null and not cue.levels.is_empty() and cue.role.avatar != null
		if cue.track in [&"plataforma",&"carta",&"pareja",&"salida",&"noticia",&"gente",&"confirmacion"]:
			clean = clean and cue.visemes.length()==cue.levels.length()
		if cue.track != &"noticia":
			clean = clean and not "Formosa" in cue.text
	check(clean,"voces, retratos, labios en tierra y nombre reservado para el parte")
	if not movie:
		_dialogue(m)
		game.choose(&"practice")
		game.choose(&"observation")
		check(game.mission.strike == null and game.mission.loadout == &"observacion","tutorial accesible desde el polígono")
		game.choose(&"back")
		check(game.mission == m and game.menu.page == &"practice","salir del tutorial restaura Trueno")
		game.choose(&"back")
		game.settings.reduced = true
	game.choose(&"brief")
	if movie:
		await get_tree().create_timer(3.).timeout
	else:
		_sheet()
		game.settings.reduced = false
	var depth_before: bool = ProjectSettings.get_setting(LightRig.PREPASS)
	var sky := game.south.get_world_3d().environment
	game.choose(&"plan")
	while game._plan_requested:
		await get_tree().process_frame
	check(game.film and game.film.radio.in_person,"orden de operaciones en tierra")
	check(_stores() == PackedInt32Array([3,3]),"C-215 y C-212 con tres BRP cada uno antes del despegue")
	if not movie:
		var film := game.film
		check(film.camera.environment!=sky and not ProjectSettings.get_setting(LightRig.PREPASS),
				"el hangar conserva el cielo de vuelo y dibuja los opacos en una sola pasada")
		var start := film.camera.position
		film._process(film._reverse_at*.5)
		var first := film.sequence.shots[0]
		check(film.camera.position.is_equal_approx(start.lerp(first.end_eye,.5)+first.arc),
				"el travelling llega a su marca antes de cortar al primer plano")
		film._next()
		if is_finite(film._reverse_at):
			film.radio._process(film._reverse_at+.1)
			film._process(film._reverse_at+.1)
		check(film.radio.key==&"plan" and film.camera_shot()==film.sequence.shots[1].reverse
				and film.camera.attributes.dof_blur_near_enabled,"el recorrido de la carta entra con la indicación del cruce")
		var pair := film.sequence.shots[2]
		film._next()
		var change := film._reverse_at
		if is_finite(change):
			film.radio._process(change+.02)
			film._process(change+.02)
			check(film.camera_shot()==pair.reverse and film.radio.key!=&"conforme",
					"Dos ya está en cuadro mientras escucha el final de la frase")
			film.radio._process(-pair.reverse_offset)
			film._process(-pair.reverse_offset)
		check(film.radio.key==&"conforme" and film.camera_shot()==pair.reverse
				and film.camera.attributes!=null,"la respuesta de Dos tiene contraplano y foco propio")
		film.toggle_portraits()
		check(film.camera_shot()==pair.cutaway and film.camera.attributes==null,
				"el plano de los aviones recupera el fondo al pasar a retratos")
		film.toggle_portraits()
		var answer := film.radio.bank.schedule(pair.track)[2]
		var step := answer.start+.8*answer.cue.duration()-film._shot_time
		film.radio._process(step)
		film._process(step)
		var crew: Dictionary = film.stage.get("crew")
		check(film.radio.key==&"avisame" and crew[&"dos"].motion.answering
				and crew[&"dos"].motion.response.w>.3 and crew[&"dos"].expression._attention>.52
				and crew[&"dos"].expression._cheeks<.1
				and not crew[&"jefe"].motion.answering and not crew[&"uno"].motion.answering,
				"solamente Dos asiente al guía, atento y sin sonreír")
		film._next()
		if is_finite(film._reverse_at):
			var response := film._reverse_at-film.sequence.shots[3].reverse_offset+.1
			film.radio._process(response)
			film._process(response)
		check(film.radio.key==&"listos" and film.camera_shot()==film.sequence.shots[3].reverse,
				"el cierre de la orden vuelve a Uno al responder")
		game._finish_film()
	while game.film:
		await get_tree().process_frame
	check(ProjectSettings.get_setting(LightRig.PREPASS)==depth_before and game.south.get_world_3d().environment==sky,
			"se recuperan la pasada de profundidad y el cielo al tomar los mandos")
	await _fly(true,skip)
	if movie:
		await get_tree().create_timer(6.).timeout
	else:
		game.choose(&"retry")
		await _fly(false,true)
		game.choose(&"retry")
		var r := game.run
		r._contact(&"bomb",r._ship,Vector3.ZERO,5000.,r.director.weapons)
		r._contact(&"cannon",r._ship,Vector3.ZERO,5000.,r.director.weapons)
		check(r.director.weapons.bomb_hits==1 and r.director.weapons.gun_hits==1 and not r._ship.destroyed
			and r._ship.damage==Vector3.ZERO and r.director.leg==Leg.INBOUND,"contactos registrados sin hundimiento ni cierre anticipado")
		r.director._finish(&"rumbo")
		await get_tree().process_frame
		await get_tree().process_frame
		check(not game.film and game.menu.page==&"result" and not "Formosa" in _labels(),"una salida interrumpida no anticipa la identidad")
	game._dispose()
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+260
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	print("TruenoSmoke: %d fallo(s)" % failures)
	get_tree().quit(0 if failures==0 else 1)

func _labels() -> String:
	var text := ""
	for item in game.menu.column.get_children():
		if item is Label:
			text += item.text
	return text

func _dialogue(m: MissionDef) -> void:
	var bank := m.cast_dialogue()
	var voices: Dictionary = {}
	var takes: Dictionary = {}
	for cue in bank.cues:
		voices[cue.role.id] = true
		takes[cue.id] = true
	check(bank.cues.size()==39 and takes.size()==39 and voices.size()==6,
			"Trueno conserva las 39 intervenciones de los seis personajes")
	check(1.2 + bank.duration(&"llamada") < m.strike.abort_s
			and 3.5 + bank.duration(&"silencio") < 10.,
			"la falla y el alivio entran después de terminar la llamada anterior")
	var pair := bank.schedule(&"pareja")
	var news := bank.schedule(&"noticia")
	check(pair.size()==3 and pair[2].cue.id==&"avisame" and news.size()==2 and news[1].cue.hold_listeners
			and is_equal_approx(pair[1].start-pair[0].end,.03) and is_equal_approx(news[1].start-news[0].end,.74),
			"la réplica en la mesa entra enseguida y el parte deja un silencio")
	var reveal := news[0].cue
	check(reveal.caption_at(.1)=="Muchachos, llegó el parte." and reveal.caption_at(.5)=="El buque que vieron ayer"
			and reveal.caption_at(.7)=="era argentino." and reveal.caption_at(.85)=="Era el Formosa.",
			"el subtítulo guarda la identificación hasta que la pronuncia Operaciones")
	var portrait := RadioPortrait.new()
	portrait.masked = true
	portrait.sheet = preload("res://assets/textures/piloto.png")
	var cue := bank.schedule(&"descenso")[0].cue
	portrait.perform(cue,cue.duration()*.57,.9,false)
	var glance := portrait.pose==2
	portrait.perform(cue,cue.duration()*.57,.9,true)
	check(glance and portrait.pose==0,"el piloto mira los instrumentos en su marca y queda quieto con movimiento reducido")
	portrait.free()
	var sortie := Sortie.new()
	sortie.definition = m
	sortie.player = Aircraft.new()
	sortie.player.tuning = m.airframe.flight
	sortie.player.velocity.x = 45.
	sortie.transmission.connect(_heard)
	sortie._change(Leg.DESCENT)
	sortie.player.position.y = 20./m.airframe.flight.meters_per_unit
	sortie._check_height(m.descent_at)
	sortie._since = bank.duration(&"descenso")+1.
	sortie._check_height(m.report_at-m.contact_lead_m-10.)
	sortie.player.position.y = 70./m.airframe.flight.meters_per_unit
	sortie._check_height(m.descent_at+2000.)
	check(calls.is_empty(),"Dos respeta el descenso, la altura segura y el tiempo del contacto")
	sortie.player.position.y = 25./m.airframe.flight.meters_per_unit
	sortie._check_height(m.descent_at+2000.)
	sortie._check_height(m.descent_at+2100.)
	check(calls==[&"aviso_bajo"] and bank.schedule(&"aviso_bajo")[0].cue.role.id==&"dos",
			"el numeral cumple lo que prometió sin repetir el aviso")
	sortie.player.free()
	sortie.free()
	calls.clear()

func _heard(track: StringName) -> void:
	calls.append(track)
	print(Engine.get_process_frames(),"  ",track)

func _sheet() -> void:
	var sheet := game.menu.sheet
	var m := game.mission
	var kit := m.weapons()
	check(sheet._registration == m.roster.aircraft(0).registration and sheet._points.has(m.airframe.probe_m)
		and sheet._points.has(kit.muzzles_m[1]),"ficha de Uno con la matrícula, la sonda y la boca del cañón del vuelo")
	var origin := sheet.camera.transform
	var tab := sheet._tabs[1].get_center()+(sheet.size-AircraftSheet.PAGE)*.5
	for down in [true,false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = tab
		click.global_position = tab
		get_viewport().push_input(click,true)
	var bombs := 0
	for piece in sheet.plane.get_children():
		if piece.scene_file_path==kit.store.resource_path and piece.is_visible_in_tree():
			bombs += 1
	check(sheet.index==1 and bombs==3 and sheet.plane.has_node("TER") and sheet.plane.get_node("Depositos").visible
		and sheet._pins.any(func(p): return p.anchor==AircraftCallout.Anchor.STORE),
		"la vista frontal distingue las tres cargas, el soporte y los tanques")
	check(origin!=sheet.camera.transform and not sheet.is_processing() and not game.run,
		"movimiento reducido presenta la ficha completa sin iniciar el vuelo")
	var bare := m.airframe.duplicate() as Airframe
	bare.diagrams = []
	check(not bare.has_sheet() and m.airframe.has_sheet(),"un avión sin láminas puede usar el parte de texto")

## Inspeccionar los modelos que ve la cámara, además del parte de vuelo.
func _stores() -> PackedInt32Array:
	var kit := game.mission.weapons()
	var counts := PackedInt32Array()
	for plane in game.film.stage.get_children():
		if not plane is JetExterior:
			continue
		var stations := PackedVector3Array()
		var racks := 0
		for piece in plane.get_children():
			if piece.scene_file_path == kit.rack.resource_path and piece.is_visible_in_tree():
				racks += 1
			elif piece.scene_file_path == kit.store.resource_path:
				if not piece.is_visible_in_tree() or not piece.mesh:
					return PackedInt32Array()
				stations.append(piece.position)
		if racks != 1 or not plane.get_node("Depositos").is_visible_in_tree():
			return PackedInt32Array()
		if stations != kit.stations_m.slice(0,stations.size()):
			return PackedInt32Array()
		counts.append(stations.size())
	return counts

func _fly(engage: bool, short: bool) -> void:
	var r := game.run
	var d := r.director
	var m := game.mission
	var p := r.player
	calls.clear()
	d.transmission.connect(_heard)
	check(r.formation.size()==3 and p.armament.bombs==3 and p.armament.rounds==200,"cuatro aviones y dotación inicial")
	if short:
		if movie:
			await get_tree().create_timer(23.).timeout
			game._play_film(m.passage)
			while game.film:
				await get_tree().process_frame
		Exercise.approach(r)
	var release_at := INF
	var climb_at := INF
	var previous := -1
	var withdrew := false
	var watched := false
	var passed := false
	var reversed := false
	var morning := false
	var debriefed := false
	var holds_gaze := false
	var looks_down := false
	var safe := true
	var mark := r.merchant
	var first_z := 0.
	var fuel := 0.
	for i in 73000:
		if not game.run:
			break
		if game.film:
			var film := game.film
			if film.sequence == m.strike.reversal and not reversed:
				reversed = true
				fuel = p.fuel
				check(film.remaining_stores == PackedInt32Array([0 if engage else 3,0,0,3]),"inventario por puesto incluso tras el regreso de Cuatro")
				check(_stores() == PackedInt32Array([0 if engage else 3,0,0]),"tres dobles con sus propias cargas")
				if not engage:
					game._finish_film(true)
			elif film.sequence == m.strike.debrief and not debriefed:
				debriefed = true
				check(film.camera.environment.ambient_light_energy<.2,"la vuelta del C-215 tiene luz de anochecer")
				print(Engine.get_process_frames(),"  parte")
				check(film.radio.in_person and not r.can_process() and not r.hud.visible,"revelación en el hangar, con el vuelo detenido")
				check(_stores() == PackedInt32Array([0 if engage else 3,0]),
					"regreso con los dos soportes vacíos" if engage else "regreso con la carga de Uno y el soporte vacío de Dos")
				if not engage:
					game._finish_film()
			elif film.sequence == m.strike.debrief and film.shot_index==1 and not morning:
				morning = true
				check(film.camera.environment.ambient_light_energy>.3,"el parte del día siguiente tiene luz de mañana")
			elif film.sequence == m.strike.debrief and film.radio.current:
				var crew: Dictionary = film.stage.get("crew")
				var lead: CrewMotion = crew[&"uno"].motion
				if film.radio.key==&"reparo" and film.radio.progress()>.3:
					holds_gaze = holds_gaze or (lead.subject==&"jefe" and not lead.reading
							and film.camera_shot()==film.sequence.shots[1].reverse)
				if film.radio.key==&"confirmacion" and film.radio.progress()>.75:
					looks_down = looks_down or (lead.reading and film.camera_shot()==film.sequence.shots[3].reverse)
			elif film.sequence == m.passage:
				passed = true
			await get_tree().process_frame
			continue
		if previous != d.leg:
			previous = d.leg
			print(Engine.get_process_frames(),"  ",Leg.keys()[previous]," h ",roundi(p.altitude_m())," x ",roundi(p.position.x*4.)," z ",roundi(p.position.z*4.))
			if d.leg == Leg.FIRST:
				first_z = mark.position.z
			if d.leg == Leg.SECOND:
				check(mark == r.merchant and mark.position.z > first_z and p.velocity.x < 0. and absf(p.fuel-fuel)<.002 and
					p.armament.bombs==(0 if engage else 3),"mismo barco al oeste, sin rearmar ni recargar en el viraje")
			if d.leg == Leg.RETURN:
				climb_at = d.elapsed+.45
		if d.leg == Leg.REFUEL:
			withdrew = r.formation[2].state==Wingman.State.WITHDRAW and not r.formation[2].visible
			Tutor.steer(r)
		elif d.leg == Leg.DESCENT and not short:
			if is_inf(release_at) and r.hud.state.release_pitch:
				release_at = d.elapsed + .30
			Tutor.hold(&"pitch_up", d.elapsed < release_at)
		elif d.leg == Leg.RETURN:
			Tutor.hold(&"pitch_down",d.elapsed >= climb_at and d.elapsed < climb_at+1.1)
		var first := d.leg == Leg.FIRST
		var second := d.leg == Leg.SECOND
		var distance := d.distance_m
		var watch := first and distance < 3040. and distance > 1410.
		Tutor.hold(&"observe_contact",watch)
		watched = watched or (watch and r.camera.observation_target == mark)
		var hold_early := not engage and (d.leg==Leg.DESCENT or first or d.leg==Leg.EAST or second)
		Tutor.hold(&"campaign_bomb",hold_early or (engage and ((first and distance < 350.) or second)))
		Tutor.hold(&"campaign_cannon",hold_early or (engage and (first or (second and distance < 820. and distance > 704.))))
		safe = safe and (d.weapons.rounds==0 or d.leg in [Leg.SECOND,Leg.RETURN,Leg.DONE])
		await get_tree().physics_frame
	for action in [&"pitch_up",&"pitch_down",&"throttle_up",&"throttle_down",&"campaign_bomb",&"campaign_cannon",&"observe_contact"]:
		Input.action_release(action)
	print(game.result)
	if not short:
		check(holds_gaze and looks_down,"Uno espera la respuesta del oficial y al final vuelve a mirar la carta")
		check(withdrew and passed and game.result.has("refuel") and game.result.refuel.complete,"regreso de Cuatro, carga y silencio radio")
		check(calls == [&"llamada",&"falla",&"motor",&"descenso",&"contacto",&"primera",&"salida_este",&"segunda",&"silencio",&"alivio"],"orden de las comunicaciones en vuelo")
	check(watched and safe and reversed and debriefed,"observación visual, inhibición y ambas escenas")
	check(game.menu.page==&"result" and game.result.get("outcome")==&"completa" and "Formosa" in _labels(),"cierre único con el registro histórico")
	if not game.result.has("weapons"):
		return
	var log: Dictionary = game.result.weapons
	check(game.result.wing_weapons.dropped==3 and game.result.third_weapons.dropped==3,"las sueltas de Dos y Tres son independientes de Uno")
	if engage:
		check(log.dropped==3 and log.splashes+log.bomb_hits==3 and log.detonations==0 and log.rounds>0 and "Disparaste" in _labels(),"salva, ráfaga y registro individual")
	else:
		check(log.dropped==0 and log.rounds==0 and "Conservaste" in _labels() and "sin abrir fuego" in _labels(),"ambos mandos sostenidos antes de las pasadas permiten abstenerse")
