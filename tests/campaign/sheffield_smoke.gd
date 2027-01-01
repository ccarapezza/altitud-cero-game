extends Node
## Integración con el mismo catálogo y los mismos controladores que F5.
const Pilot := preload("res://tests/campaign/sheffield_pilot.gd")
const Leg := Sortie.Leg
const DT := 1./120.
const READING := SearchRadar.Reading
var game: Campaign
var failures := 0
var base: MissionDef

func _ready() -> void:
	Bindings.config_path = "user://sheffield-ensayo-%d.cfg" % OS.get_process_id()
	Bindings.reset_all()
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_test.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
	print("OK     " if ok else "FALLA  ",what)

func _send(id: StringName, pad := false, pressed := true) -> void:
	var e := Bindings.primary(id,pad).duplicate() as InputEvent
	# Godot 4.8 distingue el teclado del primer joystick.
	e.device = 2 if pad else InputEventKey.new().device
	if e is InputEventJoypadMotion:
		if not pressed:
			e.axis_value = 0.
	else:
		e.pressed = pressed
		if e is InputEventKey:
			e.keycode = Bindings.key_code(e)
			e.physical_keycode = e.keycode
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _press(id: StringName, pad := false) -> void:
	_send(id,pad)
	_send(id,pad,false)

func _click(panel: NavalPanel, at: Vector2, button := MOUSE_BUTTON_LEFT) -> void:
	var e := InputEventMouseButton.new()
	e.position = panel._panel*at
	e.button_index = button
	e.pressed = true
	game._input(e)
	e.pressed = false
	game._input(e)

func _book() -> void:
	game.choose(&"cards")
	var deck := game.menu.deck
	check(deck and deck.book.cards.size()==6 and not game.menu.sheet,"la ficha abre seis láminas")
	_press(&"ui_right")
	_press(&"ui_accept",true)
	check(deck.index==2,"pasar de lámina con teclado y mando")
	var e := InputEventMouseButton.new()
	e.position = deck._offset+deck._marker(4).get_center()*deck._scale
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	game._input(e)
	check(deck.index==4,"selección de una página con el mouse")
	_press(&"ui_cancel",true)
	check(game.menu.page==&"brief" and game.menu.sheet and not game.menu.deck and game.menu._choice==&"cards","salir conserva foco y ficha")
	var loading := BriefingDeck.new()
	add_child(loading)
	loading.setup(base.handbook,true,true,5)
	loading.progress = .28
	loading._process(loading.book.seconds_per_card+.01)
	check(loading.index==0 and loading.reduced and not loading.handle(e),"la carga rota sin capturar entrada ni exigir interacción")
	remove_child(loading)
	loading.queue_free()
	game.choose(&"plan")
	while not game.film.desk.visible:
		game.film._next()
	_press(&"go_home",true)
	check(game.film and not game.film.desk.visible and not game.run,"omitir sólo la mesa con mando")
	game._finish_film(true)

