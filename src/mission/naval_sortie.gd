class_name NavalSortie
extends Sortie
## Director de vuelo por tramos. Los resultados internos no se exponen
## al panel ni al parte hasta la detención del guía en la pista.
signal segment(sequence: FilmSequence)
signal sound_event(id: StringName)
signal separated(index: int)
var route: NavalRoute
var wing: NavalWing
var radar: SearchRadar
var strike := SectionStrike.new()
var checkpoint: Dictionary
var restore_from: Dictionary
var weather := 0.
var elapsed_story := 0.
var events := PackedStringArray()
var searched := false
var observed := false
var transit_left := 0.
var _travel_x := 0.
var last_dip := false
var leg_origin: Vector3
var _stability := 0.
var _m := 4.
var refuel_report: Dictionary
var hint := ""
var hint_time := 0.
var _touches := 0
const DYNAMICS := ["bank","bank_hold","roll_rate","alpha_rate","path","elevator","previous_alpha",
	"aileron","rudder","slip","slip_rate","previous_slip","steady_drift"]

func _ready() -> void:
	EventBus.player_down.connect(_finish)
	route = definition.naval
	radar = SearchRadar.new(route)
	radar.cue.connect(_reading)
	_m = player.tuning.meters_per_unit
	player.landing = LandingGear.new(route.field,definition.airframe.wheels_m)
	wing.runway = route.field
	if not restore_from.is_empty():
		_restore()
	elif definition.exercise == &"radar":
		_reset(Vector3(7000,90,0),Basis.IDENTITY,190.,.55,.61)
		player.landing.set_airborne()
		begin_search()
	else:
		_change(Leg.RUNWAY)
		_reset(Vector3(126.,route.field.elevation_m+player.landing.height(Basis.IDENTITY),0.),Basis.IDENTITY,0.,0.,definition.refuel.initial_fuel)
		player.aoa = 0.
		player.jet.previous_alpha = 0.
		player.orient = Basis.IDENTITY
		player._sync_node()
		wing.line_up()

func _reset(pos: Vector3, basis: Basis, speed: float, gas: float, fuel: float) -> void:
	player.reset_state(pos/_m,basis,speed/_m,gas,fuel)
	player.reset_physics_interpolation()
	wing.runway_run = false
	wing.gear_ratio = 0.
	wing.deploy()
	leg_origin = pos

func _change(next: Leg) -> void:
	super._change(next)
	_stability = 0.
	events.append(Leg.keys()[next])

func advise(value: String) -> void:
	hint = value
	hint_time = 3.

func command(action: StringName) -> void:
	var wheels := player.landing
	if leg == Leg.DONE:
		return
	if action == &"go_home" and leg in [Leg.CLIMB,Leg.DESCENT,Leg.SEARCH,Leg.REFUEL]:
		if strike.committed and strike.departures[0] < 0.:
			return
		if leg == Leg.REFUEL:
			refueling.release(player)
			_log_refuel()
		_homeward()
		return
	if leg in [Leg.RUNWAY,Leg.CLIMB,Leg.FINAL]:
		match action:
			&"gear":
				if wheels.ground:
					advise("Tren asegurado en tierra")
					return
				wheels.down = not wheels.down
			&"flaps_more": wheels.flap = mini(2,wheels.flap+1)
			&"flaps_less": wheels.flap = maxi(0,wheels.flap-1)
			_: return
		sound_event.emit(&"actuator")
	elif leg == Leg.SEARCH:
		if strike.committed:
			return
		match action:
			&"radar_emit":
				if not radar.emitting and not ready_to_scan():
					radar.message("Esperá al nuevo sector" if radar.missed_once and (not radar.signalled or transit_left>0.) else "Fuera de la zona de lectura")
				else:
					radar.command(action)
			&"section_call":
				if not radar.missed_once:
					radar.message("Primero completá una lectura")
				elif not radar.signalled and not low():
					radar.message("Primero volvé al rasante")
				elif not radar.signalled:
					radar.signalled = true
					wing.signalled = true
					transit_left = route.gap_m
					_travel_x = player.position.x*_m
					events.append("signal")
					sound_event.emit(&"signal")
					radar.message("Clic · clic    /    Señal al Dos")
			&"missile_order":
				if not player.is_gloc() and strike.order(elapsed,radar,wing.contact and wing.received):
					events.append("order")
					radar.emitting = false
					radar.message("Orden enviada",route.delay_s)
				elif not strike.committed:
					radar.message("Inhibido · designá un eco vigente")
			_: radar.command(action)

func _log_refuel() -> void:
	refuel_report = {"delivered":refueling.delivered,"disconnects":refueling.disconnects,
		"duration":refueling.elapsed,"contact":refueling.contact_s,"complete":refueling.phase==RefuelFlight.Phase.CLEAR}
	departed.emit(Vector2.ZERO)

func _rendezvous() -> void:
	_reset(Vector3(6600,definition.refuel.height_m,0),Basis.IDENTITY,188.,.5,player.fuel-route.outward_cost)
	elapsed_story = 1200.
	_begin_refuel()
	segment.emit(route.meeting)

