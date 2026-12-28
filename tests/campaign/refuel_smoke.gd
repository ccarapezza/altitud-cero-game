extends Node
## Cita, mangueras, corte, reintento, mandos de joystick y perfil alternativo.
const Tutor := preload("res://tests/campaign/refuel_pilot.gd")
const TRUENO := preload("res://data/campaign/trueno.tres")
const Phase := RefuelFlight.Phase
var failures := 0
var game: Campaign
var axes := {}

func check(ok: bool, what: String) -> void:
	print("OK   " if ok else "FALLA   ",what)
	if not ok:
		failures += 1

func _ready() -> void:
	game = preload("res://tests/Reabastecimiento.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_test.call_deferred()

func _axis(axis: JoyAxis, value: float) -> void:
	if axes.get(axis,0.) == value:
		return
	axes[axis] = value
	var e := InputEventJoypadMotion.new()
	e.device = 0
	e.axis = axis
	e.axis_value = value
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _pad(x: float,y: float,throttle: float) -> void:
	_axis(JOY_AXIS_LEFT_X,x)
	_axis(JOY_AXIS_LEFT_Y,y)
	_axis(JOY_AXIS_TRIGGER_LEFT,maxf(0.,-throttle))
	_axis(JOY_AXIS_TRIGGER_RIGHT,maxf(0.,throttle))

func _test() -> void:
	await get_tree().process_frame
	var r := game.run
	var d := r.director
	var p := r.player
	var mpu := p.tuning.meters_per_unit
	check(p.altitude_m()==TRUENO.refuel.height_m and p.fuel<.7,"F6 empieza sobre la capa, con gasto de la formación")
	for i in 120:
		await get_tree().physics_frame
	var f := d.refueling
	check(d.leg==Sortie.Leg.REFUEL and f and r.tanker and r.radio.key.is_empty(),"encuentro sin radio")
	if not f or not r.tanker:
		get_tree().quit(1)
		return
	var stage := r.tanker
	check(stage.rotors.size()==4 and stage.hoses.size()==2 and stage.baskets.size()==2 and stage.engine.playing
		and stage.engine.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD, "cuatro hélices, dos mangueras y sonido continuo")
	r.camera.set_mode(FlightCamera.Mode.COCKPIT)
	await get_tree().process_frame
	await get_tree().process_frame
	check(stage._probe and stage._probe.visible and not p._model.visible,"la sonda del modelo sigue en cabina")
	r.camera.set_mode(FlightCamera.Mode.CHASE)
	var hose_gap := 0.
	var initial_resets := p.jet.reset_count
	var paired := false
	var red := false
	var stopped := false
	var saw_drop := false
	var fuel_cut := 0.
	var cut_at := 0.
	var max_step := 0.
	var last := p.position
	var breaks := 0
	var elapsed_at_cut := 0.
	var full := false
	var correct := true
	for i in 15500:
		if not is_instance_valid(r) or d.leg!=Sortie.Leg.REFUEL:
			break
		if f.phase==Phase.TRANSFER and f.contact_s>2. and not stopped:
			stopped = true
			game._pause()
			var frozen := [f.elapsed,p.position,p.fuel,stage.position,r.wingman.position]
			await get_tree().create_timer(.2).timeout
			check(frozen==[f.elapsed,p.position,p.fuel,stage.position,r.wingman.position]
				and stage.engine.stream_paused and stage.valve.stream_paused,"pausa congela aviones, entrega y audio")
			game.choose(&"resume")
		if f.coupled():
			if stage.lights[0].emission.is_equal_approx(RefuelStage.GREEN) and r.wingman.connected:
				paired = true
			hose_gap = maxf(hose_gap,stage.baskets[0].global_position.distance_to(p.to_global(f.probe_m/mpu))*mpu)
			if f.phase==Phase.FULL:
				full = p.fuel>.91 and p.fuel<TRUENO.refuel.target_fuel-.01
				red = stage.lights[0].emission.is_equal_approx(RefuelStage.RED)
		if r.wingman.connected:
			hose_gap = maxf(hose_gap,stage.baskets[1].global_position.distance_to(r.wingman.to_global(f.probe_m/mpu))*mpu)
		if f.phase==Phase.RECOVER and not saw_drop:
			saw_drop = true
			fuel_cut = p.fuel
			elapsed_at_cut = f.contact_s
			cut_at = f.elapsed
		if saw_drop and not f.coupled() and f.phase!=Phase.DEPART:
			correct = correct and is_equal_approx(f.contact_s,elapsed_at_cut) and p.fuel<=fuel_cut \
				and p.fuel>=fuel_cut-(f.elapsed-cut_at)*p.tuning.fuel_burn-.00001
		if f.phase==Phase.RECOVER and f.disconnects>breaks:
			breaks += 1
		Tutor.steer(r,true)
		await get_tree().physics_frame
		max_step = maxf(max_step,p.position.distance_to(last)*mpu)
		last = p.position
	check(paired and hose_gap<.02 and r.wingman.loaded,"ambas sondas en sus bocas, desviación máxima %.3f m" % hose_gap)
	print("Cortes ",breaks," · reserva al corte ",fuel_cut," · tiempo conectado ",elapsed_at_cut)
	check(saw_drop and correct and breaks==1 and fuel_cut>.5,"fuera de tolerancia se corta una vez y se conserva lo recibido")
	check(stopped and full and red and absf(f.contact_s-18.)<.02 and absf(f.delivered-f.profile.allotment)<.001,"reenganche, luz roja y tiempo neto de transferencia")
	check(f.phase==Phase.CLEAR and d.leg==Sortie.Leg.DESCENT and not p.precision_step.is_valid() and p.fuel>.90
		and max_step<1.65 and r.camera.refueling==null and p.jet.reset_count==initial_resets,
		"separación sin salto ni reinicio del mundo o de la reserva")
	check(r.merchant.position.distance_to(d.contact_position())*mpu<8. and d.route_offset.x>10000.,
		"el Formosa y el resto del recorrido se desplazan con el tiempo de cita")
	var old: WeakRef = weakref(stage)
	game.choose(&"retry")
	await get_tree().process_frame
	check(not old.get_ref() and game.run.director.refueling==null and not game.run.player.precision_step.is_valid(),"reintentar libera el cisterna y el estado")
	await _variant()
	game._dispose()
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+300
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	print("RefuelSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)

func _variant() -> void:
	var alt := TRUENO.duplicate() as MissionDef
	alt.refuel = TRUENO.refuel.duplicate() as RefuelProfile
	alt.refuel.height_m = 2650.
	alt.refuel.turbulence = .1
	alt.refuel.precontact_m = 25.
	alt.refuel.join_s = 8.
	alt.refuel.attempts = 1
	alt.refuel.assistance = .2
	alt.refuel.callsign = "ENSAYO"
	alt.refuel.registration = "TC-69"
	alt.refuel.target_fuel = 1.2
	check(not alt.refuel.valid(), "se rechaza una carga por encima de la capacidad del avión")
	alt.refuel.target_fuel = .96
	game._dispose()
	game.missions.append(alt)
	game.select_mission(game.missions.find(alt))
	game.settings.invert = true
	game.choose(&"launch")
	var r := game.run
	for i in 1170:
		await get_tree().physics_frame
	var f := r.director.refueling
	check(f and f.phase==Phase.APPROACH and r.hud.state.refuel_call=="ENSAYO" and absf(r.player.altitude_m()-2650.)<15.
		and TRUENO.refuel.height_m==3000. and TRUENO.refuel.attempts==0, "otro perfil con altura, indicativo y dificultad independientes")
	var markings := r.tanker.find_children("*","Label3D",false,false)
	check(markings.size() == 4 and markings[0].text == "TC-69" and TRUENO.refuel.registration == "TC-70",
		"otra matrícula en la misma escena sin modificar la de Trueno")
	_pad(-.9,-.9,.9)
	for i in 18:
		await get_tree().physics_frame
	check(r.hud.state.use_pad and r.player.intent.pitch>.5 and r.player.intent.roll<-.5 and r.player.throttle>.54,
		"stick invertido y gatillo derecho aplicados con eventos de mando")
	_pad(0.,0.,-1.)
	for i in 18:
		await get_tree().physics_frame
	check(r.player.throttle<.52 and r.player.intent.throttle<0.,"gatillo izquierdo reduce el gas")
	_pad(0.,0.,0.)
	for i in 2900:
		if not game.run:
			break
		await get_tree().physics_frame
	check(game.result.get("outcome")==&"cita" and game.result.get("refuel",{}).get("disconnects")==1,
		"con una sola oportunidad, errar la canasta interrumpe la salida")
	game._dispose()
	alt.refuel = null
	game.select_mission(game.missions.find(alt))
	game.choose(&"launch")
	for i in 120:
		await get_tree().physics_frame
	check(game.run.director.leg==Sortie.Leg.DESCENT and not game.run.tanker and not game.run.player.precision_step.is_valid(),
		"la misma campaña admite una salida sin cita")
