class_name Projectile
extends Node3D
## Proyectil de combate.
##  - "cannon": va recto, daña buques (grupo "enemy_ships").
##  - "bomb":   caída balística o con freno. En campaña la salida resuelve el contacto.
##  - "exocet": MISMA caída balística; tras un instante ENCIENDE el motor → se propulsa y guía
##              al buque lockeado dejando estela.
##  - "aa":     guiado hacia el jugador; pierde el lock si el jugador está en EMCON (sigue recto).

## En campaña, el receptor elige la consecuencia antes de dañar al buque.
## El punto es local al casco si hubo contacto, o del mundo si cayó al agua.
signal contacted(kind: StringName, ship: DamageableShip, point: Vector3, amount: float)
static var _tracers: Dictionary[float, BoxMesh] = {}
var vessel: DamageableShip
var water: OceanSurface
var _meters := 1.
var _age := 0.
var chute: BrakeChute
var _separation := 0.
var kind := "cannon"
var vel := Vector3.ZERO
var target: Node3D = null          ## "aa" → avión del jugador; "exocet" → buque lockeado
var damage := 1.0
var _life := 9.0
var _hit_r := 12.0
var _turn := 2.6
var _lost := false                 ## AA que perdió el lock (por EMCON)
var _gravity := 26.0               ## bomba / fase balística del Exocet
var _cruise := 80.0                ## velocidad de crucero del Exocet tras ignición
var _ignite_t := 0.45              ## el Exocet cae este tiempo y luego enciende
var _ignited := false
var _combat: Node = null           ## CombatSystem (para explosiones)
var _mat: StandardMaterial3D
var _trail: CPUParticles3D


func setup(k: String, pos: Vector3, v: Vector3, tgt: Node3D, dmg: float, combat: Node, tuning: CombatTuning) -> void:
	kind = k
	position = pos
	vel = v
	target = tgt
	damage = dmg
	_combat = combat
	_hit_r = tuning.hit_radius
	_life = tuning.proj_life
	_gravity = tuning.bomb_gravity
	_cruise = tuning.exocet_cruise
	_ignite_t = tuning.exocet_ignite
	_turn = tuning.exocet_turn if k == "exocet" else tuning.aa_turn
	if water and kind == "cannon":
		_tracer()
	elif water and kind == "bomb":
		# Tiempo para alcanzar la superficie también desde la parte alta del vuelo.
		_life = maxf(_life, 2. + (v.y + sqrt(v.y*v.y+2.*_gravity*absf(pos.y)))/_gravity)
	else:
		_build()
	_align_to_vel()


func _physics_process(delta: float) -> void:
	_life -= delta
	if _life <= 0.0:
		queue_free()
		return
	var start := position
	if water:
		if kind == "bomb":
			_fall(delta)
		else:
			position += vel*delta
		_campaign_contact(start)
		_align_to_vel()
		return
	match kind:
		"aa":
			_step_aa(delta)
		"bomb":
			_step_ballistic(delta)
			_hit_ground_or_ships()
		"exocet":
			_step_exocet(delta)
			_hit_ground_or_ships()
		_:
			_step_cannon(delta)
	_align_to_vel()   # el cuerpo (eje X) apunta a lo largo de la velocidad → la bomba pica en el arco


## Orienta el proyectil con su trayectoria (nariz = eje X del mesh a lo largo de vel).
func _align_to_vel() -> void:
	if vel.length() < 0.5:
		return
	var x := vel.normalized()
	var ref := Vector3.UP if absf(x.dot(Vector3.UP)) < 0.98 else Vector3.FORWARD
	var z := x.cross(ref).normalized()
	var y := z.cross(x).normalized()
	basis = Basis(x, y, z)


func remaining_seconds() -> float:
	return maxf(0.,_life)


func campaign_store(kit: WeaponLoadout, meters: float, side: float) -> void:
	_meters = meters
	_separation = side
	var body := kit.store.instantiate() as Node3D
	body.scale = Vector3.ONE/meters
	add_child(body)
	if kit.parachute:
		chute = BrakeChute.new()
		body.add_child(chute)

func _fall(delta: float) -> void:
	_age += delta
	if chute:
		var opening := smoothstep(.12,.54,_age)
		chute.unfold(opening)
		# Separación y frenado de lectura visual, ajustados para el juego.
		var drag := exp(-delta*opening*.89)
		vel.x *= drag
		vel.z *= drag
		position += basis.z*_separation*delta*(1.-smoothstep(.12,.78,_age))/_meters
	_step_ballistic(delta)

func _campaign_contact(start: Vector3) -> void:
	var end := position
	var sea := -INF
	if minf(start.y,end.y)*water.meters < 7.:
		sea = water.height_m(Vector2(end.x,end.z)*water.meters,4)/water.meters
	if end.y <= sea and start.y > sea:
		end = start.lerp(end,(start.y-sea)/(start.y-end.y))
	if is_instance_valid(vessel) and vessel.visible and not vessel.destroyed:
		var point: Variant = vessel.intersection(start,end)
		if point != null:
			contacted.emit(kind,vessel,point,damage)
			queue_free()
			return
	if position.y <= sea:
		contacted.emit(kind,null,end,damage)
		queue_free()