func _instruments() -> void:
	var copy := base.naval.duplicate(true) as NavalRoute
	copy.field.width_m = 28.
	copy.echoes[0] = Vector3(.29,-.1,.62)
	check(not copy.field.paved(Vector3(200,20,20)) and base.naval.field.paved(Vector3(200,20,20)) and
			copy.echoes[0]!=base.naval.echoes[0],"pista y ecos independientes por recurso")
	copy.focus = 55
	check(not copy.valid() and base.naval.valid(),"se rechazan referencias fuera de la tabla")
	var invalid := base.duplicate() as MissionDef
	invalid.free_flight = true
	check(not invalid.valid_naval() and base.valid_naval(),"validación de modos incompatibles")
	game.choose(&"plan")
	var desk := game.film.desk
	while not desk.visible and game.film.shot_index<game.film.sequence.shots.size()-1:
		game.film._next()
	var r := desk.instrument
	game.film._process(60.)
	_press(&"section_call")
	check(desk.visible and not r.signalled,"el ensayo espera al alumno y la señal no salta la primera lectura")
	_press(&"radar_emit")
	r.tick(1.,true,true)
	_press(&"radar_emit",true)
	check(not r.missed_once and r.reading==READING.PARTIAL and Bindings.use_pad,"teclado y mando interrumpen el mismo barrido")
	_click(desk,desk._knob(0),MOUSE_BUTTON_WHEEL_DOWN)
	_click(desk,desk._key_rect(0).get_center())
	r.tick(r.route.sweep_s,true,true)
	check(r.reading==READING.ADJUST and not r.missed_once and r.scale_index==0,"rueda y botón · ajuste erróneo no consume el vacío")
	_press(&"radar_up",true)
	_press(&"radar_next")
	for i in 4:
		_press(&"radar_up")
	r.tick(r.route.sweep_s,true,true)
	check(r.gain==9 and not r.missed_once,"ganancia saturada")
	_press(&"radar_down",true)
	r.tick(r.route.sweep_s,true,true)
	check(r.reading==READING.EMPTY and not r.emitting and r.sweep==1.,"lectura completa sin ecos")
	_press(&"section_call",true)
	_press(&"radar_emit")
	r.tick(r.route.sweep_s,true,false)
	check(r.reading==READING.SIGNAL,"la señal no adelanta el nuevo sector")
	r.tick(r.route.sweep_s,true,true)
	_click(desk,NavalPanel.SCOPE+r.project(r.traces[1])*NavalPanel.RADIUS)
	check(r.selected==1 and not desk.graduated,"un eco fuera de la zona no cierra la lección")
	_click(desk,NavalPanel.SCOPE+Vector2(.42,-.52)*NavalPanel.RADIUS)
	check(desk.graduated and not r.emitting,"un clic designa y la mesa reconoce la marca correcta")
	_press(&"designate",true)
	check(game.film and r.selected==0 and r.traces.size()==3 and not game.run,"clic y confirmación del mando en la carta")
	_press(&"erase_echo")
	check(r.selected<0,"borrar sin lanzar")
	_click(desk,desk._key_rect(1).get_center())
	_press(&"missile_order")
	check(r.selected==0 and "asegurada" in r.status(),"en la mesa la carga está inhibida")
	_press(&"pause_flight",true)
	check(game.film.paused and not desk.is_processing(),"pausa también en el ensayo de la previa")
	_press(&"pause_flight")
	r.tick(r.route.stale_s+.1,true,true)
	check(r.reading==READING.EXPIRED and r.selected<0 and r.traces.is_empty(),"la última observación pierde vigencia")
	game.film._process(.1)
	game.film._process(3.1)
	check(not desk.visible and game.film,"la marca completa el ejercicio y conserva el resto del plan")
	game._finish_film()
	check(not game.run.naval.radar.missed_once and not game.run.naval.radar.emitting,"el ensayo no modifica el sensor de vuelo")
	game._pause()
	game.choose(&"cards")
	_press(&"ui_cancel")
	check(game.menu.page==&"pause" and game.run.process_mode==Node.PROCESS_MODE_DISABLED,"consultar láminas no reanuda un vuelo pausado")
	var new_key := InputEventKey.new()
	new_key.physical_keycode = KEY_Y
	check(Bindings.assign(&"radar_emit",new_key,true).is_empty() and Bindings.key_code(Bindings.primary(&"radar_emit",false))==KEY_Y,
			"reasignación durante la pausa")
	game._resume()
	_press(&"gear")
	check(game.run.player.landing.down,"seguro de tren sobre la pista")
	_press(&"flaps_more",true)
	_press(&"flaps_less")
	check(game.run.player.landing.flap==0,"flaps con mando y teclado")
	Bindings.reset_all()

