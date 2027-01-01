class_name Wingman
extends Node3D
## Numeral de campaña. Navega con sus propios límites de
## velocidad, viraje y trepada. Los cálculos de separación se hacen en metros.
## El nodo interpola la pose entre ticks. La malla hija aporta la escala.

enum State { FORMATION, BREAK_AWAY, COVER, REJOIN, AVOID, TANKER, WITHDRAW }

const SLOT := Vector3(47.0, -1.6, -20.0)
const WATCH := Vector3(69.0, 9.0, -33.0)
const MIN_HEIGHT := 32.0
const MIN_GAP := 19.0

var leader: Aircraft
var sortie: Sortie
var number := 2
var state := State.FORMATION
var speed_mps := 180.0
var climb_mps := 0.0
var heading := 0.0
var bank := 0.0
var armament := Armament.new()
## La orden de combate del numeral es independiente de la del guía.
var weapon_intent := PilotIntent.new()
var jet_exterior: JetExterior
var _surfaces := Vector3.ZERO
var _scale_m := 4.0
var _state_time := 0.0
var _steady := 0.0
var _exit_heading := 0.0
var _exit_height := 0.0
var _side := -1.0
var _holding := false
var _course := 0.0
var _turn_rate := 0.0
var _cover := false
var connected := false
var loaded := false
var _join_offset: Vector3
var _join_velocity: Vector3
var _join_basis: Basis

func _ready() -> void:
	process_physics_priority = -50 # después del piloto, antes de evaluar la misión
	_scale_m = leader.tuning.meters_per_unit
	var shell := leader.exterior.instantiate() as Node3D
	jet_exterior = shell as JetExterior
	shell.scale = Vector3.ONE / _scale_m
	add_child(shell)
	if jet_exterior:
		jet_exterior.set_numeral()
	if sortie and sortie.definition and sortie.definition.weapons():
		armament.equip(sortie.definition.weapons(),shell,_scale_m)
	deploy()

func _station() -> Vector3:
	if number == 4:
		return Vector3(92.,7.,62.)
	if number == 3:
		return Vector3(65.,4.,29.) if not _cover else Vector3(90.,13.,41.)
	return WATCH if _cover else SLOT

func deploy() -> void:
	var v := leader.velocity
	_course = atan2(v.z, v.x)
	heading = _course
	speed_mps = leader.speed * _scale_m - 3.0
	climb_mps = 0.0
	_turn_rate = 0.0
	bank = 0.0
	_state_time = 0.0
	_steady = 0.0
	_cover = false
	_holding = false
	state = State.FORMATION
	if jet_exterior:
		jet_exterior.power = .5
	var offset := Vector3(53.,-3.,-24.) if number == 2 else _station()
	position = leader.position + _axes(_course) * offset / _scale_m
	position.y = maxf(position.y, MIN_HEIGHT / _scale_m)
	_orient()
	reset_physics_interpolation()

func _axes(angle: float) -> Basis:
	return Basis(Vector3.UP, -angle)

func _velocity() -> Vector3:
	var horizontal := sqrt(maxf(0.0, speed_mps * speed_mps - climb_mps * climb_mps))
	return Vector3(cos(heading) * horizontal, climb_mps, sin(heading) * horizontal)

func _change(next: State, relative: Vector3) -> void:
	if state == next:
		return
	state = next
	_state_time = 0.0
	_holding = false
	if next == State.BREAK_AWAY or next == State.AVOID:
		# Conservar el rumbo de salida aunque el líder invierta el suyo.
		_side = 1.0 if relative.dot(_axes(heading).z) > 0.0 else -1.0
		var urgent := next == State.AVOID
		_exit_heading = heading + _side * deg_to_rad(31.0 if urgent else 10.0)
		_exit_height = maxf(position.y * _scale_m + (55.0 if urgent else 24.0), 90.0)

