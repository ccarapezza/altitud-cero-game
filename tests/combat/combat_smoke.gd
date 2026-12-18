extends Node
## PRUEBA DE HUMO DEL COMBATE: arma la escena real del juego, deja un solo buque, pone al avión cerca y aprieta
## los botones. Comprueba que la cadena entera sigue viva (detección → AA → impacto; lock → Exocet → buque hundido;
## cañón; bomba). No mide feel ni balance: avisa si un refactor rompió algo.
##
##   godot --headless --fixed-fps 120 --path . res://tests/CombatSmoke.tscn
##
## Opciones, después de `--`:  --tick=<hz> (prueba a otro paso de simulación) · --overfly (en vez del ataque
## AA de frente, pasa por encima del buque: sirve para estudiar el guiado, no tiene resultado "correcto").

var _fails := 0
var _fired: Dictionary[StringName, int] = {}
var _hits := 0
var _sunk := 0
var _aa_seen := false
var _aa_closest := INF      ## distancia mínima de un misil AA al avión (unidades)
var _plane: Aircraft
var _overfly := false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--tick="):
			Engine.physics_ticks_per_second = int(arg.trim_prefix("--tick="))
		elif arg == "--overfly":
			_overfly = true
	EventBus.weapon_fired.connect(func(kind: StringName) -> void: _fired[kind] = _fired.get(kind, 0) + 1)
	EventBus.player_hit.connect(func(_amount: float) -> void: _hits += 1)
	EventBus.ship_destroyed.connect(func(_ship: Node) -> void: _sunk += 1)
	var scene: PackedScene = load("res://scenes/Main.tscn")
	add_child(scene.instantiate())
	_run()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
	print("  %s  %s" % ["OK   " if ok else "FALLA", what])


## Espera `seconds` de simulación; mientras tanto mide qué tan cerca pasan los misiles AA.
func _wait(seconds: float) -> void:
	await _ticks(roundi(seconds * float(Engine.physics_ticks_per_second)))


func _ticks(n: int) -> void:
	for i: int in range(n):
		await get_tree().physics_frame
		for p: Node in _combat().get_children():
			var proj := p as Projectile
			if proj != null and proj.kind == "aa":
				_aa_seen = true
				if _plane != null:
					_aa_closest = minf(_aa_closest, proj.position.distance_to(_plane.position))


func _combat() -> CombatSystem:
	for node: Node in get_child(0).get_children():
		if node is CombatSystem:
			return node as CombatSystem
	return null


## Aprieta y suelta un botón. El motor registra una pulsación para el tick SIGUIENTE al que llega, así que
## hay que dejar pasar ese tick entero antes de mirar el resultado.
func _tap(action: StringName) -> void:
	await get_tree().physics_frame
	Input.action_press(action)
	await _ticks(2)
	Input.action_release(action)
	await _ticks(1)


func _run() -> void:
	print("COMBATE · prueba de humo")
	await _ticks(3)
	var plane := get_tree().get_first_node_in_group(&"player") as Aircraft
	_plane = plane
	var combat := _combat()
	_check(plane != null and combat != null, "la escena arma avión y combate")
	if plane == null or combat == null:
		get_tree().quit(1)
		return
	# Un solo buque, puesto por la prueba: así no depende de la flota que arme la misión.
	combat.clear_field()
	var ship := combat.spawn_ship(Vector3(1500.0, 0.0, -60.0))
	await _ticks(2)
	_check(ship != null and ship.is_alive() and combat.ships_alive() == 1, "el combate pone un buque en el mar")
	var mpu: float = plane.tuning.meters_per_unit
	var toward_ship := Basis.IDENTITY   # el morro (X) apunta a +X; el avión se pone al oeste del buque
	plane.max_hp = 999                  # que no lo derriben a mitad de la prueba

	# 1 · Sobre la altura de detección y dentro del anillo: el buque te ve por la firma, dispara y el misil llega.
	#     De frente y bajo (60 m): el tiro más fácil para el guiado. Con --overfly, pasando 200 m por encima.
	var start := Vector3(-70.0, 200.0 / mpu, 0.0) if _overfly else Vector3(-85.0, 60.0 / mpu, 0.0)
	plane.reset_state(ship.position + start, toward_ship, 40.0, 0.5, 1.0)
	await _wait(4.0)
	_check(_aa_seen, "sobre la altura de detección y dentro del anillo AA, el buque dispara")
	print("         (tick %d Hz · el misil AA pasó a %.1f u del avión · radio de impacto %.0f u · %d impacto/s)" % [
		Engine.physics_ticks_per_second, _aa_closest, combat.tuning.hit_radius, _hits])
	if not _overfly:
		_check(_hits >= 1 and plane.hp < plane.max_hp, "el misil AA alcanza al avión")

	# 2 · Desde lejos y bajo: lock, cañón, bomba y Exocet.
	plane.reset_state(ship.position + Vector3(-260.0, 80.0 / mpu, 0.0), toward_ship, 40.0, 0.5, 1.0)
	await _ticks(2)
	await _tap(&"cycle_lock")
	_check(combat.locked_ship == ship, "Tab lockea al buque que está adelante")

	Input.action_press(&"fire_cannon")
	await _wait(0.5)
	Input.action_release(&"fire_cannon")
	var cannon: int = _fired.get(&"cannon", 0)
	_check(cannon >= 3 and cannon <= 5, "cañón: medio segundo apretado = %d disparos (cadencia 0,16 s)" % cannon)

	var bombs := plane.bombs_remaining()
	await _tap(&"drop_bomb")
	_check(_fired.get(&"bomb", 0) == 1 and plane.bombs_remaining() == bombs - 1, "bomba: sale una y queda un pilón menos")

	var stock := combat.exocet_stock
	await _tap(&"launch_exocet")
	_check(_fired.get(&"exocet", 0) == 1 and combat.exocet_stock == stock - 1, "Exocet: sale uno y baja el stock")
	await _wait(7.0)
	_check(_sunk == 1 and not ship.is_alive(), "el Exocet guía y hunde al buque")
	_check(combat.locked_ship == null, "el lock se suelta al morir el blanco")

	await _wait(combat.tuning.proj_life - 6.0)   # ya venció la vida de todo lo disparado
	var stray := 0
	for p: Node in combat.get_children():
		if p is Projectile:
			stray += 1
	_check(stray == 0, "vencida su vida útil, no quedan proyectiles colgados (%d)" % stray)

	print("RESULTADO: %s" % ("OK" if _fails == 0 else "%d FALLA(S)" % _fails))
	get_tree().quit(1 if _fails > 0 else 0)
