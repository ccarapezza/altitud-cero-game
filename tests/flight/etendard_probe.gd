extends Node
## Comparación a igual entrada de piloto, altura y velocidad, a 120 Hz.
const SUE := preload("res://data/campaign/sue_prueba.tres")
const A4 := preload("res://data/campaign/trueno.tres")
const HZ := 120
const DT := 1./HZ
var failures := 0

func _ready() -> void:
	_test.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("OK      " if ok else "FALLA   ",message)

func _model() -> void:
	var model := SUE.airframe.exterior.instantiate() as JetExterior
	var box := AABB()
	for part in model.get_children():
		if part is MeshInstance3D and part.name!=&"AireCaliente":
			box = box.merge(part.transform * part.get_aabb())
	check(absf(box.size.x-14.31)<.025 and absf(box.size.z-9.60)<.025,
		"longitud y envergadura del exterior en metros · %.2f × %.2f" % [box.size.x,box.size.z])
	check(not model.find_child("TanqueBabor",true,false) and not model.find_child("AM39Estribor",true,false),
		"el tanque y el misil se montan por separado")
	var lead := SUE.roster.aircraft(0)
	var other := CrewAssignment.new()
	other.registration = "3-A-203"
	var markings := model.get_node("Matriculas") as MeshInstance3D
	model.assign(other)
	var paint := markings.get_active_material(0) as StandardMaterial3D
	model.assign(lead)
	check(is_equal_approx(paint.uv1_offset.y,.5) and is_zero_approx(markings.get_active_material(0).uv1_offset.y),
		"cambiar de 3-A-203 a 3-A-202 mantiene ambas filas independientes")
	SUE.weapons().install(model)
	var tank := model.find_child("TanqueBabor",true,false) as MeshInstance3D
	var missile := model.find_child("AM39Estribor",true,false) as MeshInstance3D
	check(tank.get_aabb().end.z<0. and missile.get_aabb().position.z>0.,
		"el depósito queda a la izquierda del piloto y el misil a la derecha")
	model.free()

func _reset(p: Aircraft, power := .51, knots := 400., altitude := 300.) -> void:
	var meters := p.tuning.meters_per_unit
	p.intent.release()
	p.intent.assisted = true
	p.reset_state(Vector3.UP*altitude/meters,Basis.IDENTITY,knots/(1.94384*meters),power,1.)

func _loop(p: Aircraft, assisted: bool) -> float:
	_reset(p,1.)
	p.intent.assisted = assisted
	p.intent.pitch = 1.
	var arc := 0.
	for i in 30*HZ:
		var before := p.velocity
		p.step(DT)
		if p.is_gloc() or p.altitude_m() < 1. or not p.orient.is_finite():
			return -1.
		arc += before.signed_angle_to(p.velocity, Vector3.BACK)
		if arc>=TAU:
			return (i+1)*DT
	return -1.

