class_name Hud
extends CanvasLayer
## ROOT del HUD y ÚNICO punto de contacto con el juego.
##
## Responsabilidad única: leer Aircraft/CombatSystem/Camera y volcarlo en `state` (HudState),
## una vez por frame. Después compone los widgets, que leen SOLO `state`.
##
## Para un dev de HUD: **no toques este archivo salvo para agregar un dato nuevo al state.**
## El look & feel vive en los widgets (`flight_readout`, `radar_scope`, `weapon_panel`, …).

# --- Dependencias del juego (las inyecta sandbox.gd) ---
var aircraft: Aircraft
var camera: FlightCamera
var combat: CombatSystem
var mission: MissionDirector          ## opcional: sin misión, la guía no se dibuja
var sortie: Sortie
var training := false
var instruments_only := false

# --- La costura ---
var state := HudState.new()

# --- Widgets ---
var _readout: FlightReadout
var _overlay: GOverlay
var _adi: ArtificialHorizon
var _alt: Altimeter
var _radar: RadarScope
var _weapons: WeaponPanel
var _brackets: LockBracket
var _overdrive: OverdriveBar
var _glass: CockpitGlass
var _frame: CockpitFrame
var _act_banner: ActBanner
var _objective: ObjectivePanel
var _help: HelpCard


func _on_device_changed() -> void:
	state.use_pad = Bindings.use_pad


func _ready() -> void:
	Bindings.changed.connect(_on_device_changed)
	_on_device_changed()
	# El acto de misión llega por EventBus (el MissionDirector lo emite); lo guardo en el state.
	EventBus.act_changed.connect(func(a: StringName): state.act = a)

	# Overlay de pantalla (velo de G + flash de daño). Va al fondo, debajo de todo.
	_overlay = GOverlay.new()
	_overlay.state = state
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_overlay)

	if not sortie and not instruments_only:
		# CABINA · glass del HUD de combate (solo en vista interna). Va sobre el mundo, bajo el marco.
		_glass = CockpitGlass.new()
		_glass.state = state
		_glass.set_anchors_preset(Control.PRESET_FULL_RECT)
		_glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_glass)

		# Brackets de lock (dibujan sobre el mundo, así que van temprano en el orden).
		_brackets = LockBracket.new()
		_brackets.state = state
		_brackets.set_anchors_preset(Control.PRESET_FULL_RECT)
		_brackets.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_brackets)

	# CABINA · marco del canopy + panel. Va DESPUÉS del glass (lo recorta en los bordes) y ANTES de
	# los relojes, para que queden "montados" sobre el panel.
	_frame = CockpitFrame.new()
	_frame.state = state
	_frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_frame)

	if sortie or training:
		var instruments := FlightPanel.new()
		instruments.instruments_only = instruments_only
		instruments.training = training
		instruments.state = state
		instruments.set_anchors_preset(Control.PRESET_FULL_RECT)
		instruments.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(instruments)
		if sortie or instruments_only:
			return
	else:
		# Readout de texto + avisos (arriba a la izquierda).
		_readout = FlightReadout.new()
		_readout.state = state
		_readout.set_anchors_preset(Control.PRESET_FULL_RECT)
		_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_readout)

		# Instrumentos redondos, abajo.
		_adi = ArtificialHorizon.new()
		_adi.state = state
		_place(_adi, 0.5, 1.0, -110, 110, -250, -30)

		_alt = Altimeter.new()
		_alt.state = state
		_place(_alt, 1.0, 1.0, -210, -30, -210, -30)

	# Radar-scope (abajo izquierda) + panel de armas (abajo derecha, sobre el altímetro).
	_radar = RadarScope.new()
	_radar.state = state
	_place(_radar, 0.0, 1.0, 30, 230, -230, -30)

	if not training:
		_weapons = WeaponPanel.new()
		_weapons.state = state
		_place(_weapons, 1.0, 1.0, -260, -30, -300, -220)

	# Barra del Wave Skimmer Overdrive: centrada abajo, sobre el ADI.
	_overdrive = OverdriveBar.new()
	_overdrive.state = state
	_place(_overdrive, 0.5, 1.0, -150, 150, -300, -262)

	# Banner de acto de misión (full-rect, dibuja centrado).
	_act_banner = ActBanner.new()
	_act_banner.state = state
	_act_banner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_act_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_act_banner)

	# Guía de misión: qué hay que hacer ahora + rombo sobre el blanco + avisos grandes.
	_objective = ObjectivePanel.new()
	_objective.training = training
	_objective.state = state
	_objective.set_anchors_preset(Control.PRESET_FULL_RECT)
	_objective.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_objective)

	# Tarjeta de ayuda. Arriba de todo.
	_help = HelpCard.new()
	_help.state = state
	_help.training = training
	_help.set_anchors_preset(Control.PRESET_FULL_RECT)
	_help.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_help)


func _unhandled_input(event: InputEvent) -> void:
	if not sortie and event.is_action_pressed(&"toggle_help"):
		if instruments_only:
			visible = not visible
		else:
			state.help_open = not state.help_open


