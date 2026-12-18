class_name Sortie
extends Node
## Recorrido de reconocimiento a tick fijo. No depende de la cámara ni de las voces.
## El resultado se emite una sola vez, antes de que el polígono reponga al piloto.

signal transmission(key: StringName)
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
var _answered := false
var _acknowledged := false

func _ready() -> void:
	EventBus.player_down.connect(_finish)
	fix = Vector2(definition.vessel_at, 0.0)

func _change(next: Leg) -> void:
	leg = next
	_since = 0.0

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
	if _outside > 12.0 or elapsed > 155.0:
		_finish(&"rumbo")
		return
	if not _opened and elapsed > 1.2:
		_opened = true
		transmission.emit(&"llamada")
	if not _answered and elapsed > 4.0:
		_answered = true
		transmission.emit(&"respuesta")
	match leg:
		Leg.INBOUND:
			if pos.x >= definition.descent_at:
				_change(Leg.DESCENT)
		Leg.DESCENT:
			if pos.x >= definition.report_at:
				_change(Leg.CALL)
				transmission.emit(&"informe")
		Leg.CALL:
			if _since >= 1.9:
				_change(Leg.CHOICE)
		Leg.WAIT:
			if _since >= 2.85 and not _acknowledged:
				_acknowledged = true
				transmission.emit(&"confirmar")
			if _since >= definition.wait_seconds:
				_change(Leg.IDENTIFY)
		Leg.RETURN:
			if _since >= 3.35 and not _acknowledged:
				_acknowledged = true
				transmission.emit(&"recibido")
			if distance_m < 730 and player.altitude_m() >= definition.return_height and not player.is_stalled() and not player.is_gloc():
				_finish(&"incompleta" if report.is_empty() else &"completa")
			return
	if pos.x >= definition.vessel_at and leg < Leg.RETURN:
		_home(&"")

func can_identify() -> bool:
	return leg == Leg.IDENTIFY and player.altitude_m() <= definition.observation_height and absf(deviation_deg) < 32.0 and distance_m < 2900

func respond(second: bool) -> void:
	if leg != Leg.CHOICE and leg != Leg.IDENTIFY:
		return
	if not second:
		_home(&"duda")
	elif leg == Leg.CHOICE:
		waited = true
		_change(Leg.WAIT)
		transmission.emit(&"repetir")
	elif can_identify():
		_home(&"mercante")

func _home(message: StringName) -> void:
	report = message
	_change(Leg.RETURN)
	fix = Vector2(player.position.x, player.position.z) * player.tuning.meters_per_unit + definition.home_leg
	_acknowledged = message.is_empty()
	if not _acknowledged:
		transmission.emit(message)

func _finish(reason: StringName) -> void:
	if leg == Leg.DONE:
		return
	_change(Leg.DONE)
	finished.emit({"outcome":reason, "report":report, "waited":waited,
		"seconds":elapsed, "reserve":player.fuel_pct(), "mission":definition.id})