func _sample(m: MissionDef) -> Dictionary:
	var p := Aircraft.new()
	p.tuning = m.airframe.flight
	p.exterior = m.airframe.exterior
	add_child(p)
	p.set_physics_process(false)
	p.equip(m.weapons())
	_reset(p)
	p.intent.roll = 1.
	var bank := 0.
	var turn := 0.
	var angle := 0.
	for i in 5*HZ:
		p.step(DT)
		if i==35:
			bank = absf(p.bank_deg())
		angle += p.jet.roll_rate * DT
		if turn==0. and angle>=TAU:
			turn = (i+1)*DT
		if i==HZ:
			print(m.id," · un segundo de alabeo ",roundi(rad_to_deg(p.jet.roll_rate))," °/s")
	_reset(p)
	p.intent.throttle = 1.
	for i in HZ:
		p.step(DT)
	var spool := p.jet.spool
	for i in HZ*9:
		p.step(DT)
	var knots := p.speed_kn()
	_reset(p)
	p.intent.pitch = 1.
	for i in HZ:
		p.step(DT)
	var g := p.g_load()
	var path := rad_to_deg(p.jet.path)
	var loop := _loop(p,true)
	var manual := _loop(p,false)
	print("%s · banco 0,3 s %.1f° · 360° %.2f s · régimen 1 s %.3f · gas 10 s %.2f kt · tirón 1 s %.1f G %.1f° · rulo %.2f / %.2f s" % [m.id,bank,turn,spool,knots,g,path,loop,manual])
	if m==SUE:
		check(turn>0. and loop>0. and manual>0.,"tonel y rulo sin tope, también en manual")
		check(p.jet.external_drag>0. and p.jet_exterior.contacts_m.size()==18,"la carga agrega resistencia y contactos al modelo")
		_reset(p)
		for i in 15*HZ:
			p.step(DT)
		check(absf(p.altitude_m()-300.)<.6 and absf(p.speed_kn()-400.)<2.,"entrada compensada a 300 m y 400 kt")
		_reset(p,1.,400.,4100.)
		var incidence := p.aoa_deg()
		_reset(p,1.)
		check(incidence>p.aoa_deg()+.4,"a igual velocidad el aire menos denso exige más incidencia")
		var full := _terminal(p)
		p.jet.external_drag = 0.
		var clean := _terminal(p)
		check(absf(clean-1180.)<15. and full<clean-60. and full>1000.,
			"en horizontal a baja cota · limpio %.1f km/h · con tanque y AM39 %.1f km/h" % [clean,full])
		_reset(p,.3,145.,1850.)
		p.intent.assisted = false
		p.intent.pitch = 1.
		for i in HZ:
			p.step(DT)
		check(p.stall_warning() and p.is_stalled(),"el ala entra en pérdida a baja velocidad al tirar en manual")
		p.intent.release()
		for i in HZ*2:
			p.step(DT)
		check(not p.is_stalled(),"al soltar la palanca se recupera la sustentación")
	p.free()
	return {"bank":bank,"spool":spool,"g":g,"knots":knots,"loop":loop,"turn":turn}

func _terminal(p: Aircraft) -> float:
	_reset(p,1.,400.,100.)
	for i in HZ*210:
		p.step(DT)
	check(absf(p.altitude_m()-100.)<2. and p.fuel>0.,"ensayo de velocidad a 100 m sin picada ni motor detenido")
	return p.speed_kmh()

