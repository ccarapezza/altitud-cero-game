class_name CampaignRun
extends Node3D
## Raíz de un intento. Al salir se liberan juntos los actores, sus señales y la radio.
signal finished(result: Dictionary)

var definition: MissionDef
var environment: SouthAtlantic
var player := Aircraft.new()
var controls := CampaignController.new()
var camera := FlightCamera.new()
var director: Sortie
var naval: NavalSortie
var approach_copy: Dictionary
var stage: NavalStage
var overlay: NavalPanel
var radio := FlightRadio.new()
var hud := Hud.new()
var sound := FlightAudio.new()
var wingman: Wingman
var formation: Array[Wingman] = []
var merchant: Node3D
var tanker: RefuelStage
var _meter: float
var _weather := 0.
var _ship: DamageableShip
var _failure: Dictionary
var _aftermath := 0.
var _cut := false
var _gun := AudioStreamPlayer.new()
var _release := AudioStreamPlayer.new()
var _follow: Projectile
var _order := PilotIntent.new()

func _init(naval_mission := false) -> void:
	director = NavalSortie.new() if naval_mission else Sortie.new()

func _ready() -> void:
	if definition.naval:
		naval = director as NavalSortie
		naval.restore_from = approach_copy
	var frame := definition.airframe
	_meter = 1.0 / frame.flight.meters_per_unit
	environment.showcase.hide()
	environment.coast.visible = not definition.refuel and not definition.free_flight
	environment.coast.position = Vector3.ZERO
	player.tuning = frame.flight
	if definition.fuel_multiplier != 1.:
		player.tuning = frame.flight.duplicate() as JetTuning
		player.tuning.fuel_burn *= definition.fuel_multiplier
	player.water = environment.water
	player.exterior = frame.exterior
	controls.tuning = player.tuning
	player.controller = controls
	player.add_child(controls)
	player.add_to_group(&"player")
	add_child(player)
	player.equip(definition.weapons())
	player.armament.launched.connect(_launch.bind(player,director.weapons))
	player.armament.fired.connect(director.weapons.fired)
	player.armament.fired.connect(_feedback)
	var altitude := definition.refuel.height_m if definition.refuel else definition.start_height
	var fuel := definition.refuel.initial_fuel if definition.refuel else frame.flight.fuel_start
	player.reset_state(Vector3.UP*altitude*_meter,Basis.IDENTITY,frame.flight.speed_start,frame.flight.throttle_cruise,fuel)
	camera.aircraft = player
	camera.tuning = player.tuning
	camera.close_chase = true
	camera.far = 5200
	add_child(camera)
	camera.make_current()
	director.definition = definition
	if definition.free_flight or naval:
		environment.water.material.set_shader_parameter(&"ship_position",Vector2(-8000,0))
		if naval:
			naval.wing = NavalWing.new()
			wingman = naval.wing
			formation.append(wingman)
			_set_formation()
			_release.stream = preload("res://assets/audio/suelta.wav")
	else:
		_set_contact()
	add_child(_gun)
	add_child(_release)
	controls.sortie = director
	director.player = player
	director.departed.connect(_depart)
	director.rendezvous.connect(_meet)
	director.finished.connect(_end)
	director.transmission.connect(radio.play)
	add_child(director)
	hud.aircraft = player
	hud.camera = camera
	hud.sortie = director
	add_child(hud)
	radio.bank = director.lines
	if definition.roster and player.jet_exterior:
		player.jet_exterior.assign(definition.roster.aircraft(0))
	hud.add_child(radio)
	radio.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(sound)
	var warmup := EffectWarmup.new()
	warmup.prepare(definition,frame.flight.meters_per_unit)
	add_child(warmup)
	if naval:
		stage = NavalStage.new()
		add_child(stage)
		stage.build(naval)
		overlay = NavalPanel.new()
		overlay.mission = naval
		overlay.instrument = naval.radar
		hud.add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hud.move_child(radio,-1)
	_process(0)