func _tracer() -> void:
	add_child(tracer(water.meters))

static func tracer(meters: float) -> MeshInstance3D:
	var trace := MeshInstance3D.new()
	if not _tracers.has(meters):
		var streak := BoxMesh.new()
		streak.size = Vector3(3.6,.075,.075)/meters
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(2.9,1.56,.49)
		streak.material = glow
		_tracers[meters] = streak
	trace.mesh = _tracers[meters]
	trace.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return trace

func _step_cannon(delta: float) -> void:
	position += vel * delta
	for s in get_tree().get_nodes_in_group("enemy_ships"):
		if s.is_alive() and position.distance_to(s.position) < _hit_r + 6.0:
			s.take_damage(damage)
			_boom(false)
			return
	if position.y <= 0.5:
		queue_free()


## Fase balística (la comparten bomba y la primera parte del Exocet).
func _step_ballistic(delta: float) -> void:
	vel.y -= _gravity * delta
	position += vel * delta


func _step_exocet(delta: float) -> void:
	if not _ignited:
		_ignite_t -= delta
		_step_ballistic(delta)       # cae como bomba
		if _ignite_t <= 0.0:
			_ignite()
	else:
		if target != null and is_instance_valid(target) and _target_alive():
			var tp: Vector3 = target.position + Vector3(0, 3, 0)
			var dir := (tp - position).normalized()
			vel = vel.lerp(dir * _cruise, _turn * delta)
		position += vel * delta


func _ignite() -> void:
	_ignited = true
	var dir := Vector3(vel.x, 0.05, vel.z).normalized()
	if target != null and is_instance_valid(target):
		dir = (target.position + Vector3(0, 3, 0) - position).normalized()
	vel = dir * _cruise
	if _trail != null:
		_trail.emitting = true
	if _mat != null:
		_mat.emission_energy_multiplier = 5.0


func _hit_ground_or_ships() -> void:
	if position.y <= 0.5:
		position.y = 1.0
		_boom(kind == "exocet")
		return
	for s in get_tree().get_nodes_in_group("enemy_ships"):
		if s.is_alive() and position.distance_to(s.position) < _hit_r + 6.0:
			s.take_damage(damage)
			_boom(kind == "exocet")
			return


func _target_alive() -> bool:
	if target.has_method("is_alive"):
		return target.is_alive()
	return true


func _step_aa(delta: float) -> void:
	# EMCON: el misil pierde el lock y sigue derecho (se "apaga").
	if target != null and is_instance_valid(target) and target.is_emcon():
		_lost = true
	if not _lost and target != null and is_instance_valid(target):
		var dir := (target.position - position).normalized()
		vel = vel.lerp(dir * vel.length(), _turn * delta)
	elif _lost:
		_set_color(Color(0.45, 0.5, 0.6))
	position += vel * delta
	if target != null and is_instance_valid(target) and position.distance_to(target.position) < _hit_r:
		EventBus.player_hit.emit(damage)
		_boom(false)
		return
	if position.y <= 0.5:
		queue_free()


func _boom(big: bool) -> void:
	if _combat != null and _combat.has_method("explosion"):
		_combat.explosion(position, 2.0 if big else 1.2)
	EventBus.impact.emit(position, big)
	queue_free()


func _build() -> void:
	var col := Color(1.0, 1.0, 0.6)   # cañón: chico y brillante
	var sz := 0.5
	var emit := true
	match kind:
		"aa":
			col = Color(1.0, 0.5, 0.3); sz = 0.7          # AA: naranja
		"exocet":
			col = Color(0.6, 1.0, 1.0); sz = 1.0          # Exocet: cian
		"bomb":
			col = Color(0.2, 0.22, 0.24); sz = 0.8; emit = false  # bomba: cuerpo oscuro
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(sz * 2.2, sz, sz)
	mi.mesh = bm
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = col
	_mat.emission_enabled = emit
	_mat.emission = col
	_mat.emission_energy_multiplier = 3.0 if emit else 0.0
	_mat.roughness = 0.6
	mi.material_override = _mat
	add_child(mi)

	# Estela del Exocet (se enciende al ignitar).
	if kind == "exocet":
		_trail = CPUParticles3D.new()
		_trail.local_coords = false
		_trail.amount = 28
		_trail.lifetime = 0.8
		_trail.emitting = false
		_trail.direction = Vector3.ZERO
		_trail.spread = 8.0
		_trail.gravity = Vector3.ZERO
		_trail.initial_velocity_min = 1.0
		_trail.initial_velocity_max = 4.0
		var sm := SphereMesh.new()
		sm.radius = 0.35
		sm.height = 0.7
		_trail.mesh = sm
		var tm := StandardMaterial3D.new()
		tm.albedo_color = Color(0.9, 0.95, 1.0, 0.7)
		tm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_trail.mesh.surface_set_material(0, tm)
		add_child(_trail)


func _set_color(c: Color) -> void:
	if _mat != null:
		_mat.albedo_color = c
		_mat.emission = c
