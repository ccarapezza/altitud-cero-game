class_name CombatSystem
extends Node3D
## Orquestador de combate (desacoplado, vive en el árbol de Sandbox). Spawnea buques y proyectiles,
## maneja el cañón del jugador y las explosiones. Emite/escucha EventBus (reemplaza al "main" viejo).

const ENEMY_SHIP := preload("res://src/combat/enemy_ship.gd")
const PROJECTILE := preload("res://src/combat/projectile.gd")

@export var tuning: CombatTuning
var player: Aircraft
var locked_ship: Node3D = null       ## blanco lockeado para el Exocet (Fase 2)
var exocet_stock := 3
var _cannon_t := 0.0
var _ships: Array[EnemyShip] = []    ## todos los buques del campo, vivos y hundidos (los pone la misión)


func _ready() -> void:
	if tuning == null:
		tuning = load("res://data/combat_tuning.tres")
	if tuning == null:
		tuning = CombatTuning.new()
	if player != null:
		player.max_hp = tuning.player_hp
		player.hp = tuning.player_hp
		player.set_bomb_load(tuning.bomb_stock)   # cuelga las bombas bajo el avión
	exocet_stock = tuning.exocet_stock
	EventBus.player_respawned.connect(rearm)
	# El combate NO decide qué buques hay ni dónde: eso es de la misión (`MissionDirector` llama a
	# `spawn_ship`). Sin misión, el mar queda vacío.


## Rearme (respawn / reinicio de misión): las bombas las repone el propio avión (sus pilones); acá el
## Exocet + el lock.
func rearm() -> void:
	exocet_stock = tuning.exocet_stock
	locked_ship = null
	EventBus.lock_changed.emit(null)


## Pone un buque en el mar. Lo llama la misión al armar (o rearmar) el escenario.
func spawn_ship(pos: Vector3) -> EnemyShip:
	var ship: EnemyShip = ENEMY_SHIP.new()
	add_child(ship)
	ship.setup(pos, player, self, tuning)
	ship.reset_physics_interpolation()   # aparece en su lugar (no "viaja" desde el origen)
	_ships.append(ship)
	return ship


## Saca del mundo todos los buques (vivos y hundidos) y lo que esté en vuelo, y suelta el lock.
func clear_field() -> void:
	for ship: EnemyShip in _ships:
		if is_instance_valid(ship):
			ship.remove_from_group("enemy_ships")   # ya, no al final del frame: nadie más lo tiene que ver
			ship.queue_free()
	_ships.clear()
	for node: Node in get_children():
		if node is Projectile:
			node.queue_free()
	if locked_ship != null:
		locked_ship = null
		EventBus.lock_changed.emit(null)


func ships_total() -> int:
	return _ships.size()


func ships_alive() -> int:
	var n := 0
	for ship: EnemyShip in _ships:
		if is_instance_valid(ship) and ship.is_alive():
			n += 1
	return n


## El buque a flote más cercano a `from` (null si no queda ninguno).
func nearest_ship(from: Vector3) -> EnemyShip:
	var best: EnemyShip = null
	var best_d := INF
	for ship: EnemyShip in _ships:
		if not is_instance_valid(ship) or not ship.is_alive():
			continue
		var d := from.distance_squared_to(ship.position)
		if d < best_d:
			best_d = d
			best = ship
	return best


## true si hay un blanco enganchado y sigue a flote.
func has_lock() -> bool:
	return locked_ship != null and is_instance_valid(locked_ship) and locked_ship.is_alive()


func spawn_projectile(kind: String, pos: Vector3, vel: Vector3, target: Node3D, damage: float) -> void:
	var p := PROJECTILE.new()
	p.setup(kind, pos, vel, target, damage, self, tuning)
	add_child(p)
	p.reset_physics_interpolation()      # nace en la boca del arma (no "viaja" desde el origen)


## Explosión visual efímera (esfera que crece y se desvanece).
func explosion(pos: Vector3, scale: float) -> void:
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = scale
	sph.height = scale * 2.0
	mi.mesh = sph
	mi.position = pos
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.8, 0.4)
	m.emission_enabled = true
	m.emission = Color(1.0, 0.7, 0.3)
	m.emission_energy_multiplier = 4.0
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mi.material_override = m
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # la anima un tween por frame
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * 3.0, 0.35)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.35)
	tw.tween_callback(mi.queue_free)


func _physics_process(delta: float) -> void:
	if _cannon_t > 0.0:
		_cannon_t -= delta
	if player == null or not is_instance_valid(player):
		return
	# El lock se suelta si el buque murió o desapareció.
	if locked_ship != null and (not is_instance_valid(locked_ship) or not locked_ship.is_alive()):
		locked_ship = null
		EventBus.lock_changed.emit(null)

	if Input.is_action_pressed("fire_cannon") and _cannon_t <= 0.0:
		_cannon_t = tuning.cannon_cd
		var fwd := player.forward()
		spawn_projectile("cannon", player.position + fwd * 4.0, fwd * tuning.cannon_speed, null, tuning.cannon_damage * player.damage_mult())
		EventBus.weapon_fired.emit(&"cannon")
	if Input.is_action_just_pressed("cycle_lock"):
		_cycle_lock()
	if Input.is_action_just_pressed("drop_bomb"):
		_drop_bomb()
	if Input.is_action_just_pressed("launch_exocet"):
		_launch_exocet()


## Bomba: se SUELTA de un pilón bajo el avión (no se dispara). Cae balística heredando la velocidad del
## avión, arqueándose adelante-abajo. Stock finito = las bombas cargadas; sin lock.
func _drop_bomb() -> void:
	if player.bombs_remaining() <= 0:
		return
	var from := player.release_next_bomb()   # posición mundial del pilón + oculta la bomba visible
	spawn_projectile("bomb", from, player.velocity, null, tuning.bomb_damage * player.damage_mult())
	EventBus.weapon_fired.emit(&"bomb")


## Cicla el lock al buque vivo más cercano ADELANTE del avión (primero uno distinto al actual).
func _cycle_lock() -> void:
	var fwd := player.forward()
	var ships := get_tree().get_nodes_in_group("enemy_ships")
	var best: Node3D = _nearest_ahead(ships, fwd, true)
	if best == null:
		best = _nearest_ahead(ships, fwd, false)
	locked_ship = best
	EventBus.lock_changed.emit(best)


func _nearest_ahead(ships: Array, fwd: Vector3, skip_current: bool) -> Node3D:
	var best: Node3D = null
	var bd := tuning.lock_range
	for s in ships:
		if not s.is_alive():
			continue
		if skip_current and s == locked_ship:
			continue
		var to: Vector3 = s.position - player.position
		if to.dot(fwd) <= 0.0:      # sólo blancos por delante
			continue
		var d := to.length()
		if d < bd:
			bd = d
			best = s
	return best


## Exocet: necesita lock y stock. Sale con el impulso del avión, CAE como bomba y luego enciende y guía.
func _launch_exocet() -> void:
	if locked_ship == null or not is_instance_valid(locked_ship) or not locked_ship.is_alive():
		return
	if exocet_stock <= 0:
		return
	exocet_stock -= 1
	var fwd := player.forward()
	spawn_projectile("exocet", player.position + fwd * 4.0 + Vector3(0, -1, 0), player.velocity, locked_ship, tuning.exocet_damage * player.damage_mult())
	EventBus.weapon_fired.emit(&"exocet")