func _set_contact() -> void:
	wingman = Wingman.new()
	formation.append(wingman)
	merchant = definition.vessel.instantiate() as Node3D
	merchant.position = director.contact_position()
	merchant.rotation.y = -PI*.5
	merchant.scale = Vector3.ONE*_meter
	add_child(merchant)
	_ship = merchant as DamageableShip
	if _ship:
		_ship.struck.connect(_on_strike)
	_gun.stream = preload("res://assets/audio/canon.wav")
	_gun.volume_db = -11.
	_gun.max_polyphony = 2
	_release.stream = preload("res://assets/audio/suelta.wav")
	_release.volume_db = -5.
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	if definition.strike:
		while formation.size() < definition.strike.section_count-1:
			formation.append(Wingman.new())
	_set_formation()

func _set_formation() -> void:
	for i in formation.size():
		var partner := formation[i]
		partner.number = i+2
		partner.leader = player
		partner.sortie = director
		add_child(partner)
		if definition.roster and partner.jet_exterior:
			partner.jet_exterior.assign(definition.roster.aircraft(i+1))
		if i < 2:
			var record := director.wing_weapons if i == 0 else director.third_weapons
			partner.armament.launched.connect(_launch.bind(partner,record))
			partner.armament.fired.connect(record.fired)

func _meet(flight: RefuelFlight) -> void:
	player.armament.safe()
	for partner in formation:
		partner.armament.safe()
	for item in get_children():
		if item is Projectile:
			item.set_physics_process(false)
			item.queue_free()
	radio.clear()
	if stage:
		stage.lead.probe.show()
		stage.second.probe.show()
	tanker = flight.profile.tanker.instantiate() as RefuelStage
	tanker.flight = flight
	tanker.pilot = player
	tanker.wing = wingman
	tanker.camera = camera
	camera.refueling = flight
	add_child(tanker)
	if merchant:
		merchant.hide()

func _depart(offset: Vector2) -> void:
	camera.refueling = null
	if naval:
		stage.lead.probe.hide()
		stage.second.probe.hide()
		if is_instance_valid(tanker) and tanker.flight.phase != RefuelFlight.Phase.CLEAR:
			tanker.queue_free()
		return
	merchant.position = director.contact_position()
	merchant.reset_physics_interpolation()
	merchant.show()
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	environment.coast.position = (Vector3(offset.x,0.,offset.y)+Vector3.RIGHT*(definition.report_at-18100.))*_meter
	environment.coast.show()
	environment.coast.reset_physics_interpolation()

## La elipsis cambia el rumbo y la posición. Se conservan los mismos aviones,
## el combustible de la cita, el buque y las cargas que siguen en los soportes.
func turn_back() -> void:
	var route := definition.strike
	var pos := director.contact_position() + Vector3(route.second_run_m,route.regroup_height_m,0.)*_meter
	player.reset_state(pos,Basis(Vector3.UP,PI),player.speed,player.throttle,player.fuel)
	player.reset_physics_interpolation()
	for partner in formation:
		if partner.state != Wingman.State.WITHDRAW:
			partner.deploy()
	environment.spray.clear(pos)
	director.begin_second()

func pause_audio(paused: bool) -> void:
	sound.pause_streams(paused)
	if stage:
		stage.audio.stream_paused = paused
		stage.rumble.stream_paused = paused
		overlay.reset_input()
	player.armament.safe()
	for partner in formation:
		partner.armament.safe()
	_gun.stop()
	_release.stream_paused = paused
	if is_instance_valid(tanker):
		tanker.pause_audio(paused)

func apply_settings(settings: Dictionary) -> void:
	controls.assisted = settings.assist
	if naval:
		overlay.assist = settings.assist
		overlay.reduced = settings.reduced
		overlay._inverted = settings.invert
		stage.rumble.stream_paused = process_mode == PROCESS_MODE_DISABLED
	controls.inverted = settings.invert
	hud.state.inverted = settings.invert
	hud.state.large_panel = settings.large
	radio.configure(settings)
	camera.reduce_motion = settings.reduced
	if player.jet_exterior:
		player.jet_exterior.reduce_motion = settings.reduced
	for partner in formation:
		if partner.jet_exterior:
			partner.jet_exterior.reduce_motion = settings.reduced