func _port_hose(flight: RefuelFlight, dt: float) -> void:
	# El numeral carga por babor con su propio turno. Aunque el guía tenga
	# que reenganchar, Dos termina su carga y espera a distancia de seguridad.
	var t := flight.elapsed
	var profile := flight.profile
	var carrier := flight.tanker_m()
	var approach := profile.join_s + maxf(6.,profile.precontact_m / 2.3 + 1.)
	if state != State.TANKER:
		_change(State.TANKER,position-leader.position)
		_join_velocity = _velocity()-Vector3.RIGHT*profile.speed_mps
		_join_offset = position*_scale_m-carrier+_join_velocity*dt
		_join_basis = basis
	var side := -1.
	var neutral := profile.socket_m+profile.trail_m
	neutral.z = -neutral.z
	var trim := Basis(Vector3.BACK,.019)
	var station := neutral-trim*flight.probe_m
	var ready := station+Vector3(-profile.precontact_m*.71,-1.5,-1.)
	var offset: Vector3
	var previous := position
	var exit := t-approach-profile.transfer_s
	connected = t >= approach and exit < 0.
	loaded = exit >= 0.
	if t < profile.join_s:
		var u := t/profile.join_s
		offset = _join_offset.lerp(ready,smoothstep(0.,1.,u))+_join_velocity*(profile.join_s*u*(1.-u)*(1.-u))
		basis = _join_basis.slerp(trim,smoothstep(0.,1.,u))
	else:
		var sway := flight.free_basket(side)-carrier-neutral
		var reach := smoothstep(profile.join_s,approach,t)
		var back := smoothstep(0.,10.,exit)
		var tip := station+sway*.74+Vector3.RIGHT*smoothstep(0.,2.,t-approach)
		offset = ready.lerp(tip,reach).lerp(station+Vector3(-12.,-3.,-13.),back)
		basis = trim*Basis(Vector3.RIGHT,.022*sin(t*.85)+.085*sin(back*TAU))
	position = (carrier+offset)/_scale_m
	var velocity := (position-previous)*(_scale_m/dt)
	speed_mps = velocity.length()
	heading = atan2(velocity.z,velocity.x)
	climb_mps = velocity.y
	_turn_rate = 0.
	if jet_exterior:
		jet_exterior.power = .34+.02*sin(t)
		_deflect(Vector3.ZERO,dt)

func _withdraw(dt: float) -> void:
	if state != State.WITHDRAW:
		_exit_height = position.y*_scale_m+110.
	_change(State.WITHDRAW,position-leader.position)
	_state_time += dt
	_steer(PI,176.,_exit_height,0.,dt)
	if _state_time > 16. or sortie.leg == Sortie.Leg.REFUEL:
		hide()
		set_physics_process(false)

func _hold_clear(flight: RefuelFlight, dt: float) -> void:
	# Tres espera por fuera de la manguera de estribor. Sólo se recrea el
	# turno de carga de la primera pareja.
	if state != State.TANKER:
		_change(State.TANKER,position-leader.position)
		_join_offset = position*_scale_m-flight.tanker_m()
		_join_basis = basis
	var u := smoothstep(0.,flight.profile.join_s,flight.elapsed)
	var station := Vector3(-66.,-6.+sin(flight.elapsed*.67),75.)
	position = (flight.tanker_m()+_join_offset.lerp(station,u))/_scale_m
	basis = _join_basis.slerp(Basis.IDENTITY,u)
	speed_mps = flight.profile.speed_mps
	climb_mps = 0.
	heading = 0.
	_turn_rate = 0.
	bank = 0.
	if jet_exterior:
		_deflect(Vector3.ZERO,dt)

