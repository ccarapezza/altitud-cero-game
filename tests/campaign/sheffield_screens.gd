extends Node
## Capturas del juego real. Pasar un directorio después de --.
var game: Campaign
var output: String

func _ready() -> void:
	output = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_show.call_deferred()

func _shot(id: String) -> void:
	for n in (36 if game.menu.sheet else 18 if game.film else 5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_webp(output.path_join("sheffield-"+id+".webp"),true,.94)
	print("Captura ",id," ",image.get_size())

func _keyboard() -> InputEventKey:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_W
	key.pressed = true
	return key

func _show() -> void:
	Bindings.observe(_keyboard())
	await _shot("menu")
	game.choose(&"sheffield")
	await _shot("ficha")
	game.choose(&"cards")
	var deck := game.menu.deck
	for i in deck.book.cards.size():
		deck.select(i)
		deck._age = 2.9
		await _shot("agave-%02d" % (i+1))
	deck.loading = true
	deck.progress = .65
	deck.select(1)
	await _shot("carga")
	game.choose(&"back")
	game.choose(&"help")
	await _shot("ayuda")
	game.choose(&"back")
	game.choose(&"plan")
	await _shot("explorador")
	game.film._next()
	await _shot("neptune")
	game.film._next()
	game.film._next()
	await _shot("mesa")
	game.film._next()
	await _shot("ensayo")
	var desk := game.film.desk
	desk._send(&"radar_emit")
	desk.instrument.tick(4.,true,true)
	await _shot("mesa-vacio")
	desk._send(&"section_call")
	desk._send(&"radar_emit")
	desk.instrument.tick(4.,true,true)
	await _shot("mesa-eco")
	desk.instrument.cursor = Vector2(.42,-.52)
	desk._send(&"designate")
	await _shot("mesa-marca")
	game._finish_film()
	await _shot("pista")
	var n := game.run.naval
	n.player.landing.set_airborne()
	n._rendezvous()
	await _shot("ascenso")
	game._finish_film()
	for t in 2100:
		n.player.step(1./120.)
		n.wing._physics_process(1./120.)
		n._physics_process(1./120.)
	await _shot("cita")
	game.run.tanker.queue_free()
	game.run.camera.refueling = null
	n.refueling.release(n.player)
	game.run.stage.lead.probe.hide()
	game.run.stage.second.probe.hide()
	n._change(Sortie.Leg.DESCENT)
	n.transmission.emit(&"update")
	await _shot("actualizacion")
	game.run.radio.clear()
	n._reset(Vector3(7300,102,0),Basis.IDENTITY,195.,.5,.62)
	n.player.landing.set_airborne()
	n.begin_search()
	await _shot("subida")
	var meters := n.player.tuning.meters_per_unit
	n.player.position.y = 233./meters
	n.command(&"radar_emit")
	n.radar.tick(1.,true,true)
	await _shot("barrido")
	n.radar.tick(3.5,true,true)
	await _shot("vacio")
	n.player.position.y = 99./meters
	n.command(&"section_call")
	n.player.position.x += 950./meters
	n._search(.01,n.player.position*meters)
	await _shot("rasante")
	n.player.position.x += n.route.gap_m/meters
	n._search(.01,n.player.position*meters)
	n.player.position.y = 235./meters
	n.command(&"radar_emit")
	n.radar.tick(4.2,true,true)
	n.radar.cursor = Vector2(.42,-.52)
	await _shot("radar")
	n.command(&"designate")
	game.run.camera.set_mode(FlightCamera.Mode.COCKPIT)
	n.command(&"scope_zoom")
	await _shot("cabina")
	var event := InputEventJoypadButton.new()
	event.button_index = JOY_BUTTON_A
	event.pressed = true
	event.device = 2
	Bindings.observe(event)
	await _shot("mando")
	Bindings.observe(_keyboard())
	game.run.camera.set_mode(FlightCamera.Mode.CHASE)
	n._release(0)
	n._release(1)
	n.strike.impact = true
	n.begin_final()
	n.command(&"gear")
	n.command(&"flaps_more")
	n.command(&"flaps_more")
	n.player.position = Vector3(1120,23,0)
	n.player.reset_physics_interpolation()
	await _shot("final")
	n._finish(&"completa")
	await get_tree().process_frame
	await _shot("regreso")
	game._finish_film()
	game.film._shot_time = 3.
	game.film.radio._clock = 3.
	await _shot("puente")
	game.film._next()
	game.film._next()
	await _shot("ayuda-puente")
	game._finish_film()
	await _shot("parte")
	game.choose(&"retry")
	game.run.naval.begin_final()
	game.run.naval._finish(&"golpe")
	await get_tree().process_frame
	await _shot("reintento")
	game.choose(&"approach")
	game.run.naval._finish(&"completa")
	await get_tree().process_frame
	game._finish_film()
	await _shot("sin-lanzar")
	game.choose(&"retry")
	game.run.naval._release(0)
	game.run.naval.begin_final()
	game.run.naval._finish(&"completa")
	await get_tree().process_frame
	game._finish_film()
	await _shot("sin-impacto")
	game.click.stop()
	game.music.stop()
	game.queue_free()
	var drain := Time.get_ticks_msec()+350
	while Time.get_ticks_msec()<drain:
		await get_tree().process_frame
	get_tree().quit()