func _process(delta: float) -> void:
	if _cut:
		environment.water.advance(delta,_weather)
		_float_merchant()
		return
	if naval:
		overlay.cockpit = camera.is_cockpit()
		_weather = naval.weather
		environment.squall(_weather)
	if merchant:
		_update_contact(delta)
	environment.track(player, delta)
	var rain := smoothstep(.45,.8,_weather)*.56 if naval else 0.
	camera.sea_spray(delta, environment.water.clock, maxf(environment.spindrift,rain))
	if merchant:
		_float_merchant()
	sound.mix_flight(player, camera, delta, environment.surface_rush, not radio.key.is_empty(), _weather)

func _update_contact(delta: float) -> void:
	# Al volver de una pausa o con audio muy atrasado, la pregunta tiene prioridad.
	if director.leg in [Sortie.Leg.CHOICE, Sortie.Leg.IDENTIFY] and not radio.key.is_empty():
		radio.clear()
	if director.leg == Sortie.Leg.RETURN and wingman.state == Wingman.State.FORMATION and wingman.position.distance_to(player.position) < 70.*_meter:
		director.on_station()
	var pose := player.view_transform()
	if definition.weapons_practice:
		camera.watch_store(controls.observing,_follow if is_instance_valid(_follow) else null,delta)
	camera.observation_target = merchant if controls.observing and director.can_look() else null
	# El chubasco oscurece la cubierta al llegar. La espera da tiempo a que pase.
	var front_m := pose.origin.x / _meter - director.route_offset.x - definition.report_at
	var weather := 0. if definition.weapons_practice else smoothstep(-2700.,-200.,front_m)
	if director.leg in [Sortie.Leg.REFUEL, Sortie.Leg.IDENTIFY, Sortie.Leg.RETURN, Sortie.Leg.WAIT, Sortie.Leg.EAST, Sortie.Leg.SECOND]:
		weather = 0.
	_weather = move_toward(_weather,weather,delta*.25)
	environment.squall(_weather)

func _float_merchant() -> void:
	var hull := Vector2(merchant.position.x, merchant.position.z) / _meter
	var water := environment.water
	merchant.position.y = water.height_m(hull, 2) * _meter * .63
	merchant.rotation.x = (water.height_m(hull + Vector2(9.,0.),3) - water.height_m(hull - Vector2(9.,0.),3)) * .025

func _physics_process(delta: float) -> void:
	if naval:
		overlay.poll(delta)
		return
	if definition.free_flight:
		return
	if definition.strike:
		merchant.position.z = director.contact_position().z
		environment.water.material.set_shader_parameter(&"ship_position",Vector2(merchant.position.x,merchant.position.z))
	if director.leg == Sortie.Leg.REFUEL:
		player.armament.step(delta,player.intent,player.transform,player.velocity,false)
		return
	# El parte se cierra al primer impacto. La ráfaga puede continuar hasta el corte.
	if not _failure.is_empty():
		_aftermath += delta
		if not _cut and (_aftermath >= .95 or _ship.destroyed or player.water_impact):
			_show_damage()
		if _ship.flooding >= 1. or (not _ship.destroyed and _aftermath > 4. and not _rounds_inbound()):
			_failure.sunk = _ship.destroyed
			_failure.weapons = director.weapons.snapshot()
			_failure.wing_weapons = director.wing_weapons.snapshot()
			process_mode = Node.PROCESS_MODE_DISABLED
			finished.emit(_failure)
			return
	if _cut or player.water_impact:
		return
	var order := player.intent
	var enabled := not player.is_gloc()
	if definition.strike:
		# Mientras la pasada esté cerrada, muestrear ambos botones para
		# impedir que mantener uno pulsado provoque una suelta al entrar.
		if director.leg in [Sortie.Leg.FIRST, Sortie.Leg.SECOND]:
			_order.release_bombs = director.leg == Sortie.Leg.FIRST and order.release_bombs
			_order.fire = director.leg == Sortie.Leg.SECOND and order.fire
			order = _order
		else:
			enabled = false
	player.armament.step(delta,order,player.transform,player.velocity,enabled)

