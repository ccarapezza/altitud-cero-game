class_name EnemyShip
extends Node3D
## Buque enemigo con AA 360°. Te detecta por la FIRMA (alto/EMCON) y dispara misiles guiados.
## Visual: casco + torre (estilo reference_field) + anillo de rango AA.

var hp := 5.0
var player: Node3D = null
var _alive := true
var _fire_t := 0.0
var _flash := 0.0
var _combat: Node = null
var _tuning: CombatTuning
var _hull_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D


func setup(pos: Vector3, plyr: Node3D, combat: Node, tuning: CombatTuning) -> void:
	position = pos
	player = plyr
	_combat = combat
	_tuning = tuning
	hp = tuning.ship_hp
	add_to_group("enemy_ships")
	_build()


func is_alive() -> bool:
	return _alive


func take_damage(d: float) -> void:
	if not _alive:
		return
	hp -= d
	_flash = 0.12
	if hp <= 0.0:
		_alive = false
		if _combat != null and _combat.has_method("explosion"):
			_combat.explosion(position + Vector3(0, 2, 0), 2.2)
		EventBus.ship_destroyed.emit(self)
		remove_from_group("enemy_ships")
		hide()


func _physics_process(delta: float) -> void:
	if not _alive:
		return
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		_hull_mat.albedo_color = Color(0.85, 0.85, 0.9) if _flash > 0.0 else Color(0.32, 0.36, 0.40)
	if player == null or not is_instance_valid(player):
		return
	var d := position.distance_to(player.position)
	var sig: float = player.signature()
	# Detectable: firma sobre el umbral Y (volás alto O estás muy cerca).
	var detectable: bool = sig > _tuning.firma_umbral and (player.altitude_m() > _tuning.detect_alt_m or d < _tuning.aa_range * 0.5)
	var danger := detectable and d < _tuning.aa_range
	if _ring_mat != null:
		_ring_mat.emission = Color(1.0, 0.3, 0.3) if danger else Color(0.3, 0.6, 1.0)
	if danger:
		_fire_t -= delta
		if _fire_t <= 0.0:
			_fire_t = _tuning.fire_interval
			_fire_at()


func _fire_at() -> void:
	if _combat == null or not _combat.has_method("spawn_projectile"):
		return
	var origin: Vector3 = position + Vector3(0, 6, 0)
	var to: Vector3 = (player.position - origin).normalized()
	_combat.spawn_projectile("aa", origin + to * 4.0, to * _tuning.aa_speed, player, _tuning.aa_damage)


func _build() -> void:
	var hull := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(22, 4, 7)
	hull.mesh = hb
	hull.position = Vector3(0, 2, 0)
	_hull_mat = StandardMaterial3D.new()
	_hull_mat.albedo_color = Color(0.32, 0.36, 0.40)
	hull.material_override = _hull_mat
	add_child(hull)

	var tower := MeshInstance3D.new()
	var tb := BoxMesh.new()
	tb.size = Vector3(5, 5, 4)
	tower.mesh = tb
	tower.position = Vector3(-2, 6, 0)
	var tm := StandardMaterial3D.new()
	tm.albedo_color = Color(0.5, 0.54, 0.58)
	tower.material_override = tm
	add_child(tower)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = _tuning.aa_range - 1.5
	torus.outer_radius = _tuning.aa_range
	ring.mesh = torus
	ring.position = Vector3(0, 0.3, 0)
	_ring_mat = StandardMaterial3D.new()
	_ring_mat.albedo_color = Color(0.3, 0.6, 1.0)
	_ring_mat.emission_enabled = true
	_ring_mat.emission = Color(0.3, 0.6, 1.0)
	_ring_mat.emission_energy_multiplier = 0.6
	ring.material_override = _ring_mat
	add_child(ring)
