extends Node
## Prueba los mandos y el parte reales. Incluye un lanzamiento sobre el mar,
## un contacto inerte y la misma carga dentro de otra definición de campaña.
const OBSERVACION := preload("res://data/campaign/observacion.tres")
var game: Campaign
var failures := 0
var volleys := 0

func _ready() -> void:
	game = preload("res://scenes/Campaign.tscn").instantiate()
	game.missions[0] = OBSERVACION
	add_child(game)
	game.settings.assist = true
	game.settings.reduced = false
	EventBus.weapon_fired.connect(func(kind):
		if kind == &"bomb":
			volleys += 1)
	_test.call_deferred()

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("OK   " if ok else "FALLA   ",message)

func ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func key(code: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func pad(code: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _bombs() -> Array[Projectile]:
	var result: Array[Projectile] = []
	for node in game.run.get_children():
		if node is Projectile and node.kind == "bomb":
			result.append(node)
	return result

func _test() -> void:
	await ticks(5)
	var kit := OBSERVACION.airframe.loadout(&"trueno")
	check(kit.valid() and OBSERVACION.weapons().valid() and not OBSERVACION.airframe.loadout(&"inexistente"),"catálogo por avión")
	var bad := kit.duplicate() as WeaponLoadout
	bad.release_count = 4
	check(not bad.valid() and kit.release_count==3,"se rechaza una suelta mayor que la carga")
	var partial := kit.duplicate() as WeaponLoadout
	partial.release_count = 2
	var pair := Armament.new()
	var request := PilotIntent.new()
	var shell := Node3D.new()
	pair.equip(partial,shell,4.)
	pair.step(.01,request,Transform3D.IDENTITY,Vector3.ZERO,true)
	request.release_bombs = true
	for i in 8:
		pair.step(.01,request,Transform3D.IDENTITY,Vector3.ZERO,true)
	check(pair.bombs==1 and pair.mounts[0].visible,"otra configuración admite tandas sin repetir al mantener")
	var parked := Node3D.new()
	var remaining := partial.install(parked,pair.bombs)
	check(remaining.size()==1 and remaining[0].position==pair.mounts[0].position and parked.get_child_count()==2,
		"tras una suelta parcial se montan sólo el soporte y la bomba que quedó en su puesto")
	parked.free()
	request.release_bombs = false
	pair.step(.01,request,Transform3D.IDENTITY,Vector3.ZERO,true)
	request.release_bombs = true
	pair.step(.01,request,Transform3D.IDENTITY,Vector3.ZERO,true)
	check(pair.bombs==0 and not pair.mounts[0].visible,"la última tanda consume sólo el remanente")
	shell.free()
	game.choose(&"practice")
	check(game.menu.buttons[2].name==&"weapons","acceso al ejercicio desde el polígono")
	game.menu.buttons[2].grab_focus()
	game.menu.activate()
	await ticks(10)
	var r := game.run
	var player := r.player
	var arm := player.armament
	var other := r.wingman.armament
	var model := player.jet_exterior
	check(r.director.leg==Sortie.Leg.PRACTICE and arm.profile==kit and arm.rounds==200 and arm.bombs==3,"inicio sin cita y configuración completa")
	check(model.get_node("Depositos").visible and model.has_node("TER") and arm.mounts.size()==3 and
		other.mounts.size()==3 and arm!=other and arm.mounts[0]!=other.mounts[0],"soporte y depósitos, dos inventarios con mallas propias")
	check(r.hud.state.gun_rounds==200 and r.hud.state.store_capacity==3,"el tablero lee la carga")
	for i in 3:
		var mount := arm.mounts[i] as MeshInstance3D
		check(mount.visible and mount.position==kit.stations_m[i] and mount.mesh.get_surface_count()==1,"cuerpo %d en su puesto" % i)
	game._pause()
	key(KEY_B,true)
	key(KEY_F,true)
	await ticks(6)
	game.choose(&"resume")
	await ticks(12)
	check(arm.bombs==3 and arm.rounds==200 and volleys==0,"reanudar con B y F apretados no abre fuego")
	key(KEY_B,false)
	key(KEY_F,false)
	await ticks(5)
	key(KEY_F,true)
	await ticks(37)
	key(KEY_F,false)
	var before := arm.rounds
	await ticks(32)
	check(before<200 and before%2==0 and arm.rounds==before and r.director.weapons.rounds==200-before,"ráfaga doble sostenida y corte al soltar")
	r.camera.set_mode(FlightCamera.Mode.COCKPIT)
	key(KEY_SPACE,true)
	await ticks(9)
	check(r.camera.following and player._model.visible and not r.hud.state.in_cockpit and arm.bombs==3,
		"desde cabina se puede ver el soporte antes de soltar")
	key(KEY_B,true)
	await ticks(85)
	var flying := _bombs()
	var opened := flying.size()==3
	for item in flying:
		opened = opened and item.chute and item.chute.visible and item.chute.scale.y>.95
	check(opened and r.camera.following and r.hud.state.watching_load,"tres paracaídas y seguimiento opcional con Espacio")
	check(arm.bombs==0 and arm.mounts.all(func(m): return not m.visible) and
		model.get_node("TER").visible and model.get_node("Depositos").visible,"se vacía el adaptador y quedan los tanques")
	check(other.bombs==3 and other.rounds==200 and other.mounts[2].visible,"el numeral conserva su carga")
	key(KEY_SPACE,false)
	await ticks(8)
	check(not r.camera.following and r.hud.state.bombs==0 and r.hud.state.in_cockpit and not player._model.visible,
		"vuelve a la cabina y al contador del avión")
	await ticks(418)
	key(KEY_B,false)
	check(volleys==1 and r.director.weapons.splashes==3 and _bombs().is_empty(),"B sostenida consume una tanda y las tres tocan el oleaje")
	key(KEY_ENTER,true)
	key(KEY_ENTER,false)
	await ticks(8)
	check(game.result.get("weapons",{}).get("dropped")==3 and game.result.weapons.splashes==3 and
		game.result.weapons.rounds==200-before and game.result.wing_weapons.dropped==0 and game.menu.page==&"result","parte por piloto al terminar con Enter")
	var saved := game.result
	game.choose(&"retry")
	await ticks(10)
	r = game.run
	arm = r.player.armament
	check(arm.bombs==3 and arm.rounds==200 and arm.mounts[0].visible and r.director.weapons.rounds==0,"reintento con carga completa")
	pad(JOY_BUTTON_B,true)
	pad(JOY_BUTTON_B,false)
	await ticks(6)
	check(arm.bombs==3,"B del mando queda libre para el diálogo")
	pad(JOY_BUTTON_LEFT_SHOULDER,true)
	await ticks(2)
	pad(JOY_BUTTON_LEFT_SHOULDER,false)
	await ticks(4)
	var dropped := _bombs()
	check(dropped.size()==3 and arm.bombs==0 and volleys==2,"LB suelta el conjunto")
	var hull := r.merchant as DamageableShip
	if dropped.size()==3:
		# Desplazar un cuerpo de la prueba para cruzar un triángulo en el tick siguiente.
		dropped[0].position = hull.to_global(Vector3(44.,4.,-29.))
		dropped[0].vel = hull.basis.z.normalized()*1800.
	await ticks(5)
	check(r.director.weapons.bomb_hits==1 and r.director.weapons.detonations==0 and hull.damage==Vector3.ZERO
		and r.director.leg==Sortie.Leg.PRACTICE,"contacto inerte con la malla sin explosión, daño ni corte")
	pad(JOY_BUTTON_RIGHT_SHOULDER,true)
	await ticks(1110)
	pad(JOY_BUTTON_RIGHT_SHOULDER,false)
	await ticks(6)
	check(arm.rounds==0 and r.director.weapons.rounds==200 and r.hud.state.gun_rounds==0,"RB agota la dotación sin saldo negativo")
	pad(JOY_BUTTON_A,true)
	pad(JOY_BUTTON_A,false)
	await ticks(10)
	check(game.result.get("weapons",{}).get("bomb_hits")==1 and saved.weapons.bomb_hits==0,"A cierra el parte sin alterar el intento anterior")
	game.choose(&"home")
	check(game.mission==OBSERVACION and not game.run,"volver al menú restaura la misión seleccionada")
	await _campaign()
	game._dispose()
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+260
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	print("ArmamentSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)

func _campaign() -> void:
	var armed := OBSERVACION.duplicate() as MissionDef
	armed.loadout = &"trueno"
	armed.contact_rule = MissionDef.ContactRule.LIVE
	game.missions.append(armed)
	game.select_mission(game.missions.find(armed))
	game.choose(&"launch")
	await ticks(4)
	var r := game.run
	var p := r.player
	p.position.x = (armed.descent_at-8.)/p.tuning.meters_per_unit
	r.wingman.deploy()
	await ticks(14)
	key(KEY_F,true)
	key(KEY_B,true)
	await ticks(35)
	check(r.director.leg==Sortie.Leg.REFUEL and p.armament.rounds==200 and p.bombs_remaining()==3,"en la cita no se gasta munición")
	for i in 14000:
		if r.director.leg!=Sortie.Leg.REFUEL:
			break
		preload("res://tests/campaign/refuel_pilot.gd").steer(r)
		await get_tree().physics_frame
	await ticks(12)
	check(r.director.leg==Sortie.Leg.DESCENT and p.armament.rounds==200 and p.bombs_remaining()==3,"al desacoplar hay que soltar ambos mandos")
	key(KEY_F,false)
	key(KEY_B,false)
	await ticks(6)
	key(KEY_B,true)
	await ticks(3)
	key(KEY_B,false)
	var dropped := _bombs()
	check(dropped.size()==3 and p.bombs_remaining()==0,"otra salida admite la misma carga")
	var hull := r.merchant as DamageableShip
	if dropped.size()==3:
		dropped[1].position = hull.to_global(Vector3(44.,4.,-29.))
		dropped[1].vel = hull.basis.z.normalized()*1800.
	await ticks(8)
	check(r.director.weapons.bomb_hits==1 and r.director.weapons.detonations==1 and hull.damage.z>0.
		and r.director.leg==Sortie.Leg.DESCENT,"con daño habilitado el contacto tiene otra consecuencia")
	r.wingman.weapon_intent.fire = true
	await ticks(5)
	r.wingman.weapon_intent.fire = false
	check(r.wingman.armament.rounds==198 and r.director.wing_weapons.rounds==2 and r.director.weapons.rounds==0,
		"la orden del numeral produce su propio disparo y registro")
	game._play_film(armed.passage)
	await ticks(7)
	var pair: Array = game.film.stage.pair
	check(pair[0].get_node("TER").visible and not pair[0].has_node("BRP") and pair[1].get_node("BRP").visible,
		"en la elipsis el guía ya soltó y Dos conserva la carga")
	game._finish_film()
	await ticks(5)
	check(p.armament.bombs==0 and r.wingman.armament.bombs==3,"el corte conserva la carga de cada piloto")
	game._dispose()
	game.select_mission(0)
	game.choose(&"launch")
	await ticks(6)
	key(KEY_B,true)
	await ticks(3)
	key(KEY_B,false)
	check(game.run.player.bombs_remaining()==0 and not game.run.player.jet_exterior.has_node("TER")
		and _bombs().is_empty() and OBSERVACION.loadout==&"observacion","el tutorial mantiene su configuración original")
