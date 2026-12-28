class_name Sortie
extends Node
## Recorrido a tick fijo. No depende de la cámara ni de las voces.
## El resultado se emite una sola vez, antes de que el polígono reponga al piloto.

signal transmission(key: StringName)
signal passage_requested
signal reversal_requested
signal returning
signal rendezvous(flight: RefuelFlight)
signal departed(offset_m: Vector2)
signal finished(result: Dictionary)
enum Leg { INBOUND, REFUEL, DESCENT, CALL, CHOICE, WAIT, IDENTIFY, RETURN, PRACTICE, FIRST, EAST, SECOND, DONE, FREE_FLIGHT, RUNWAY, CLIMB, SEARCH, FINAL }

var lines: DialogueBank
var refueling: RefuelFlight
var route_offset := Vector2.ZERO
var definition: MissionDef:
	set(value):
		definition = value
		lines = value.cast_dialogue() if value else null
var player: Aircraft
var leg := Leg.INBOUND
var elapsed := 0.0
var weapons := WeaponRecord.new()
var wing_weapons := WeaponRecord.new()
var third_weapons := WeaponRecord.new()
var fourth_returned := false
var report: StringName
var waited := false
var fix := Vector2.ZERO
var distance_m := 0.0
var deviation_deg := 0.0
var _since := 0.0
var _outside := 0.0
var _opened := false
var _acknowledged := false
var lesson: FlightLesson
var lesson_progress := 0.
var banked := false
var completed: Array[String] = []
var sight := 0.
var _lesson_index := 0
var _passed := false
var _drift_m := 0.
var _turning := false
var _steady := 0.
var _contact := false
var _warned_low := false
var _reunited := false
var _answer_after := 0.

func _duration(track: StringName) -> float:
	return lines.duration(track) if lines else 0.

## Una sola llamada en el rasante, sin pisar la orden de descenso ni el avistaje.
func _check_height(x: float) -> void:
	if _warned_low or _contact or definition.low_warning_m <= 0. or player.altitude_m() >= definition.low_warning_m:
		return
	var remaining := definition.report_at - definition.contact_lead_m - x
	var time := _duration(&"aviso_bajo")
	var speed := maxf(1.,player.velocity.x*player.tuning.meters_per_unit)
	if time > 0. and _since > _duration(&"descenso")+.3 and remaining > speed*(time+.6):
		_warned_low = true
		transmission.emit(&"aviso_bajo")

func _practice(x: float, delta: float) -> void:
	if lesson and x >= lesson.end_m:
		lesson = null
		_lesson_index += 1
	while not lesson and _lesson_index < definition.lessons.size():
		var next := definition.lessons[_lesson_index]
		if not next or x >= next.end_m:
			_lesson_index += 1
			continue
		if x < next.start_m:
			return
		lesson = next
		lesson_progress = 0.
		banked = false
		if not lesson.track.is_empty():
			transmission.emit(lesson.track)
	if not lesson or lesson_progress >= 1.:
		return
	if lesson.task == FlightLesson.Task.BANK_AND_LEVEL and not banked:
		banked = absf(player.bank_deg()) >= lesson.minimum and absf(player.bank_deg()) < lesson.maximum
		return
	lesson_progress = minf(1.,lesson_progress+delta/maxf(.01,lesson.hold_s)) if lesson.accepts(player) else 0.
	if lesson_progress >= 1.:
		completed.append(lesson.title)

func on_station() -> void:
	if definition.strike:
		return
	if leg == Leg.RETURN and not _reunited and _since > _answer_after + _duration(&"recibido") + 6.:
		_reunited = true
		transmission.emit(&"reunion")

func _ready() -> void:
	EventBus.player_down.connect(_finish)
	if definition.free_flight:
		_change(Leg.FREE_FLIGHT)
		return
	fix = Vector2(definition.vessel_at, 0.0)
	if definition.strike:
		fix.y = definition.vessel_offset_m
	elif definition.weapons_practice:
		fix.y = definition.vessel_offset_m
		_change(Leg.PRACTICE)

func _change(next: Leg) -> void:
	leg = next
	_since = 0.0
	if leg != Leg.DESCENT:
		lesson = null

func _passage_ready(x: float, delta: float) -> bool:
	if _passed or not definition.passage or x < definition.passage_at or x >= definition.report_at-definition.contact_lead_m:
		_steady = 0.
		return false
	var quiet := absf(player.intent.pitch) < .05 and absf(player.intent.roll) < .05
	var level := absf(player.velocity.y*player.tuning.meters_per_unit)<3. and absf(player.bank_deg())<10.
	var low := player.altitude_m() > 40. and player.altitude_m() <= definition.observation_height
	if not quiet or not level or not low or player.is_stalled() or player.is_gloc():
		_steady = 0.
		return false
	_steady += delta
	return _steady >= definition.passage_stable_s