func _pad(button: JoyButton) -> void:
	for down: bool in [true,false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await get_tree().process_frame

func _campaign() -> void:
	var game := preload("res://scenes/Campaign.tscn").instantiate() as Campaign
	add_child(game)
	await get_tree().process_frame
	check(game.mission==A4 and SUE in game.missions,"Trueno y Super Étendard en la portada")
	var practice := game.menu.buttons[game.missions.find(SUE)]
	practice.grab_focus()
	check(game.south.showcase.find_child("AM39Estribor",true,false)!=null and game.mission==A4,
		"al mover el foco sólo cambia el avión de muestra")
	await _pad(JOY_BUTTON_A)
	check(game.menu.page==&"brief" and game.mission==SUE and GameState.current_mission==game.missions.find(SUE)+1 and
		GameState.selected_aircraft==&"sue" and SUE.roster.aircraft(0).registration=="3-A-202",
		"la segunda salida lleva al guía de la sección del 4 de mayo")
	var sheet := game.menu.sheet
	check(sheet.index==0 and sheet._pins.size()==6 and sheet.plane.find_child("TanqueBabor",true,false)!=null,
		"ficha de sistemas con el tanque de babor")
	sheet.next_view()
	check(sheet.index==1 and sheet._pins.size()==4 and sheet.plane.find_child("AM39Estribor",true,false)!=null,
		"segunda lámina con el misil de estribor")
	game.choose(&"help")
	game.choose(&"back")
	game.choose(&"back")
	check(game.menu.page==&"home" and game.mission==A4 and game.menu.buttons[game.missions.find(SUE)].has_focus(),
		"volver conserva el foco sin cambiar la misión del archivo")
	await _pad(JOY_BUTTON_A)
	await _pad(JOY_BUTTON_A)
	var r := game.run
	check(r!=null and game.film==null,"entrada directa al ensayo sin plan")
	if r:
		var p := r.player
		check(r.formation.is_empty() and not r.merchant and not r.tanker and r.radio.key.is_empty(),
			"sin buque, numeral, cisterna ni diálogo")
		check(r.hud.state.sortie_leg==Sortie.Leg.FREE_FLIGHT and r.hud.state.aircraft_id==&"sue"
			and p.tuning==SUE.airframe.flight and p.jet_exterior.contacts_m.size()==18,
			"instrumentos, avión y contactos propios de la salida")
		r.director.elapsed = SUE.timeout_s+10.
		p.position.x = (SUE.vessel_at+5000.)/p.tuning.meters_per_unit
		p.position.z = 5000.
		for action in [&"campaign_cannon",&"campaign_bomb",&"launch_exocet",&"roll_right"]:
			Input.action_press(action)
		for i in 42:
			await get_tree().physics_frame
		for action in [&"campaign_cannon",&"campaign_bomb",&"launch_exocet",&"roll_right"]:
			Input.action_release(action)
		check(p.armament.missiles==1 and p.armament.bombs==0 and p.armament.rounds==0 and
			r.get_children().all(func(n: Node) -> bool: return not n is Projectile),"AM39 asegurado ante la orden de fuego")
		check(r.director.leg==Sortie.Leg.FREE_FLIGHT and absf(p.bank_deg())>8. and not game.menu.visible,
			"vuela sin límites de recorrido ni reloj de combate")
		r.camera.set_mode(FlightCamera.Mode.COCKPIT)
		await get_tree().process_frame
		await get_tree().process_frame
		check(r.hud.state.in_cockpit,"vista interna del Super Étendard")
		game._pause()
		check(game.menu.page==&"pause" and not r.can_process(),"pausa del ensayo")
		game.choose(&"resume")
		p.position.y = -1.
		for i in 5:
			await get_tree().physics_frame
		check(game.south.impact!=null and game.south.impact.find_child("AM39Estribor",true,false)!=null
			and game.south.impact.find_child("TanqueBabor",true,false)!=null,"impacto en el agua con la carga instalada")
		game.south.finish_impact()
		await get_tree().process_frame
		await get_tree().process_frame
		check(not game.run and game.menu.page==&"result" and game.menu.buttons.size()==2,
			"parte del ensayo sin resultados de combate")
		game.choose(&"retry")
		check(game.run.player.tuning==SUE.airframe.flight and game.run.camera.is_cockpit()
			and game.run.player.jet_exterior.contacts_m.size()==18,"repetir conserva la vista y monta una sola dotación")
		game._pause()
		game.choose(&"abandon")
		game.choose(&"accept")
		game.menu.activate()
		game.choose(&"launch")
		check(game.run.definition==A4 and game.run.merchant!=null and game.run.formation.size()==A4.strike.section_count-1 and
			game.run.player.jet.external_drag==0.,"volver a Trueno recupera el A-4B y la formación")
	if game.run:
		game._dispose()
	game.click.stop()
	game.music.stop()
	game.queue_free()
	await get_tree().process_frame
	var direct := preload("res://tests/Etendard.tscn").instantiate() as Campaign
	add_child(direct)
	await get_tree().process_frame
	await get_tree().process_frame
	check(direct.run and direct.run.definition==SUE and direct.missions[0]==A4 and not direct.menu.visible,
		"F6 abre el mismo ensayo y mantiene el catálogo de campaña")
	direct._dispose()
	direct.music.stop()
	direct.click.stop()
	direct.queue_free()
	var drain := Time.get_ticks_msec()+280
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame

func _test() -> void:
	_model()
	var sue := _sample(SUE)
	var a4 := _sample(A4)
	check(sue.bank<a4.bank*.8 and sue.turn>a4.turn*1.24,"el alabeo naval tarda más en arrancar y completar la vuelta")
	check(sue.g<a4.g*.8 and sue.loop>a4.loop*1.25,"el viraje vertical del Super Étendard es más abierto")
	check(sue.spool<a4.spool-.1 and absf(sue.knots-a4.knots)>4.,"el cambio de gas produce transitorios distintos")
	await _campaign()
	print("EtendardSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)
