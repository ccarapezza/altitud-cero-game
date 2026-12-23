extends Node
## Vuelo integral con los mandos de campaña. --muestra permite grabar la
## misma salida con --write-movie, sin las pruebas de reintentos.
const Tutor := preload("res://tests/campaign/refuel_pilot.gd")
const Exercise := preload("res://tests/campaign/trueno_exercise.gd")
const Leg := Sortie.Leg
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
	var clean := not "Formosa" in m.brief
	for cue in m.cast_dialogue().cues:
		clean = clean and cue.audio != null and not cue.levels.is_empty() and cue.role.avatar != null
		if cue.track in [&"plataforma",&"carta",&"pareja",&"salida",&"noticia",&"gente",&"confirmacion"]:
			clean = clean and cue.visemes.length()==cue.levels.length()
		if cue.track != &"noticia":
			clean = clean and not "Formosa" in cue.text
	check(clean,"voces, retratos, labios en tierra y nombre reservado para el parte")
	if not movie:
		game.choose(&"practice")
		game.choose(&"observation")
		check(game.mission.strike == null and game.mission.loadout == &"observacion","tutorial accesible desde el polígono")
		game.choose(&"back")
		check(game.mission == m and game.menu.page == &"practice","salir del tutorial restaura Trueno")
		game.choose(&"back")
	game.choose(&"brief")
	if movie:
		await get_tree().create_timer(3.).timeout
	game.choose(&"plan")
	check(game.film and game.film.radio.in_person,"orden de operaciones en tierra")
	if not movie:
		game._finish_film()
	while game.film:
		await get_tree().process_frame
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

func _heard(track: StringName) -> void:
	calls.append(track)
	print(Engine.get_process_frames(),"  ",track)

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
	var debriefed := false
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
				check(film.remaining_stores == PackedInt32Array([0 if engage else 3,0,0]),"tres dobles con sus propias cargas")
				if not engage:
					game._finish_film(true)
			elif film.sequence == m.strike.debrief and not debriefed:
				debriefed = true
				print(Engine.get_process_frames(),"  parte")
				check(film.radio.in_person and not r.can_process() and not r.hud.visible,"revelación en el hangar, con el vuelo detenido")
				if not engage:
					game._finish_film()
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