func _strip() -> void:
	var n := game.run.naval
	var p := n.player
	var gear := p.landing
	var m := p.tuning.meters_per_unit
	check(not gear.supported(Vector3(150,20,gear.strip.width_m*.5-.5),Basis.IDENTITY),"una rueda fuera de la franja basta para una excursión")
	gear.extension = 1.
	var drag := gear.drag()
	var lift := gear.lift_scale()
	gear.set_airborne()
	check(gear.drag()<drag and gear.lift_scale()<lift,"los mandos modifican resistencia y sustentación")
	for reason in [&"ala",&"sin_tren",&"excursion",&"golpe",&"rebote",&"suave"]:
		gear.failure = &""
		p.jet.bank = .21 if reason==&"ala" else 0.
		p.position = Vector3(300,gear.strip.elevation_m+1.,70. if reason==&"excursion" else 0.)/m
		p.velocity = Vector3(97.,-8. if reason==&"golpe" else -5. if reason==&"rebote" else -2.,0.)/m
		gear.gear = 0. if reason==&"sin_tren" else 1.
		gear._touch(p)
		if reason==&"rebote":
			check(not gear.ground and p.velocity.y>0.,"rebote recuperable")
		elif reason==&"suave":
			check(gear.ground and is_equal_approx(p.velocity.x,97./m),"toque suave conserva velocidad horizontal")
		else:
			check(gear.failure==reason,"contacto · "+reason)
	game.choose(&"retry")
	p = game.run.player
	_send(&"throttle_up")
	for i in 960:
		p.step(DT)
	_send(&"throttle_up",false,false)
	var v := p.speed
	_send(&"throttle_down")
	_send(&"brake",true)
	game.run.overlay.poll(DT)
	for i in 1000:
		p.step(DT)
	_send(&"throttle_down",false,false)
	_send(&"brake",true,false)
	check(v>0. and p.speed==0. and not p.landing.airborne,"despegue abortado con el freno del mando")

func _hands_on(pad: bool) -> void:
	var n := _trial(&"pista")
	var p := n.player
	var controls := "mando" if pad else "teclado"
	_press(&"flaps_more",pad)
	_send(&"throttle_up",pad)
	var pull := false
	for i in 120*40:
		if p.speed_kn()>=170. and not pull:
			_send(&"pitch_down",pad)
			pull = true
		p.step(DT)
		n.wing._physics_process(DT)
		n._physics_process(DT)
		if n.leg==Leg.CLIMB or n.leg==Leg.DONE:
			break
	_send(&"throttle_up",pad,false)
	_send(&"pitch_down",pad,false)
	check(n.leg==Leg.CLIMB and not p.landing.ground and p.landing.extension==.5,"rotación y despegue con "+controls)
	if n.leg==Leg.DONE:
		await get_tree().process_frame
		return
	_press(&"gear",pad)
	_press(&"flaps_less",pad)
	n.begin_final()
	_press(&"gear",pad)
	_press(&"flaps_more",pad)
	_press(&"flaps_more",pad)
	var braking := false
	# Llegar a la pista con el timón pisado. El morro se endereza rodando, sin saltos.
	var pedal := false
	var crossed := 0.
	var jump := 0.
	for i in 120*140:
		var nose := p.orient.x
		if not pedal and p.altitude_m()-p.landing.strip.elevation_m<8.:
			pedal = true
			_send(&"yaw_right",pad)
		if p.landing.ground and not braking:
			crossed = absf(p.jet.slip)
			_send(&"yaw_right",pad,false)
			_send(&"brake",pad)
			_send(&"throttle_down",pad)
			braking = true
		game.run.overlay.poll(DT)
		p.step(DT)
		jump = maxf(jump,nose.angle_to(p.orient.x))
		n.wing._physics_process(DT)
		n._physics_process(DT)
		if n.leg==Leg.DONE:
			break
	_send(&"brake",pad,false)
	_send(&"throttle_down",pad,false)
	check(braking and p.landing.ground and game.result.get("arrived",false),"final con tren y flaps inmediatos y frenada con "+controls)
	check(crossed>.03 and jump<.02 and p.jet.slip==0.,"toque con %.1f° de derrape y giro máximo de %.2f° por tick" % [rad_to_deg(crossed),rad_to_deg(jump)])
	if p.water_impact:
		game.south.finish_impact()
	await get_tree().process_frame
	if game.film:
		game._finish_film()