func _begin_refuel() -> void:
	var data := definition.refuel
	if player.velocity.x <= 0. or player.orient.y.y < .6 or absf(player.altitude_m()-data.height_m) > 500. or player.is_gloc() or player.is_stalled():
		_finish(&"cita")
		return
	_change(Leg.REFUEL)
	refueling = RefuelFlight.new()
	refueling.begin(data,player,definition.airframe.probe_m)
	player.precision_step = refueling.step
	rendezvous.emit(refueling)

func _refuel_tick(pos: Vector2) -> void:
	distance_m = maxf(0.,refueling.error_m.x)
	deviation_deg = 0.
	if refueling.phase == RefuelFlight.Phase.FAILED:
		_finish(&"cita")
	elif refueling.phase == RefuelFlight.Phase.CLEAR:
		refueling.release(player)
		# El vuelo siguió avanzando mientras cargábamos. El resto del itinerario
		# empieza aquí, sin teletransportar al piloto ni cobrar dos veces el cruce.
		route_offset = pos - Vector2(definition.descent_at,0)
		departed.emit(route_offset)
		_change(Leg.DESCENT)
		transmission.emit(&"descenso")

func _physics_process(delta: float) -> void:
	if leg == Leg.DONE:
		return
	elapsed += delta
	if leg == Leg.FREE_FLIGHT:
		return
	_since += delta
	var pos := Vector2(player.position.x, player.position.z) * player.tuning.meters_per_unit - route_offset
	if leg == Leg.REFUEL:
		_refuel_tick(pos)
		return
	if definition.strike and leg in [Leg.FIRST,Leg.EAST,Leg.SECOND,Leg.RETURN]:
		_drift_m += definition.strike.vessel_speed_mps*delta
		if leg in [Leg.FIRST,Leg.SECOND]:
			fix = _ship_fix()
	var bearing := fix - pos
	distance_m = bearing.length()
	# La guía mide la trayectoria sobre el agua. En viraje el morro puede
	# apuntar unos grados hacia el interior por el ángulo de ataque.
	var track := Vector2(player.velocity.x, player.velocity.z)
	if track.length_squared() > .01:
		deviation_deg = rad_to_deg(track.angle_to(bearing))
	if leg == Leg.PRACTICE:
		if elapsed >= definition.timeout_s:
			end_exercise()
		return
	var stray := absf(pos.y) > 2200.0 or pos.x < -500.0 or distance_m > definition.vessel_at + 500.0
	if leg == Leg.RETURN:
		stray = distance_m > definition.home_leg.length() + 1500.0
	_outside = _outside + delta if stray else 0.0
	if _outside > 12.0 or elapsed > definition.timeout_s:
		_finish(&"rumbo")
		return
	if definition.strike and leg in [Leg.FIRST, Leg.EAST, Leg.SECOND, Leg.RETURN]:
		_strike_tick(pos)
		return
	if not _opened and elapsed > 1.2:
		_opened = true
		transmission.emit(&"llamada")
	if definition.strike and definition.strike.section_count == 4 and not fourth_returned and elapsed >= definition.strike.abort_s:
		fourth_returned = true
		transmission.emit(&"falla")
	if leg in [Leg.INBOUND,Leg.DESCENT]:
		_practice(pos.x,delta)
	match leg:
		Leg.INBOUND:
			if pos.x >= definition.descent_at:
				if definition.refuel:
					_begin_refuel()
					return
				_change(Leg.DESCENT)
				transmission.emit(&"descenso")
		Leg.DESCENT:
			_check_height(pos.x)
			# La elipsis sólo se ofrece lejos del contacto y en vuelo estable.
			if _passage_ready(pos.x,delta):
				_passed = true
				passage_requested.emit()
				return
			if not _contact and definition.contact_lead_m > 0. and pos.x >= definition.report_at-definition.contact_lead_m:
				_contact = true
				transmission.emit(&"contacto")
			if pos.x >= definition.report_at:
				if definition.strike:
					_change(Leg.FIRST)
					transmission.emit(&"primera")
					return
				_change(Leg.CALL)
				transmission.emit(&"informe")
				_answer_after = _duration(&"informe")+.25
		Leg.CALL:
			if _since >= _answer_after:
				_change(Leg.CHOICE)
		Leg.WAIT:
			if _since >= _answer_after:
				_change(Leg.IDENTIFY)
		Leg.IDENTIFY:
			sight = minf(1.,sight+delta/maxf(.01,definition.observe_seconds)) if _in_sight() else 0.
		Leg.RETURN:
			if _since >= _answer_after and not _acknowledged:
				_acknowledged = true
				transmission.emit(&"recibido")
			if distance_m < 730 and player.altitude_m() >= definition.return_height and not player.is_stalled() and not player.is_gloc():
				_finish(&"incompleta" if report.is_empty() else &"completa")
			return
	if pos.x >= definition.vessel_at and leg < Leg.RETURN:
		_home(&"")

