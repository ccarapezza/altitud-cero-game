extends Node
## PRUEBA DE HUMO DE LA MISIÓN: arma la escena real y recorre el escenario de prueba de punta a punta.
## Comprueba que arranca en el Acto I de verdad, que los actos se suceden con tiempo para volarlos, que la
## guía pide lo que corresponde en cada tramo, que caer reinicia el intento y que hundir la flota lo cumple.
## No mide feel ni balance: avisa si un cambio rompió la estructura.
##
##   godot --headless --fixed-fps 120 --path . res://tests/MissionSmoke.tscn

const MIN_DIVE_SECONDS := 3.5     ## el Acto II tiene que durar al menos esto (arrancando a 320 m duraba 1,4 a 2,7 s)


## Piloto de prueba: cabeceo fijo, o sostiene una altura (mismo control que los guiones de vuelo).
class TestPilot extends PlayerController:
	var plane: Aircraft
	var pitch := 0.0
	var hold_alt_m := NAN

	func write_intent(intent: PilotIntent, _delta: float) -> void:
		# Sólo automatiza el vuelo. Las armas usan los mandos reales del polígono.
		_weapons(intent)
		var p := pitch
		if not is_nan(hold_alt_m):
			var vy_ms: float = plane.velocity.y * plane.tuning.meters_per_unit
			p = clampf(FlightScenario.HOLD_KP * (hold_alt_m - plane.altitude_m()) - FlightScenario.HOLD_KD * vy_ms, -1.0, 1.0)
		intent.pitch = p
		intent.roll = 0.0
		intent.throttle = 0.0


var _fails := 0
var _ticks_run := 0
var _acts: Array[StringName] = []
var _cues: Array[StringName] = []
var _starts := 0
var _completes := 0
var _failures: Array[StringName] = []
var _sunk := 0
var _plane: Aircraft
var _pilot: TestPilot
var _director: MissionDirector
var _combat: CombatSystem


func _ready() -> void:
	EventBus.act_changed.connect(func(a: StringName) -> void: _acts.append(a))
	EventBus.mission_started.connect(func() -> void: _starts += 1)
	EventBus.mission_complete.connect(func() -> void: _completes += 1)
	EventBus.mission_failed.connect(func(reason: StringName) -> void: _failures.append(reason))
	EventBus.ship_destroyed.connect(func(_ship: Node) -> void: _sunk += 1)
	var scene: PackedScene = load("res://scenes/Main.tscn")
	add_child(scene.instantiate())
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("  %s  %s" % ["OK   " if ok else "FALLA", what])


func _now() -> float:
	return float(_ticks_run) / float(Engine.physics_ticks_per_second)


func _ticks(n: int) -> void:
	for i: int in range(n):
		await get_tree().physics_frame
		_ticks_run += 1
		if _director != null and not _cues.has(_director.cue()):
			_cues.append(_director.cue())


func _wait(seconds: float) -> void:
	await _ticks(roundi(seconds * float(Engine.physics_ticks_per_second)))


## Espera hasta que `cond` sea cierta (o venza el plazo). Devuelve si se cumplió.
func _until(cond: Callable, timeout_s: float) -> bool:
	var limit := roundi(timeout_s * float(Engine.physics_ticks_per_second))
	for i: int in range(limit):
		if cond.call() as bool:
			return true
		await _ticks(1)
	return cond.call() as bool