func _box_frame() -> PackedScene:
	var plane := JetExterior.new()
	plane.registrations = PackedStringArray(["3-A-202","3-A-203"])
	var jet := base.airframe.exterior.instantiate() as JetExterior
	plane.contacts_m = jet.contacts_m.duplicate()
	jet.free()
	for part in ["Fuselaje","Tobera","AireCaliente"]:
		var node := MeshInstance3D.new()
		node.name = part
		if part=="Fuselaje":
			node.mesh = BoxMesh.new()
			node.mesh.size = Vector3(12,1,2)
		plane.add_child(node)
		node.owner = plane
	var scene := PackedScene.new()
	scene.pack(plane)
	plane.free()
	return scene

func _fly(assist: bool, abort := false, substitute := false) -> Dictionary:
	game.mission = base
	if substitute:
		game.mission = base.duplicate() as MissionDef
		game.mission.airframe = base.airframe.duplicate() as Airframe
		game.mission.airframe.exterior = _box_frame()
	game.settings.assist = assist
	game.choose(&"retry")
	var pilot := Pilot.new(game.run,assist)
	var n := game.run.naval
	var original := n.player.jet_exterior.contacts_m.size()
	pilot.abort_search = abort
	pilot.show_trace = OS.get_cmdline_user_args().has("--trace")
	var crossings := 0
	for i in 120*800:
		if n.leg==Leg.DONE:
			break
		pilot.step()
		if game.film:
			crossings += 1
			game._finish_film()
	var result := game.result.duplicate(true)
	print("Vuelo · ayudas ",assist," · caja ",substitute," · regreso sin lanzar ",abort," · ",snappedf(n.elapsed,.01)," s")
	check(n.leg==Leg.DONE and result.get("arrived",false) and crossings==3,"cabecera, cita, cruce, búsqueda, regreso y detención")
	check(pilot.liftoff and pilot.landed and n.player.landing.ground and n.player.speed<.26,"continuidad de velocidad y actitud en ambos cambios de superficie")
	check(n.refuel_report.get("disconnects")==1 and n.refuel_report.get("complete",false) and n.wing.loaded and
			not n.player.precision_step.is_valid() and not game.run.stage.lead.probe.visible,"dos mangueras, desacople, reacople y salida del modo de precisión")
	if abort:
		check(result.get("stores")==[1,1] and result.get("report")==&"empty" and not n.strike.committed,"volver sin eco conserva las dos cargas")
	else:
		check(pilot.lost and pilot.rejoined and n.wing.received,"el Dos pierde y recupera al guía en el chubasco")
		check(n.strike.departures[1]>n.strike.departures[0] and n.strike.orders[1]>n.strike.orders[0] and result.get("stores")==[0,0] and n.weapons.missiles==1 and n.wing_weapons.missiles==1,"dos decisiones, dos inventarios, dos separaciones")
		var jet := n.player.jet_exterior
		check(not jet.get_node(base.weapons().missile_mesh).visible and jet.find_child("TanqueBabor",true,false).visible and
				jet.contacts_m.size()==original-base.weapons().missile_contact_count and n.player.jet.external_drag<base.weapons().external_drag,"separar retira sólo el AM39 y sus contactos")
	if n.player.water_impact:
		game.south.finish_impact()
	await get_tree().process_frame
	if game.film:
		check(game.film.sequence==n.route.return_scene and Array(game.film.remaining_stores)==result.stores,"regreso con la carga de cada avión")
		game._finish_film()
		check((game.film!=null)==(not abort),"puente condicionado por el resultado de la sección")
		if game.film:
			game.film.set_paused(true)
			game._finish_film(true)
	check(game.menu.page==&"result" and game.result==result and not game.run,"un solo parte aunque se omita una escena")
	if game.run:
		game._dispose()
	return result