## La decisión de Uno se lee del registro de armamento. Sobrevolar el buque
## sin tocar los mandos de fuego también permite completar las dos pasadas.
func _strike_tick(pos: Vector2) -> void:
	var ship := _ship_fix()
	match leg:
		Leg.FIRST:
			if pos.x >= ship.x:
				_change(Leg.EAST)
				fix = ship + Vector2.RIGHT * definition.strike.exit_m
				transmission.emit(&"salida_este")
		Leg.EAST:
			if not _turning and pos.x >= fix.x and _since >= _duration(&"salida_este") + 1.:
				_turning = true
				reversal_requested.emit()
		Leg.SECOND:
			if pos.x <= ship.x:
				_change(Leg.RETURN)
				fix = ship + definition.home_leg
				returning.emit()
		Leg.RETURN:
			if _since > 3.5 and not _acknowledged:
				_acknowledged = true
				transmission.emit(&"silencio")
			elif _since > 10. and not _reunited:
				_reunited = true
				transmission.emit(&"alivio")
			if distance_m < 730. and player.altitude_m() >= definition.return_height and not player.is_stalled() and not player.is_gloc():
				_finish(&"completa")

func begin_second() -> void:
	_change(Leg.SECOND)
	fix = _ship_fix()
	distance_m = definition.strike.second_run_m
	deviation_deg = 0.
	_outside = 0.
	transmission.emit(&"segunda")

func can_look() -> bool:
	return leg in [Leg.WAIT, Leg.IDENTIFY, Leg.FIRST, Leg.SECOND] and absf(deviation_deg) < definition.observe_angle_deg

func _in_sight() -> bool:
	return leg == Leg.IDENTIFY and can_look() and distance_m < definition.observe_distance_m \
		and player.altitude_m() <= definition.observation_height and not player.is_gloc()

func can_identify() -> bool:
	return _in_sight() and (definition.observe_seconds <= 0. or sight >= 1.)

func respond(second: bool) -> void:
	if leg != Leg.CHOICE and leg != Leg.IDENTIFY:
		return
	if not second:
		_home(&"duda")
	elif leg == Leg.CHOICE:
		waited = true
		_change(Leg.WAIT)
		transmission.emit(&"repetir")
		_answer_after = maxf(definition.wait_seconds,_duration(&"repetir")+.3)
	elif can_identify():
		_home(&"mercante")

func _home(message: StringName) -> void:
	report = message
	_change(Leg.RETURN)
	fix = Vector2(player.position.x, player.position.z) * player.tuning.meters_per_unit - route_offset + definition.home_leg
	_acknowledged = message.is_empty()
	_answer_after = _duration(message)+.55
	if not _acknowledged:
		transmission.emit(message)

func _ship_fix() -> Vector2:
	return Vector2(definition.vessel_at,definition.vessel_offset_m+_drift_m)

func contact_position() -> Vector3:
	var point := _ship_fix()+route_offset
	return Vector3(point.x,0.,point.y) / definition.airframe.flight.meters_per_unit

func end_exercise() -> void:
	if leg == Leg.PRACTICE:
		_finish(&"practica")

func hit_merchant() -> void:
	if leg != Leg.DONE and definition.contact_rule == MissionDef.ContactRule.FORBIDDEN:
		_finish(&"fuego_amigo")
		EventBus.mission_failed.emit(&"fuego_amigo")

func _finish(reason: StringName) -> void:
	if leg == Leg.DONE:
		return
	_change(Leg.DONE)
	var snapshot := {"outcome":reason, "report":report, "waited":waited, "training":completed.duplicate(),
		"weapons":weapons.snapshot(), "wing_weapons":wing_weapons.snapshot(),
		"seconds":elapsed, "reserve":player.fuel_pct(), "mission":definition.id}
	if definition.strike:
		snapshot["third_weapons"] = third_weapons.snapshot()
	if refueling:
		snapshot["refuel"] = {"delivered":refueling.delivered,"disconnects":refueling.disconnects,
			"duration":refueling.elapsed,"contact":refueling.contact_s,"complete":refueling.phase==RefuelFlight.Phase.CLEAR}
	finished.emit(snapshot)