func _feedback(kind: StringName, _count: int) -> void:
	if kind in [&"bomb",&"exocet"]:
		_release.play()
		if player.jet and kind==&"bomb":
			player.jet.alpha_rate += .041
	else:
		_gun.play()
	camera.weapon_pulse(kind)
	EventBus.weapon_fired.emit(kind)

func _launch(kind: StringName, pos: Vector3, velocity: Vector3, target: Node3D, damage: float,
		carrier: Node3D, record: WeaponRecord) -> void:
	var kit := definition.weapons()
	var shot := Projectile.new()
	shot.vessel = _ship
	shot.water = environment.water
	shot.setup(kind,pos,velocity,target,damage,null,kit.tuning)
	if kind == &"bomb":
		var lateral := (pos-carrier.position).dot(carrier.basis.z)/_meter
		shot.campaign_store(kit,1./_meter,clampf(lateral*12.,-4.2,4.2))
		if record == director.weapons and (not is_instance_valid(_follow) or absf(lateral)<.05):
			_follow = shot
	shot.contacted.connect(_contact.bind(record))
	add_child(shot)
	shot.reset_physics_interpolation()

func _contact(kind: StringName, ship: DamageableShip, point: Vector3, amount: float, record: WeaponRecord) -> void:
	var bomb := kind == &"bomb"
	var exploded := bomb and not definition.inert_bombs
	record.contact(kind,ship != null,exploded)
	var where := ship.model.to_global(point) if ship else point
	if ship:
		if definition.contact_rule in [MissionDef.ContactRule.FORBIDDEN,MissionDef.ContactRule.LIVE] and (not bomb or exploded):
			ship.apply_hit(point,amount)
		else:
			director.hit_merchant()
	WeaponImpact.show_at(self,where,_meter,ship != null,bomb,exploded)
	EventBus.impact.emit(where,exploded)

func _rounds_inbound() -> bool:
	var radius := _ship.profile.length_m*.6*_meter
	for shot in get_children():
		if shot is Projectile:
			if shot.kind == "bomb":
				return true
			var end: Vector3 = shot.position + shot.vel * shot.remaining_seconds()
			var closest := Geometry3D.get_closest_point_to_segment(merchant.position,shot.position,end)
			if closest.distance_to(merchant.position) <= radius:
				return true
	return false

func _on_strike(_zone: int, _point: Vector3) -> void:
	director.hit_merchant()

func _show_damage() -> void:
	_cut = true
	_release.stop()
	sound.stop()
	for actor: Node in [player,wingman,camera]:
		actor.process_mode = Node.PROCESS_MODE_DISABLED
	player.hide()
	wingman.hide()
	hud.hide()
	camera.hide()
	environment.spray.clear(merchant.position)
	var view := Camera3D.new()
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.fov = 46.
	add_child(view)
	view.position = merchant.position + Vector3(-139,48,58)*_meter
	view.look_at(merchant.position+Vector3.UP*8.*_meter)
	view.make_current()
	_gun.stream = preload("res://assets/audio/impacto.ogg")
	_gun.volume_db = -9.
	_gun.play()
	environment.water.center_on(view.position)
	environment.water.material.set_shader_parameter(&"ship_position",Vector2(-8000,0))

func _end(result: Dictionary) -> void:
	if result.outcome == &"fuego_amigo":
		_failure = result
		radio.clear()
		return
	process_mode = Node.PROCESS_MODE_DISABLED
	_gun.stop()
	_release.stop()
	sound.stop()
	if stage:
		stage.rumble.stop()
		stage.audio.stop()
	radio.voice.stop()
	if player.water_impact:
		hud.hide()
		for partner in formation:
			partner.hide()
		environment.begin_impact(player, camera)
		await environment.impact_finished
	finished.emit(result)
