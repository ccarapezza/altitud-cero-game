extends Node
## Usa el controlador, los proyectiles y el parte reales durante una pasada manual.
var game: Campaign
var failures := 0
var lost := 0
var destroyed := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("OK   " if ok else "FALLA   ",message)

func _ready() -> void:
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	EventBus.mission_failed.connect(func(_why): lost += 1)
	EventBus.ship_destroyed.connect(func(_who): destroyed += 1)
	_test.call_deferred()

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _test() -> void:
	game.choose(&"practice")
	game.choose(&"observation")
	game.choose(&"launch")
	await _ticks(3)
	var ship := game.run.merchant as DamageableShip
	check(ship != null and ship.model.get_child_count() == 15,"piezas del Formosa")
	check(not ship.hit_segment(ship.to_global(Vector3(0,17,-20)),ship.to_global(Vector3(0,17,20)),1.),"espacio libre entre grúas")
	Input.action_press(&"campaign_cannon")
	await _ticks(3)
	Input.action_release(&"campaign_cannon")
	await _ticks(25)
	check(ship.damage == Vector3.ZERO and lost == 0,"disparar lejos no falla la salida")
	game.run.director.leg = Sortie.Leg.RETURN
	game.run.director.report = &"mercante"
	var shot := ship.to_global(Vector3(44,4,-100))
	var end := ship.to_global(Vector3(44,4,100))
	check(ship.hit_segment(shot,end,1.) and ship.damage.z == 1.,"impacto de proa a través del casco")
	check(game.run.director.leg == Sortie.Leg.DONE and lost == 1,"invalida incluso un informe enviado")
	await _ticks(510)
	check(game.result.get("outcome") == &"fuego_amigo" and not game.result.get("sunk",true),"parte de avería sin hundimiento")
	game.choose(&"retry")
	await _ticks(3)
	ship = game.run.merchant as DamageableShip
	check(ship.damage == Vector3.ZERO and not ship.destroyed,"nuevo intento intacto")
	# Pasar por la cita real para probar los proyectiles con el desplazamiento
	# de la ruta. Saltar al buque con la cita pendiente equivale a perderla.
	var run := game.run
	var plane := run.player
	run.controls.assisted = true
	run.controls.inverted = false
	plane.position.x = (run.definition.descent_at-12.)/plane.tuning.meters_per_unit
	run.wingman.deploy()
	await _ticks(18)
	for i in 14000:
		if not game.run or run.director.leg!=Sortie.Leg.REFUEL:
			break
		preload("res://tests/campaign/refuel_pilot.gd").steer(run)
		await get_tree().physics_frame
	var ready := is_instance_valid(run) and run.director.leg==Sortie.Leg.DESCENT and run.director.route_offset.x>0.
	check(ready,"tras reabastecer, el cañón vuelve a estar disponible en el tramo del Formosa")
	if not ready:
		get_tree().quit(1)
		return
	run.controls.assisted = false
	var start := ship.position+Vector3(-110.,7.5,0.)
	var path := Basis(Vector3.BACK,-.055)
	plane.reset_state(start,path,45.,.5,.8)
	plane.reset_state(start,Basis(Vector3.BACK,-.055-plane.aoa),45.,.5,.8)
	Input.action_press(&"campaign_cannon")
	await _ticks(210)
	Input.action_release(&"campaign_cannon")
	check(ship.destroyed and ship.flooding > 0. and ship.model.visible,"ráfaga de cañón y comienzo de inundación")
	check(lost == 2 and destroyed == 1,"un solo fallo por intento y una destrucción")
	await _ticks(950)
	check(game.result.get("sunk",false) and game.menu.page == &"result","hundimiento y parte de misión fallida")
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+240
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	print("FormosaSmoke: %d fallo(s)" % failures)
	get_tree().quit(1 if failures else 0)
