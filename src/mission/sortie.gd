class_name Sortie
extends Node
## Recorrido de reconocimiento a tick fijo. No depende de la cámara ni de las voces.
## El resultado se emite una sola vez, antes de que el polígono reponga al piloto.

signal transmission(key: StringName)
signal passage_requested
signal finished(result: Dictionary)
enum Leg { INBOUND, DESCENT, CALL, CHOICE, WAIT, IDENTIFY, RETURN, DONE }

var definition: MissionDef
var player: Aircraft
var leg := Leg.INBOUND
var elapsed := 0.0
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
var _steady := 0.
var _contact := false
var _reunited := false
var _answer_after := 0.

func _duration(track: StringName) -> float:
	return definition.dialogue.duration(track) if definition.dialogue else 0.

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
	if leg == Leg.RETURN and not _reunited and _since > _answer_after + _duration(&"recibido") + 6.:
		_reunited = true
		transmission.emit(&"reunion")

func _ready() -> void:
	EventBus.player_down.connect(_finish)
	fix = Vector2(definition.vessel_at, 0.0)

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

func _physics_process(delta: float) -> void:
	if leg == Leg.DONE:
		return
	elapsed += delta
	_since += delta
	var pos := Vector2(player.position.x, player.position.z) * player.tuning.meters_per_unit
	var bearing := fix - pos
	distance_m = bearing.length()
	# La guía mide la trayectoria sobre el agua. En viraje el morro puede
	# apuntar unos grados hacia el interior por el ángulo de ataque.
	var track := Vector2(player.velocity.x, player.velocity.z)
	if track.length_squared() > .01:
		deviation_deg = rad_to_deg(track.angle_to(bearing))
	var stray := absf(pos.y) > 2200.0 or pos.x < -500.0 or distance_m > definition.vessel_at + 500.0
	if leg == Leg.RETURN:
		stray = distance_m > definition.home_leg.length() + 1500.0
	_outside = _outside + delta if stray else 0.0
	if _outside > 12.0 or elapsed > definition.timeout_s:
		_finish(&"rumbo")
		return
	if not _opened and elapsed > 1.2:
		_opened = true
		transmission.emit(&"llamada")
	if leg in [Leg.INBOUND,Leg.DESCENT]:
		_practice(pos.x,delta)
	match leg:
		Leg.INBOUND:
			if pos.x >= definition.descent_at:
				_change(Leg.DESCENT)
				transmission.emit(&"descenso")
		Leg.DESCENT:
			# La elipsis sólo se ofrece lejos del contacto y en vuelo estable.
			if _passage_ready(pos.x,delta):
				_passed = true
				passage_requested.emit()
				return
			if not _contact and definition.contact_lead_m > 0. and pos.x >= definition.report_at-definition.contact_lead_m:
				_contact = true
				transmission.emit(&"contacto")
			if pos.x >= definition.report_at:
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

func can_look() -> bool:
	return leg in [Leg.WAIT, Leg.IDENTIFY] and absf(deviation_deg) < definition.observe_angle_deg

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
	fix = Vector2(player.position.x, player.position.z) * player.tuning.meters_per_unit + definition.home_leg
	_acknowledged = message.is_empty()
	_answer_after = _duration(message)+.55
	if not _acknowledged:
		transmission.emit(message)

func contact_position() -> Vector3:
	return Vector3(definition.vessel_at,0.,218.) / definition.airframe.flight.meters_per_unit

func hit_merchant() -> void:
	if leg != Leg.DONE:
		_finish(&"fuego_amigo")
		EventBus.mission_failed.emit(&"fuego_amigo")

func _finish(reason: StringName) -> void:
	if leg == Leg.DONE:
		return
	_change(Leg.DONE)
	finished.emit({"outcome":reason, "report":report, "waited":waited, "training":completed.duplicate(),
		"seconds":elapsed, "reserve":player.fuel_pct(), "mission":definition.id})