func begin_search() -> void:
	searched = true
	_change(Leg.SEARCH)
	leg_origin = player.position*_m
	weather = route.weather*.64

func low() -> bool:
	return player.altitude_m()<=definition.observation_height

func in_band() -> bool:
	return player.altitude_m()>=route.search_band_m.x and player.altitude_m()<=route.search_band_m.y

func on_course() -> bool:
	return absf(player.bank_deg())<42. and player.velocity.x>0. and absf(player.velocity.z)<player.velocity.x*.6

func ready_to_scan() -> bool:
	return in_band() and on_course() and (not radar.missed_once or radar.signalled and transit_left<=0.)

func _reading(id: StringName) -> void:
	match id:
		&"empty": events.append("empty")
		&"contacts":
			observed = true
			events.append("contacts")
		&"mark": events.append("mark")
	sound_event.emit(id)

func _homeward() -> void:
	last_dip = observed and not low()
	radar.emitting = false
	radar.zoom = false
	_change(Leg.RETURN)
	returning.emit()
	leg_origin = player.position*_m

func _release(index: int) -> void:
	var inventory := player.armament if index==0 else wing.armament
	separated.emit(index)
	inventory.separate_missile()
	events.append("release_%d" % index)
	if index==0:
		player.jet.external_drag = inventory.profile.external_drag-inventory.profile.missile_drag
		player.jet.roll_rate += .11
		player.jet.alpha_rate += .023
		_homeward()

func _search(dt: float, p: Vector3) -> void:
	if transit_left>0.:
		# La distancia se acredita durante el rasante. Una excursión en
		# altura no borra el trabajo previo ni adelanta el siguiente sector.
		if low() and on_course():
			transit_left = maxf(0.,transit_left-maxf(0.,p.x-_travel_x))
			if transit_left<=0.:
				events.append("sector")
				sound_event.emit(&"sector")
		_travel_x = maxf(_travel_x,p.x)
	weather = route.weather*(.62+.38*smoothstep(0.,.9,sin(_since*.21)))
	wing.weather = weather
	wing.search_open = radar.signalled and transit_left<=0.
	radar.tick(dt,in_band() and on_course(),transit_left<=0.,clampf((p.z-leg_origin.z)/9000.,-.19,.19))
	if radar.exposure >= route.exposure_s or _since >= route.search_s:
		if not strike.committed:
			advise("Se cerró la búsqueda")
			_homeward()

func _physics_process(dt: float) -> void:
	if leg == Leg.DONE:
		return
	var gear := player.landing
	if gear.failure:
		_finish(gear.failure)
		return
	if gear.touches > _touches:
		_touches = gear.touches
		sound_event.emit(&"touch")
	elapsed += dt
	elapsed_story += dt
	_since += dt
	hint_time = maxf(0.,hint_time-dt)
	var p := player.position*_m
	var flat := player.orient.y.y > .9 and absf(player.velocity.y*_m)<9. and not player.is_stalled()
	var east := player.velocity.x>0. and absf(player.velocity.z)<player.velocity.x*.46
	var west := player.velocity.x<0. and absf(player.velocity.z)<-player.velocity.x*.65
	if leg == Leg.RETURN:
		weather = move_toward(weather,0.,dt*.085)
		wing.weather = weather
	if leg in [Leg.SEARCH,Leg.RETURN]:
		strike.tick(elapsed,route,wing.contact,wing.has_echo(),_release)
	if gear.ground and gear.airborne and player.speed*_m<1. and leg != Leg.RUNWAY:
		if leg != Leg.FINAL and definition.exercise != &"pista":
			_finish(&"regreso")
		else:
			_finish(&"completa")
		return
	match leg:
		Leg.RUNWAY:
			if not gear.ground:
				_change(Leg.CLIMB)
		Leg.CLIMB:
			if definition.exercise == &"pista":
				gear.assist_final = true
				if p.x>route.field.length_m+1200. and west:
					_change(Leg.FINAL)
					save_approach()
				return
			if p.y>=route.climb_m and gear.gear<.01 and gear.extension<.01 and east and flat:
				_stability += dt
				if _stability >= 2.:
					_rendezvous()
			else:
				_stability = 0.
		Leg.REFUEL:
			if refueling.phase in [RefuelFlight.Phase.CLEAR,RefuelFlight.Phase.FAILED]:
				refueling.release(player)
				_log_refuel()
				if refueling.phase == RefuelFlight.Phase.FAILED:
					_homeward()
				else:
					_change(Leg.DESCENT)
					leg_origin = p
					transmission.emit(&"update")
		Leg.DESCENT:
			distance_m = maxf(0.,route.ingress_m-(p.x-leg_origin.x))
			weather = route.weather*smoothstep(.1,.95,1.-distance_m/route.ingress_m)
			if distance_m<=0. and p.y < definition.observation_height and east and flat:
				_stability += dt
				if _stability>=2.:
					player.fuel = maxf(0.,player.fuel-route.crossing_cost)
					elapsed_story = 4500.
					begin_search()
					segment.emit(route.passage)
			else:
				_stability = 0.
		Leg.SEARCH:
			_search(dt,p)
		Leg.RETURN:
			distance_m = maxf(0.,route.return_m-(leg_origin.x-p.x))
			if last_dip and low():
				last_dip = false
				events.append("rasante")
			if not last_dip and flat and west and (not strike.committed or strike.resolved):
				_stability += dt
				if _stability >= 2. and distance_m<=0.:
					begin_final()
					segment.emit(route.approach)
			else:
				_stability = 0.
		Leg.FINAL:
			distance_m = p.x-route.field.length_m
			if not gear.ground and distance_m < -route.field.length_m and west and events[-1]!="go_around":
				events.append("go_around")
				advise("Frustrada · ganá altura y volvé al circuito")
	if elapsed>definition.timeout_s and leg!=Leg.FINAL:
		_finish(&"rumbo")