func _physics_process(dt: float) -> void:
	if number == 4 and sortie.fourth_returned:
		_withdraw(dt)
		return
	if armament.profile:
		var enabled := sortie.leg not in [Sortie.Leg.REFUEL,Sortie.Leg.DONE]
		if sortie.definition.strike:
			# Una única pasada, con separación entre aviones y sin copiar
			# la entrada del jugador ni corregir la trayectoria de las bombas.
			var ahead := (sortie.contact_position()-position)*_scale_m
			weapon_intent.release_bombs = number < 4 and sortie.leg in [Sortie.Leg.FIRST,Sortie.Leg.EAST] \
				and ahead.x > 0. and ahead.x < 310. and absf(ahead.z) < 350. and cos(heading) > .8
		armament.step(dt,weapon_intent,transform,_velocity()/_scale_m,enabled)
	if sortie.leg == Sortie.Leg.DONE:
		return
	if sortie.leg == Sortie.Leg.REFUEL:
		if number == 2:
			_port_hose(sortie.refueling,dt)
		else:
			_hold_clear(sortie.refueling,dt)
		return
	if state == State.TANKER:
		connected = false
		_change(State.REJOIN,position-leader.position)
	_state_time += dt
	var rel := (position - leader.position) * _scale_m
	var v := leader.velocity * _scale_m
	var horizontal := Vector2(v.x, v.z).length()
	var descending := _descending() and v.y < -5. and v.y > -135. and leader.orient.y.y > .54
	var hard := leader.orient.y.y < .48 or leader.is_stalled() or (not descending and (absf(v.y) > 64. or absf(leader.g_load()) > 5.))
	_steady = 0.0 if hard else _steady + dt
	if not hard and horizontal > 1.0:
		_course = atan2(v.z, v.x)

	# Distancia al punto de máxima aproximación durante el próximo segundo.
	var dv := _velocity() - v
	var when := clampf(-rel.dot(dv) / maxf(.01, dv.length_squared()), 0.0, 1.0)
	var danger := (rel + dv * when).length() < MIN_GAP
	_cover = leader.altitude_m() < (85.0 if _cover else 65.0) or sortie.leg in [
		Sortie.Leg.CALL, Sortie.Leg.CHOICE, Sortie.Leg.WAIT, Sortie.Leg.IDENTIFY]
	var slot := _station()
	if sortie.leg in [Sortie.Leg.FIRST, Sortie.Leg.EAST]:
		slot.x = -116. if number == 2 else -263.
	var station := _axes(_course) * slot
	var error := station - rel

	if danger:
		_change(State.AVOID, rel)
	elif state == State.AVOID and _state_time < 1.3:
		pass
	elif hard:
		_change(State.BREAK_AWAY, rel)
	elif state == State.BREAK_AWAY and _steady < .85:
		pass
	elif state in [State.BREAK_AWAY, State.AVOID] or error.length() > 85.0:
		_change(State.REJOIN, rel)
	elif state != State.REJOIN or error.length() < 16.0:
		_change(State.COVER if _cover else State.FORMATION, rel)

	var course := _course
	var height := maxf(MIN_HEIGHT, leader.altitude_m() + station.y)
	var speed := horizontal
	var vertical := 0.0
	match state:
		State.AVOID, State.BREAK_AWAY:
			course = _exit_heading
			height = _exit_height
			# Si el líder prolonga la maniobra, esperar en viraje en lugar
			# de seguir de largo. Un tonel corto no requiere esta espera.
			if state == State.BREAK_AWAY and _state_time > 1.4 and rel.y < -100.0 and v.dot(_axes(_course).x) < 100.0:
				_holding = true
			if _holding:
				course = heading + _side
			# Abrir espacio y dejar que el líder salga de su maniobra.
			speed = 190.0 if state == State.AVOID else 132.0
		_:
			# Interceptar la estación con velocidad de cierre limitada.
			# Si nos adelantamos, dejar pasar al líder sin dar media vuelta.
			var axes := _axes(_course)
			var cross_track := error.dot(axes.z)
			var along := error.dot(axes.x)
			var gain := .55 if state == State.REJOIN else .78
			var forward := horizontal + clampf(along * gain, -65.0, 85.0)
			course += atan2(clampf(cross_track * gain, -130.0, 130.0), maxf(90.0, forward))
			# Anticipar la trepada evita quedar siempre por debajo durante
			# un ascenso sostenido. Conservar también la velocidad horizontal.
			vertical = v.y if height > MIN_HEIGHT else 0.0
			speed = Vector2(maxf(0.0,forward),climb_mps).length()
	_steer(course, speed, height, vertical, dt)

func _descending() -> bool:
	return sortie.refueling != null and sortie.leg == Sortie.Leg.DESCENT and leader.altitude_m() > 95.

func _steer(course: float, speed: float, height: float, vertical: float, dt: float) -> void:
	var avoiding := state == State.AVOID
	speed_mps = move_toward(speed_mps, clampf(speed, 105.0, 285.0), dt * 23.0)
	var error := angle_difference(heading, course)
	var limit := .60 if avoiding or state == State.BREAK_AWAY else .40
	_turn_rate = move_toward(_turn_rate, clampf(error * 1.85, -limit, limit), dt * .85)
	heading = wrapf(heading + _turn_rate * dt, -PI, PI)
	var target_bank := clampf(atan(_turn_rate * speed_mps / 18.0), -1.22, 1.22)
	bank = lerpf(bank, target_bank, 1.0 - exp(-dt * 5.5))

	var alt := position.y * _scale_m
	var climb := clampf(vertical + (height - alt) * 1.15, -125. if _descending() else -40., 46.)
	# Frenar el descenso antes de alcanzar la cota de resguardo.
	var safe_sink := sqrt(2.0 * 24.0 * maxf(0.0, alt - MIN_HEIGHT))
	climb_mps = move_toward(climb_mps, maxf(climb, -safe_sink), dt * (46. if sortie.refueling else 30.))
	if jet_exterior:
		# Aproximación visual del régimen según la demanda del propio numeral.
		var demand := .5 + (speed - speed_mps) * .008 + climb_mps * .006
		jet_exterior.power = lerpf(jet_exterior.power, clampf(demand, .12, 1.), 1. - exp(-2.2 * dt))
		# Alerones según la velocidad de alabeo y elevador según la carga del viraje.
		var pull := Vector2(1.,_turn_rate*speed_mps/9.81).length()
		_deflect(Vector3(clampf((target_bank-bank)*1.8,-1.,1.),clampf((pull-1.)*.14,0.,1.),0.),dt)
	position += _velocity() * (dt / _scale_m)
	_orient()

func _deflect(target: Vector3, dt: float) -> void:
	_surfaces = _surfaces.move_toward(target,dt*4.)
	jet_exterior.steer(_surfaces)

func _orient() -> void:
	var pitch := asin(clampf(climb_mps / speed_mps, -1.0, 1.0)) + deg_to_rad(1.1)
	basis = _axes(heading) * Basis(Vector3.BACK, pitch) * Basis(Vector3.RIGHT, bank)