func _trial(mode: StringName = &"radar") -> NavalSortie:
	game.mission = base.duplicate() as MissionDef
	game.mission.exercise = mode
	game.choose(&"retry")
	return game.run.naval

func _at_height(n: NavalSortie, meters: float) -> void:
	n.player.position.y = meters/n.player.tuning.meters_per_unit

func _cross_gap(n: NavalSortie) -> void:
	var meters := n.player.tuning.meters_per_unit
	n.player.position.x += (n.route.gap_m+1.)/meters
	n._search(DT,n.player.position*meters)
	_at_height(n,230.)

func _manual_search(pad: bool) -> void:
	game.settings.assist = true
	var n := _trial()
	var p := n.player
	var r := n.radar
	var held := &""
	for i in 120*75:
		var down := r.missed_once and (not r.signalled or n.transit_left>0.)
		var action := &"pitch_up" if down and not n.low() else &"pitch_down" if not down and not n.in_band() else &""
		if held!=action:
			if held:
				_send(held,pad,false)
			held = action
			if held:
				_send(held,pad)
		if down and n.low() and not r.signalled:
			_press(&"section_call",pad)
		if n.ready_to_scan() and not r.emitting:
			_press(&"radar_emit",pad)
		p.step(DT)
		n.wing._physics_process(DT)
		n._physics_process(DT)
		if not r.traces.is_empty() or n.leg!=Leg.SEARCH:
			break
	if held:
		_send(held,pad,false)
	check(r.completed==2 and not r.traces.is_empty() and n.events.count("sector")==1,
		"dos subidas y un rasante con mandos asistidos de "+("mando" if pad else "teclado"))
	if r.traces.is_empty():
		print("Fin de prueba en ",p.altitude_m()," m, ",n.events," · ",r.status())

func _devices() -> void:
	for mode in ["mouse","teclado","mando"]:
		var n := _trial()
		var panel := game.run.overlay
		var r := n.radar
		var pad: bool = mode=="mando"
		var mouse: bool = mode=="mouse"
		n.command(&"radar_emit")
		check(not r.emitting,"no se obtiene una lectura al ras")
		_at_height(n,230.)
		n.command(&"radar_emit")
		r.tick(.5,true,true)
		_at_height(n,400.)
		n._search(DT,n.player.position*n.player.tuning.meters_per_unit)
		check(not r.emitting and r.reading==READING.PARTIAL and not r.missed_once,"salir de la banda interrumpe la lectura")
		_at_height(n,230.)
		if mouse:
			_click(panel,panel._key_rect(0).get_center())
		else:
			_press(&"radar_emit",pad)
		r.tick(r.route.sweep_s,true,true)
		n.command(&"section_call")
		check(not r.signalled,"hace falta volver al rasante para dar la señal")
		_at_height(n,95.)
		if mouse:
			_click(panel,panel._call_rect(0).get_center())
		else:
			_press(&"section_call",pad)
		_at_height(n,230.)
		n.player.position.x += 100.
		n._search(DT,n.player.position*n.player.tuning.meters_per_unit)
		n.command(&"radar_emit")
		check(not r.emitting and n.transit_left==n.route.gap_m,"ganar altura antes de tiempo no suma distancia")
		_at_height(n,95.)
		_cross_gap(n)
		if mouse:
			_click(panel,panel._key_rect(0).get_center())
		else:
			_press(&"radar_emit",pad)
		r.tick(r.route.sweep_s,true,true)
		if mouse:
			_click(panel,NavalPanel.SCOPE+Vector2(.42,-.52)*NavalPanel.RADIUS)
			check(r.selected==0 and not n.strike.committed,"un clic en vuelo marca sin dar la orden")
			_click(panel,panel._call_rect(1).get_center())
		else:
			_send(&"cursor_right",pad)
			panel.poll(.5)
			_send(&"cursor_right",pad,false)
			_send(&"cursor_up",pad)
			panel.poll(.62)
			_send(&"cursor_up",pad,false)
			_press(&"designate",pad)
			_press(&"missile_order",pad)
		check(r.selected==0 and r.missed_once and r.signalled and n.strike.committed and n.strike.departures[0]<0.,
				"misma lectura, selección y orden diferida con "+mode)