func _tap(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(1)


func _camera_mode() -> String:
	var cam := get_viewport().get_camera_3d() as FlightCamera
	return cam.mode_name() if cam != null else "?"


func _run() -> void:
	print("MISIÓN · prueba de humo")
	await _ticks(3)
	_plane = get_tree().get_first_node_in_group(&"player") as Aircraft
	_director = get_tree().get_first_node_in_group(&"mission") as MissionDirector
	for node: Node in get_child(0).get_children():
		if node is CombatSystem:
			_combat = node as CombatSystem
	_check(_plane != null and _director != null and _combat != null, "la escena arma avión, combate y director de misión")
	if _plane == null or _director == null or _combat == null:
		get_tree().quit(1)
		return
	var mt := _director.tuning
	var mpu: float = _plane.tuning.meters_per_unit
	var fleet := 1 + mt.escorts
	_pilot = TestPilot.new()
	_pilot.plane = _plane
	_plane.add_child(_pilot)
	_plane.controller = _pilot

	# 1 · Arranque: Acto I de verdad, flota completa adelante, y la guía pide volar hacia ella.
	print("  — arranque")
	_check(_plane.altitude_m() >= mt.ingreso_alt, "arranca a %.0f m, por encima del umbral del Acto I (%.0f m)" % [_plane.altitude_m(), mt.ingreso_alt])
	_check(_director.current_act() == &"ingreso", "arranca en el Acto I (ingreso)")
	_check(_director.ships_total() == fleet and _director.ships_alive() == fleet, "la flota de prueba: %d buques a flote" % _director.ships_alive())
	_check(absf(_director.target_distance() - mt.target_dist) < 10.0 and absf(_director.target_bearing()) < 0.02,
		"el buque principal queda derecho adelante, a %.1f km" % (_director.target_distance() * mpu / 1000.0))
	_check(_director.cue() == &"rumbo", "la guía pide volar hacia la flota (%s)" % _director.cue())
	await _wait(3.0)
	_check(_director.current_act() == &"ingreso" and _plane.altitude_m() >= mt.ingreso_alt, "3 s sin tocar nada: sigue en el Acto I, nivelado a %.0f m" % _plane.altitude_m())

	# 2 · Picada: desde el punto de picada, un toque de palanca adelante. Tiene que haber tiempo para volarla.
	print("  — picada")
	_director.goto_start(&"picada")
	await _ticks(3)
	_check(_director.cue() == &"picar", "en el punto de picada la guía pide picar (%s)" % _director.cue())
	var cam_before := _camera_mode()
	_cues.clear()
	_pilot.pitch = -0.4
	await _wait(0.6)
	_pilot.pitch = 0.0
	var got_dive: bool = await _until(func() -> bool: return _director.current_act() == &"picada", 15.0)
	var t_dive := _now()
	_check(got_dive, "al bajar el morro entra en el Acto II (picada) a %.0f m" % _plane.altitude_m())
	var got_low: bool = await _until(func() -> bool: return _director.current_act() == &"rasante", 40.0)
	var dive_s := _now() - t_dive
	_check(got_low, "llega al Acto III (rasante) a %.0f m" % _plane.altitude_m())
	_check(dive_s >= MIN_DIVE_SECONDS, "el Acto II dura %.1f s con una picada empinada (mínimo %.1f s)" % [dive_s, MIN_DIVE_SECONDS])
	_check(_cues.has(&"bajar") and _cues.has(&"nivelar"), "en la picada la guía pide bajar y después nivelar")

	# 3 · Nadie nivela: toca el agua → el intento se reinicia desde el punto de partida.
	print("  — caída y reinicio")
	var starts := _starts
	var restarted: bool = await _until(func() -> bool: return _starts > starts, 15.0)
	await _ticks(2)
	_check(restarted and _failures.has(&"estrellado"), "tocar el agua da la misión por fallida (estrellado) y reinicia")
	_check(_director.notice() == &"estrellado", "el aviso dice por qué (%s)" % _director.notice())
	_check(_plane.altitude_m() >= mt.ingreso_alt and absf(_plane.position.x) < 5.0 and _director.current_act() == &"ingreso",
		"vuelve al punto de partida: %.0f m, Acto I" % _plane.altitude_m())
	_check(_camera_mode() == cam_before, "el reinicio no cambia la cámara que elegiste (%s)" % _camera_mode())

	# 4 · Rasante: al ras la guía va pidiendo lo que falta, en orden.
	print("  — rasante y ataque")
	_pilot.hold_alt_m = mt.low_start_alt_m
	_director.goto_start(&"rasante")
	await _ticks(3)
	_check(_director.current_act() == &"rasante" and _plane.altitude_m() < 40.0, "el punto de partida de rasante arranca al ras (%.0f m), en el Acto III" % _plane.altitude_m())
	_check(_director.cue() == &"emcon", "emitiendo, la guía pide EMCON (%s)" % _director.cue())
	_plane.intent.emcon = true
	await _ticks(3)
	_check(_director.cue() == &"acercarse", "en EMCON y lejos, pide acercarse (%s)" % _director.cue())

	_director.goto_start(&"ataque")
	await _ticks(3)
	_plane.intent.emcon = true
	await _ticks(3)
	_check(_director.cue() == &"lockear", "a distancia de lock, pide enganchar (%s)" % _director.cue())
	await _tap(&"cycle_lock")
	_check(_combat.has_lock() and _director.target() == _combat.locked_ship, "Tab engancha un buque y el rombo pasa a ese blanco")
	_check(_director.cue() == &"exocet", "con el blanco enganchado, pide lanzar el Exocet (%s)" % _director.cue())
	await _tap(&"launch_exocet")
	var hit: bool = await _until(func() -> bool: return _sunk >= 1, 12.0)
	await _ticks(2)
	_check(hit and _director.ships_alive() == fleet - 1 and not _director.is_complete(), "el Exocet hunde un buque: quedan %d, la misión sigue" % _director.ships_alive())
	_check(_director.notice() == &"hundido", "aviso de buque hundido (%s)" % _director.notice())

	# 5 · Hundida toda la flota, la misión se da por cumplida y el reloj se frena.
	print("  — misión cumplida")
	for ship: Node in get_tree().get_nodes_in_group("enemy_ships"):
		(ship as EnemyShip).take_damage(999.0)
	await _ticks(2)
	_check(_completes == 1 and _director.is_complete(), "sin buques a flote, la misión se cumple")
	_check(_director.cue() == &"cumplida" and _director.notice() == &"cumplida", "la guía y el aviso lo dicen")
	var frozen := _director.elapsed()
	await _wait(1.0)
	_check(is_equal_approx(_director.elapsed(), frozen), "el reloj del intento queda en %.1f s" % frozen)

	# 6 · Reiniciar con la tecla (Enter / Start).
	print("  — reinicio a mano")
	starts = _starts
	_pilot.hold_alt_m = NAN
	var press := InputEventAction.new()
	press.action = &"restart_mission"
	press.pressed = true
	get_viewport().push_input(press)
	await _ticks(4)
	_check(_starts == starts + 1 and not _director.is_complete(), "la tecla de reinicio arranca un intento nuevo")
	_check(_director.ships_alive() == fleet and _combat.exocet_stock == _combat.tuning.exocet_stock and _plane.bombs_remaining() == _combat.tuning.bomb_stock,
		"flota a flote y armamento completo (%d Exocet, %d bombas)" % [_combat.exocet_stock, _plane.bombs_remaining()])
	_check(_plane.altitude_m() >= mt.ingreso_alt and not _plane.intent.emcon, "el avión vuelve al punto de partida, emitiendo")

	# 7 · Derribado: también reinicia, y avisa que fue un derribo.
	starts = _starts
	EventBus.player_hit.emit(999.0)
	await _ticks(4)
	_check(_starts == starts + 1 and _failures.has(&"derribado") and _director.notice() == &"derribado", "si te derriban, reinicia y lo avisa")

	print("  actos recorridos: %s" % ", ".join(PackedStringArray(_acts)))
	print("RESULTADO: %s" % ("OK" if _fails == 0 else "%d FALLA(S)" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