## Ancla y ubica un widget (helper para no repetir 6 líneas por instrumento).
func _place(w: Control, ax: float, ay: float, l: float, r: float, t: float, b: float) -> void:
	w.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w.anchor_left = ax
	w.anchor_right = ax
	w.anchor_top = ay
	w.anchor_bottom = ay
	w.offset_left = l
	w.offset_right = r
	w.offset_top = t
	w.offset_bottom = b
	add_child(w)


func _process(_delta: float) -> void:
	if aircraft == null:
		return
	_sample()


## ÚNICO lugar que lee el juego. Vuelca todo en `state`.
func _sample() -> void:
	var s := state
	# Vuelo
	s.alt_m = aircraft.altitude_m()
	s.assisted = aircraft.intent.assisted
	s.vertical_mps = aircraft.velocity.y * aircraft.tuning.meters_per_unit
	s.speed_kmh = aircraft.speed_kmh()
	s.speed_kn = aircraft.speed_kn()
	s.throttle_pct = aircraft.throttle_pct()
	s.engine_pct = aircraft.jet.spool * 100. if aircraft.jet else s.throttle_pct
	s.fuel_pct = aircraft.fuel_pct()
	s.aoa_deg = aircraft.aoa_deg()
	s.g_load = aircraft.g_load()
	s.pitch_deg = aircraft.pitch_deg()
	s.bank_deg = aircraft.bank_deg()
	s.bank = aircraft.bank_amount()
	# La bolita cae hacia afuera, al lado contrario del morro. Se centra pisándola.
	s.slip = clampf(-aircraft.jet.slip / .12,-1.,1.) if aircraft.jet else 0.
	var fwd := aircraft.forward()
	s.heading_rad = atan2(fwd.x, -fwd.z)      # 0 = norte (-Z), horario

	# Piloto / daño
	s.blackout = aircraft.blackout_amount()
	s.redout = aircraft.redout_amount()
	s.hit_flash = clampf(aircraft.hit_flash() / 0.3, 0.0, 1.0)
	s.buffet = aircraft.buffet_amount()

	# Estado de combate del avión
	s.signature = aircraft.signature()
	s.skim_charge = aircraft.skim_charge()
	s.overdrive = aircraft.is_overdrive()
	s.emcon = aircraft.is_emcon()
	s.hp = aircraft.hp
	s.max_hp = aircraft.max_hp
	s.bombs = aircraft.bombs_remaining()

	# Avisos
	s.is_gloc = aircraft.is_gloc()
	s.stall_warning = aircraft.stall_warning()
	s.is_stalled = aircraft.is_stalled()
	s.is_spinning = aircraft.is_spinning()
	s.is_overspeed = aircraft.is_overspeed()
	s.at_g_limit = aircraft.at_g_limit()
	s.is_flameout = aircraft.is_flameout()
	s.is_fuel_low = aircraft.is_fuel_low()

	s.cam_name = camera.mode_name() if camera else "—"

	# Cabina: proyecto acá los símbolos del HUD de combate (vector velocidad + boresight) para que
	# `cockpit_glass` sea 2D puro y no conozca la cámara.
	s.in_cockpit = camera.is_cockpit() and not camera.following if camera else false
	if sortie:
		s.sortie_leg = sortie.leg
		s.naval = sortie.definition.naval!=null
		s.aircraft_id = sortie.definition.airframe.id
		if sortie.definition.free_flight:
			s.mission_time_s = sortie.elapsed
			return
		s.strike = sortie.definition.strike != null
		s.tanker_ahead = sortie.definition.refuel != null and sortie.leg==Sortie.Leg.INBOUND
		if sortie.leg == Sortie.Leg.REFUEL:
			var f := sortie.refueling
			s.refuel_phase = f.phase
			s.refuel_error = f.error_m
			s.refuel_fraction = f.progress()
			s.closure_mps = f.relative_mps.x
			s.refuel_call = f.profile.callsign
			s.basket_radius = f.profile.capture_m
		s.lesson = sortie.lesson
		s.lesson_progress = sortie.lesson_progress
		s.banked = sortie.banked
		s.sight = sortie.sight
		s.observing = camera.observation_target != null
		s.boresight_on_screen = false
		var kit := aircraft.armament.profile
		s.gun_rounds = aircraft.armament.rounds
		s.store_capacity = kit.stations_m.size() if kit else 0
		s.store_label = kit.store_label if kit else ""
		s.watching_load = camera.following
		s.practice_left = maxf(0.,sortie.definition.timeout_s-sortie.elapsed)
		var cannon := sortie.leg == Sortie.Leg.SECOND if s.strike else sortie.leg != Sortie.Leg.REFUEL
		if kit and s.gun_rounds != 0 and cannon and not camera.following:
			var pose := aircraft.view_transform()
			var distance := pose.origin.distance_to(sortie.contact_position())
			var aim := pose.origin + pose.basis.x.normalized() * maxf(10.,distance)
			s.boresight_on_screen = distance <= kit.tuning.cannon_speed * kit.tuning.proj_life and not camera.is_position_behind(aim)
			if s.boresight_on_screen:
				s.boresight_screen = camera.unproject_position(aim)
		s.can_look = sortie.can_look()
		s.can_identify = sortie.can_identify()
		s.mission_time_s = sortie.elapsed
		s.target_dist_m = maxf(.0,sortie.definition.descent_at-aircraft.position.x*aircraft.tuning.meters_per_unit) if s.tanker_ahead else sortie.distance_m
		s.target_bearing_deg = sortie.deviation_deg
		s.observe_ft = floori(sortie.definition.observation_height / .3048)
		s.home_ft = ceili(sortie.definition.return_height / .3048)
		if aircraft.jet and s.assisted:
			var target := sortie.definition.observation_height * .75
			s.release_pitch = s.vertical_mps < -3.0 and ((aircraft.intent.pitch >= 0.0 and not sortie.refueling)
				or s.alt_m <= target + aircraft.jet.pullout_margin_m(aircraft, .79 if sortie.refueling else .48))
		else:
			s.release_pitch = false
		return
	s.fpm_on_screen = false
	s.boresight_on_screen = false
	if camera != null and s.in_cockpit:
		var far := 400.0
		# Pose INTERPOLADA, la misma que usa la cámara: con la del último tick los símbolos temblarían
		# contra el vidrio cuando el refresco de pantalla no coincide con el tick de simulación.
		var view: Transform3D = aircraft.view_transform()
		if aircraft.velocity.length() > 1.0:
			var vel_local: Vector3 = aircraft.orient.inverse() * aircraft.velocity.normalized()
			var vp: Vector3 = view.origin + (view.basis * vel_local) * far
			s.fpm_on_screen = not camera.is_position_behind(vp)
			if s.fpm_on_screen:
				s.fpm_screen = camera.unproject_position(vp)
		var bp: Vector3 = view.origin + view.basis.x.normalized() * far
		s.boresight_on_screen = not camera.is_position_behind(bp)
		if s.boresight_on_screen:
			s.boresight_screen = camera.unproject_position(bp)

	_sample_combat(s)
	_sample_mission(s)