func begin_final() -> void:
	_change(Leg.FINAL)
	weather = 0.
	player.landing.set_airborne()
	player.landing.assist_final = true
	var f := route.field
	var h := f.elevation_m+route.final_m*.049
	_reset(Vector3(f.length_m+route.final_m,h,0.),Basis(Vector3.UP,PI),116.,.22,maxf(0.,player.fuel-route.inward_cost))
	elapsed_story = 8640.
	wing.orbit = 0.
	if wing.separated:
		wing.position = Vector3(f.length_m*.5+1300.,332.,1900.)/_m
		wing.reset_physics_interpolation()
	save_approach()

func save_approach() -> void:
	if not checkpoint.is_empty():
		return
	var gear := player.landing
	var rates := {}
	for key in DYNAMICS:
		rates[key] = player.jet.get(key)
	checkpoint = {"rates":rates,"position":player.position,"orient":player.orient,"velocity":player.velocity,
		"throttle":player.throttle,"fuel":player.fuel,"aoa":player.aoa,"spool":player.jet.spool,
		"gear":gear.gear,"down":gear.down,"flap":gear.flap,"extension":gear.extension,
		"stores":[player.armament.missiles,wing.armament.missiles],"strike":strike.snapshot(),
		"wing":wing.transform,"speed":wing.speed_mps,"heading":wing.heading,"orbit":wing.orbit,
		"climb":wing.climb_mps,"wing_bank":wing.bank,"turn":wing._turn_rate,"state":wing.state,
		"signalled":wing.signalled,"signal_s":wing.signal_s,"scan":wing.scan_s,"course":wing._course,
		"loaded":wing.loaded,"separated":wing.separated,"received":wing.received,"contact":wing.contact,
		"time":elapsed,"clock":elapsed_story,"weather":weather,"events":events.duplicate(),
		"searched":searched,"observed":observed,"refuel":refuel_report.duplicate(),"drag":player.jet.external_drag}

func _restore() -> void:
	checkpoint = restore_from.duplicate(true)
	var data := checkpoint
	_change(Leg.FINAL)
	player.reset_state(data.position,data.orient,data.velocity.length(),data.throttle,data.fuel)
	player.orient = data.orient
	player.velocity = data.velocity
	player.aoa = data.aoa
	player.jet.spool = data.spool
	for key in DYNAMICS:
		player.jet.set(key,data.rates[key])
	player.jet.external_drag = data.drag
	player._sync_node()
	player.reset_physics_interpolation()
	player.landing.set_airborne()
	player.landing.assist_final = true
	for key in ["gear","down","flap","extension"]:
		player.landing.set(key,data[key])
	player.armament.rearm(data.stores[0])
	wing.armament.rearm(data.stores[1])
	weapons.missiles = definition.weapons().missiles-data.stores[0]
	wing_weapons.missiles = definition.weapons().missiles-data.stores[1]
	strike.restore(data.strike)
	wing.transform = data.wing
	wing.reset_physics_interpolation()
	wing.gear_ratio = 0.
	wing.speed_mps = data.speed
	wing.climb_mps = data.climb
	wing.bank = data.wing_bank
	wing._turn_rate = data.turn
	wing.scan_s = data.scan
	wing._course = data.course
	for key in ["heading","orbit","state","signalled","signal_s","loaded","separated","received","contact"]:
		wing.set(key,data[key])
	elapsed = data.time
	elapsed_story = data.clock
	weather = data.weather
	wing.weather = weather
	searched = data.searched
	observed = data.observed
	events = data.events.duplicate()
	refuel_report = data.refuel.duplicate()

func _finish(reason: StringName) -> void:
	if leg==Leg.DONE:
		return
	var arrived := reason in [&"completa",&"regreso"]
	var result := {"outcome":reason,"mission":definition.id,"seconds":elapsed,"reserve":player.fuel_pct(),
		"can_retry":not arrived and not checkpoint.is_empty(),"arrived":arrived}
	if arrived:
		result["impact"] = strike.impact
		result["stores"] = [player.armament.missiles,wing.armament.missiles]
		result["report"] = &"launch" if weapons.missiles else &"lost" if observed else &"empty" if searched else &"early"
		result["refuel"] = refuel_report.duplicate()
		result["section"] = strike.snapshot()
	_change(Leg.DONE)
	finished.emit(result)
