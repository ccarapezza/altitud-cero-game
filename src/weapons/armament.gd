class_name Armament
extends RefCounted
## Una instancia por piloto. Las órdenes se procesan a tick fijo. El escenario
## recibe los lanzamientos en su propio marco y decide qué pueden alcanzar.
signal launched(kind: StringName, origin: Vector3, velocity: Vector3, target: Node3D, damage: float)
signal fired(kind: StringName, count: int)

var profile: WeaponLoadout
var carrier: Node3D
var bombs := 0
var rounds := 0
var missiles := 0
var mounts: Array[Node3D] = []
var _cooldown := 0.
var _meters := 1.
var _wait_gun := true
var _wait_release := true
var _wait_missile := true

func equip(kit: WeaponLoadout, model: Node3D, meters: float) -> void:
	assert(not profile and kit.valid() and meters > 0.)
	profile = kit
	carrier = model
	_meters = meters
	mounts = kit.install(model)
	rearm()

func rearm(missile_stock := -1) -> void:
	rounds = profile.rounds_per_gun * profile.muzzles_m.size()
	missiles = profile.missiles if missile_stock < 0 else missile_stock
	profile.show_missile(carrier,missiles > 0)
	bombs = mounts.size()
	for item in mounts:
		item.show()
	_cooldown = 0.
	safe()

## Después de una pausa, un corte o una inhibición hay que soltar cada mando.
func separate_missile() -> void:
	if missiles > 0:
		missiles -= 1
		profile.show_missile(carrier,missiles>0)
		fired.emit(&"exocet",1)

func safe() -> void:
	_wait_gun = true
	_wait_release = true
	_wait_missile = true

func step(delta: float, intent: PilotIntent, pose: Transform3D, velocity: Vector3,
		enabled: bool, multiplier := 1., lock: Node3D = null) -> void:
	_cooldown = maxf(0., _cooldown - delta)
	if not enabled:
		# La última muestra inhibida distingue un mando sostenido de un
		# gesto nuevo justo al terminar la cita.
		_wait_gun = intent.fire
		_wait_release = intent.release_bombs
		_wait_missile = intent.launch_missile
		return
	var data := profile.tuning
	if not intent.fire:
		_wait_gun = false
	elif not _wait_gun and _cooldown <= 0. and rounds != 0:
		_cooldown = data.cannon_cd
		var ports := profile.muzzles_m
		if rounds > 0:
			rounds -= ports.size()
		for point in ports:
			launched.emit(&"cannon",pose*(point/_meters),pose.basis.x*data.cannon_speed,null,data.cannon_damage*multiplier)
		fired.emit(&"cannon",ports.size())
	if not intent.release_bombs:
		_wait_release = false
	elif not _wait_release and bombs > 0:
		_wait_release = true
		var count := mini(bombs,profile.release_count)
		for i in count:
			bombs -= 1
			mounts[bombs].hide()
			var pos := pose * (profile.stations_m[bombs]/_meters)
			launched.emit(&"bomb",pos,velocity,null,data.bomb_damage*multiplier)
		fired.emit(&"bomb",count)
	if not intent.launch_missile:
		_wait_missile = false
	elif not _wait_missile:
		_wait_missile = true
		if missiles > 0 and is_instance_valid(lock):
			missiles -= 1
			launched.emit(&"exocet",pose.origin+pose.basis.x*4.+Vector3.DOWN,velocity,lock,data.exocet_damage*multiplier)
			fired.emit(&"exocet",1)