## Misión: estado, guía y el buque de referencia ya proyectado a pantalla (el widget es 2D puro).
func _sample_mission(s: HudState) -> void:
	s.mission_on = mission != null and is_instance_valid(mission)
	s.target_valid = false
	s.target_on_screen = false
	if not s.mission_on:
		return
	s.mission_complete = mission.is_complete()
	s.mission_cue = mission.cue()
	s.mission_notice = mission.notice()
	s.mission_notice_left = mission.notice_left()
	s.mission_time_s = mission.elapsed()
	s.ships_alive = mission.ships_alive()
	s.ships_total = mission.ships_total()
	var ship := mission.target()
	if ship == null:
		return
	s.target_valid = true
	s.target_dist_m = mission.target_distance() * aircraft.tuning.meters_per_unit
	s.target_bearing_deg = rad_to_deg(mission.target_bearing())
	if camera != null:
		var wp: Vector3 = ship.position + Vector3(0, 6, 0)
		s.target_on_screen = not camera.is_position_behind(wp)
		if s.target_on_screen:
			s.target_screen = camera.unproject_position(wp)


func _sample_combat(s: HudState) -> void:
	s.contacts.clear()
	s.lock_valid = false
	s.lock_on_screen = false
	if combat == null:
		s.exocets = 0
		return
	s.exocets = combat.exocet_stock

	var m_per_u: float = aircraft.tuning.meters_per_unit
	var p := aircraft.position
	# Marco del radar: +Y adelante, +X derecha (para que el widget no sepa nada del mundo).
	var f2 := Vector2(aircraft.forward().x, aircraft.forward().z)
	if f2.length() < 0.001:
		f2 = Vector2(1, 0)
	f2 = f2.normalized()
	var rgt := aircraft.orient.z.normalized()
	var r2 := Vector2(rgt.x, rgt.z)
	r2 = r2.normalized() if r2.length() > 0.001 else Vector2(f2.y, -f2.x)

	var locked: Node3D = combat.locked_ship
	var lock_ok: bool = locked != null and is_instance_valid(locked) and locked.is_alive()

	for ship in get_tree().get_nodes_in_group("enemy_ships"):
		if not ship.is_alive():
			continue
		var rel := Vector2(ship.position.x - p.x, ship.position.z - p.z)
		s.contacts.append({
			"pos": Vector2(rel.dot(r2), rel.dot(f2)),   # x = derecha, y = adelante (unidades de mundo)
			"locked": ship == locked,
		})

	if lock_ok:
		s.lock_valid = true
		s.lock_dist_m = p.distance_to(locked.position) * m_per_u
		# Proyecto el blanco a PANTALLA acá → el widget de brackets es 2D puro (no conoce la cámara).
		if camera != null:
			var wp: Vector3 = locked.position + Vector3(0, 6, 0)
			s.lock_on_screen = not camera.is_position_behind(wp)
			if s.lock_on_screen:
				s.lock_screen = camera.unproject_position(wp)