func _order(index: int, partner: bool) -> NavalSortie:
	var n := _trial()
	var r := n.radar
	n.command(&"missile_order")
	check(not n.strike.committed,"orden sin designación inhibida")
	_at_height(n,230.)
	_press(&"radar_emit",true)
	r.tick(r.route.sweep_s,true,true)
	_at_height(n,95.)
	_press(&"section_call")
	_cross_gap(n)
	_press(&"radar_emit")
	r.tick(r.route.sweep_s,true,true)
	_send(&"cursor_right",true)
	game.run.overlay.poll(.35)
	_send(&"cursor_right",true,false)
	check(r.cursor.x>.2 and n.player.intent.roll==0. and n.player.intent.yaw==0.,"stick derecho independiente del vuelo")
	var pt := r.traces[index]
	r.cursor = Vector2(pt.x,pt.y)
	_press(&"designate")
	check(r.selected==index and not n.strike.committed,"marcar no dispara")
	n.observed = true
	n.wing.received = partner
	n.wing.scan_s = r.route.sweep_s if partner else 0.
	n.wing.contact = partner
	_send(&"missile_order",true)
	_press(&"toggle_camera")
	game._pause()
	game._resume()
	_send(&"missile_order",true,false)
	for i in 1800:
		n._physics_process(DT)
	check(n.events.count("order")==1 and n.events.count("release_0")==1 and n.strike.resolved and game.result.is_empty(),"pulsación sostenida, cámara y pausa conservan una orden privada")
	n.begin_final()
	return n

func _variants() -> void:
	var n := _order(1,false)
	check(not n.strike.impact and n.checkpoint.stores==[0,1],"lectura errónea, numeral sin señal y cargas distintas")
	var original := n.checkpoint.duplicate(true)
	for i in 2:
		n.player.fuel -= .07
		n.player.velocity *= .8
		n.player.landing.flap = 2
		n.events.append("extra")
		n._finish(&"golpe")
		n._finish(&"completa")
		await get_tree().process_frame
		check(game.result.can_retry and not game.film and not game.result.has("impact") and game.approach_copy==original,"el accidente conserva la copia sin revelar el resultado")
		game.choose(&"approach")
		n = game.run.naval
		check(n.leg==Leg.FINAL and n.player.velocity==original.velocity and n.player.orient==original.orient and
				n.player.fuel==original.fuel and n.player.landing.flap==original.flap and n.events==original.events and
				n.wing.transform==original.wing and n.elapsed==original.time and n.strike.snapshot()==original.strike and
				[n.player.armament.missiles,n.wing.armament.missiles]==original.stores and n.checkpoint==original,
				"reintento %d · avión, Dos, combustible, reloj, eventos e inventario" % (i+1))
	n._finish(&"completa")
	await get_tree().process_frame
	var parked: Array = game.film.stage.planes
	check(not parked[0].get_node(base.weapons().missile_mesh).visible and parked[1].get_node(base.weapons().missile_mesh).visible,"en plataforma sólo el Dos vuelve con el misil")
	game._finish_film()
	check(not game.film and not game.result.impact and game.result.report==&"launch" and game.result.stores==[0,1],"lanzamiento sin impacto, sin puente")
	var report := game.result.duplicate(true)
	game.choose(&"archive")
	game.choose(&"back")
	check(game.result==report,"archivo histórico separado del parte")
	n = _order(1,true)
	check(n.strike.impact and n.strike.contacts==[1,0] and n.strike.hits==[false,true],"el impacto del numeral cuenta para la sección")
	n._finish(&"sin_tren")
	await get_tree().process_frame
	check(not game.film and not game.result.has("impact"),"no se filtra el impacto si falla el aterrizaje")
	game.choose(&"approach")
	n = game.run.naval
	n._finish(&"completa")
	await get_tree().process_frame
	game._finish_film()
	check(game.film and game.film.sequence==n.route.bridge_scene and game.closing.is_empty(),"puente una vez tras recuperar la aproximación")
	if game.film:
		game._finish_film()
	n = _trial(&"pista")
	check(game.approach_copy.is_empty() and n.leg==Leg.RUNWAY and n.events.size()==1 and n.player.armament.missiles==1 and n.wing.armament.missiles==1,"reinicio limpio desde cabecera")
	n.player.landing.set_airborne()
	n._rendezvous()
	game._finish_film()
	n.command(&"go_home")
	check(n.leg==Leg.RETURN and not n.player.precision_step.is_valid(),"regreso anticipado desde el Hércules")
	n.begin_final()
	var start := n.checkpoint.duplicate(true)
	n.player.controller = null
	n.player.intent.assisted = true
	n.player.intent.throttle = 1.
	for i in 120*115:
		n.player.step(DT)
		n._physics_process(DT)
		if "go_around" in n.events:
			break
	n.save_approach()
	check(n.leg==Leg.FINAL and "go_around" in n.events and n.player.fuel<start.fuel and n.checkpoint==start,"frustrada en vuelo con consumo y sin segunda copia")
	n._finish(&"completa")
	await get_tree().process_frame
	game._finish_film()
	check(not game.film and game.result.report==&"early","regreso antes de la zona")
	n = _trial()
	n.radar.exposure = n.route.exposure_s
	n._physics_process(DT)
	check(n.leg==Leg.RETURN and not n.strike.committed,"exposición agotada cierra la búsqueda sin lanzar")
	n = _trial()
	n.player.position.y = -2.
	n.player.step(DT)
	check(n.player.water_impact and game.south.impact!=null,"agua fuera de la costa")
	game.south.finish_impact()
	await get_tree().process_frame
	check(not game.result.can_retry and not game.result.has("impact") and not game.film,"interrupción anterior a la final")
	game.choose(&"home")
	check(game.approach_copy.is_empty(),"volver al menú descarta la copia")

