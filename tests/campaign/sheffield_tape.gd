extends Node
## Vuelo de control con el mismo piloto que la prueba de regresión. Genera
## un registro acelerado sin modificar la frecuencia de integración del avión.
const Pilot := preload("res://tests/campaign/sheffield_pilot.gd")
var game: Campaign
var output: String
var index := 0
var manual := false

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	output = args[0]
	manual = args.has("--manual")
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	game.settings.assist = not manual
	game.settings.reduced = manual
	game.settings.volume = 0 if manual else 75
	game.settings.subtitles = true
	game._apply()
	_record.call_deferred()

func _frame() -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var path := output.path_join("frame-%04d.jpg" % index)
	if get_viewport().get_texture().get_image().save_jpg(path,.91)!=OK:
		get_tree().quit(1)
	index += 1

func _measure(id: String) -> void:
	for i in 14:
		await get_tree().process_frame
	var start := Time.get_ticks_usec()
	for i in 90:
		await get_tree().process_frame
	print(id," · ms por cuadro ",snappedf((Time.get_ticks_usec()-start)/90000.,.01))

func _lesson() -> void:
	game.choose(&"sheffield")
	game.choose(&"plan")
	var desk := game.film.desk
	while not desk.visible:
		game.film._next()
	for i in 660:
		match i:
			105,366: desk._send(&"radar_emit")
			284: desk._send(&"section_call")
			523: Input.action_press(&"cursor_right")
			538:
				Input.action_release(&"cursor_right")
				Input.action_press(&"cursor_up")
			557: Input.action_release(&"cursor_up")
			581: desk._send(&"designate")
		await _frame()
	print("Práctica · marca ",desk.instrument.selected," · ",index," cuadros")
	var ok := desk.graduated
	game._finish_film(true)
	await _finish(0 if ok else 1)

func _record() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_R
	Bindings.observe(key)
	if OS.get_cmdline_user_args().has("--lesson"):
		await _lesson()
		return
	game.choose(&"sue_prueba")
	game.choose(&"launch")
	await _measure("Ensayo libre")
	game._dispose()
	game._home()
	game.choose(&"sheffield")
	game.choose(&"plan")
	for i in game.film.sequence.shots.size():
		for k in 20:
			await _frame()
		game.film._next()
	var run := game.run
	var pilot := Pilot.new(run,not manual)
	var n := run.naval
	for node: Node in [run,run.player,run.wingman,n]:
		node.set_physics_process(false)
	await _measure("Cabecera")
	var last := -1
	var capture := 0
	while n.leg != Sortie.Leg.DONE and pilot.tick<90000 and index<1750:
		if game.film:
			# Conservar una muestra de la transición aunque se abrevie el cruce.
			for k in 30:
				await _frame()
			game._finish_film()
		if n.leg!=last:
			last = n.leg
			print("Cuadro ",index," · ",Sortie.Leg.keys()[last]," · ",roundi(n.elapsed)," s")
			if n.leg==Sortie.Leg.SEARCH:
				run.camera.set_mode(FlightCamera.Mode.COCKPIT)
				await _measure("Búsqueda")
				n.command(&"scope_zoom")
			if n.leg==Sortie.Leg.RETURN:
				run.camera.go_chase()
		var ticks := 80
		if n.leg==Sortie.Leg.SEARCH:
			ticks = 14
		if n.leg==Sortie.Leg.RETURN and capture < 40:
			capture += 1
			ticks = 14
		for i in ticks:
			pilot.step()
			if n.leg!=last or game.film:
				break
		if n.leg!=Sortie.Leg.DONE:
			await _frame()
	print("Resultado ",game.result)
	await get_tree().process_frame
	while game.film:
		for k in 47:
			await _frame()
		game.film._next()
	for k in 48:
		await _frame()
	print("Fin · ",index," cuadros")
	await _finish(0)

func _finish(code: int) -> void:
	game.music.stop()
	game.click.stop()
	game.queue_free()
	var drain := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	get_tree().quit(code)