func _shortcuts() -> void:
	# Abrir las cuatro escenas tal como lo hace F6. Liberar cada campaña
	# antes de crear otra para que no compartan la entrada ni el bus de vuelo.
	for name_id in ["Sheffield","Pista","Radar","Etendard"]:
		var shortcut := load("res://tests/%s.tscn" % name_id) as PackedScene
		var active := shortcut.instantiate() as Campaign
		add_child(active)
		for i in 10:
			await get_tree().process_frame
		var target := Leg.FREE_FLIGHT if name_id=="Etendard" else Leg.SEARCH if name_id=="Radar" else Leg.RUNWAY
		var exercise := &"pista" if name_id=="Pista" else &"radar" if name_id=="Radar" else &""
		check(active.run and active.run.director.leg==target and active.run.definition.exercise==exercise and
				active.mission.id==(&"sue_prueba" if name_id=="Etendard" else &"sheffield"),
				"F6 · "+name_id+" abre el tramo del catálogo")
		active._dispose()
		active.music.stop()
		active.click.stop()
		active.queue_free()
		await get_tree().process_frame

func _test() -> void:
	game.choose(&"sheffield")
	base = game.mission
	check(base.id==&"sheffield" and not base.free_flight and game.menu.departure_index(&"sue_prueba")>0,"campaña y ensayo libre con IDs distintos")
	_book()
	_instruments()
	_strip()
	await _hands_on(false)
	await _hands_on(true)
	var reference := await _fly(true)
	await _fly(false)
	await _fly(true,true)
	var other := await _fly(true,false,true)
	check(reference==other,"con una malla de caja se conservan tiempos, consumo, acciones y desenlace")
	_manual_search(false)
	_manual_search(true)
	_devices()
	await _variants()
	game.music.stop()
	game.click.stop()
	game.queue_free()
	await get_tree().process_frame
	await _shortcuts()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Bindings.config_path))
	Bindings.config_path = Bindings.CONFIG
	var drain := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	print("SheffieldSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)
