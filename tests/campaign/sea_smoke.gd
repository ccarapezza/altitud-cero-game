extends Node
## La pasada libre se prueba desde el menú y sin tocar las preferencias guardadas.
var failures := 0

func _ready() -> void:
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	print("OK     " if ok else "FALLA  ", label)
	if not ok:
		failures += 1

func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		Input.parse_input_event(key)
	Input.flush_buffered_events()

func _frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame

func _grid(water: OceanSurface) -> void:
	var point := Vector2(165.,-22.)
	var h := water.height_m(point)
	var count := []
	for altitude: float in [5.,300.,1000.]:
		water.center_on(Vector3(56.,altitude/water.meters,33.))
		count.append(water.mesh.get_mesh_arrays()[Mesh.ARRAY_INDEX].size() / 3)
	_check(count == [86528,21632,5408], "presupuesto de triángulos en rasante, Trueno y polígono")
	_check(water.height_m(point) == h, "cambiar de centro y resolución conserva la fase en el mundo")
	water.advance(.62,0.)
	_check(absf(water.height_m(point)-h) > .01, "la superficie se desplaza con el tiempo")
	var before := _energy(water)
	water.advance(0.,1.)
	_check(_energy(water) > before*1.35, "aumenta el oleaje al entrar el chubasco")

func _energy(water: OceanSurface) -> float:
	var total := 0.
	for i in 128:
		var height := water.height_m(Vector2(i*5.4,i*1.9))
		total += height*height
	return total

func _run() -> void:
	var tree := get_tree()
	var game := preload("res://scenes/Campaign.tscn").instantiate() as Campaign
	tree.root.add_child(game)
	tree.current_scene = game
	game.settings = Campaign.DEFAULTS.duplicate()
	game._apply()
	await _frames(2)
	_grid(game.south.water)
	_check(not game.south.spray.visible, "la portada no emite spray")
	game.choose(&"launch")
	await _frames(3)
	_check(game.south.surface_rush == 0. and not game.south.spray.visible, "sin estela a 300 m")
	var jet := game.run.player
	jet.reset_state(Vector3.UP * 1.25,Basis.IDENTITY,45.,.5,.7)
	await _frames(20)
	var water := game.south.water
	var clock := water.clock
	# process_frame despierta antes de _process. Comparar con la pose enviada
	# al shader en el último cuadro completo, no con el siguiente tick físico.
	var pose: Vector3 = water.material.get_shader_parameter(&"aircraft_position") * water.meters
	var clearance := pose.y - water.height_m(Vector2(pose.x,pose.z))
	_check(absf(game.south.clearance_m-clearance) < .001 and game.south.spray.visible,
			"la pasada en Trueno mide la distancia a la ola")
	game._pause()
	await _frames(6)
	_check(water.clock == clock and game.run.sound.surf.stream_paused, "la pausa detiene el oleaje y el audio")
	game.choose(&"retry")
	await _frames(4)
	_check(not game.south.spray.visible and water.clock < clock, "reintentar limpia la pasada anterior")
	game._dispose()
	game._home()
	game.choose(&"practice")
	await _frames(2)
	_key(KEY_DOWN)
	await _frames(2)
	_check(game.menu.buttons[1].has_focus(),"la segunda opción es la pasada libre")
	_key(KEY_ENTER)
	await tree.scene_changed
	await _frames(2)
	var scene := tree.current_scene
	_check(scene.scene_file_path == "res://scenes/Rasante.tscn", "pasada accesible desde el polígono")
	var south: SouthAtlantic = scene._south
	var player: Aircraft = scene._pilot
	var camera: FlightCamera = scene._view
	var audio: FlightAudio = scene._sound
	var panel := scene.find_children("*","Hud",true,false)[0] as Hud
	south.reduce_motion = false
	camera.reduce_motion = false
	await _frames(9)
	var n := south.spray.multimesh.visible_instance_count
	_check(absf(player.altitude_m()-5.) < .1 and player.bombs_remaining() == 0, "inicio libre a cinco metros")
	_check(n > 0 and audio.surf.volume_db > -20. and south.spindrift > .5, "spray y sonido al ras")
	var first := south.spray.multimesh.get_instance_transform(0)
	await _frames(4)
	_check(first == south.spray.multimesh.get_instance_transform(0), "el agua levantada queda en el lugar de paso")
	_key(KEY_C)
	_key(KEY_H)
	await _frames(5)
	_check(camera.is_cockpit() and camera._glass.visible and not panel.visible, "gotas en cabina e instrumentos ocultables")
	south.reduce_motion = true
	camera.reduce_motion = true
	await _frames(4)
	_check(not camera._glass.visible and not south.spray.visible and south.surface_rush > .5,
			"reducir movimiento quita las partículas y conserva el aviso sonoro")
	south.reduce_motion = false
	camera.reduce_motion = false
	await _frames(120)
	_check(south.spray.multimesh.instance_count == SeaSpray.CAPACITY and
			south.spray.multimesh.visible_instance_count == SeaSpray.CAPACITY, "reciclado con memoria acotada")
	_key(KEY_ENTER)
	await _frames(3)
	_check(south.spray.multimesh.visible_instance_count < n, "Enter reinicia sin unir trayectorias")
	player.set_physics_process(false)
	player.velocity = Vector3.RIGHT*5.
	await _frames(65)
	_check(not south.spray.visible and south.surface_rush == 0. and audio.surf.volume_db < -60.,
			"baja velocidad al ras sin spray ni arrastre sonoro")
	_key(KEY_ESCAPE)
	await tree.scene_changed
	game = tree.current_scene as Campaign
	await _frames(18)
	_check(game and not game.south.spray.visible and tree.get_nodes_in_group("player").is_empty(),
			"salida de la pasada libre sin efectos residuales")
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+240
	while Time.get_ticks_msec() < drain:
		await tree.process_frame
	print("SeaSmoke: %d fallo(s)" % failures)
	tree.quit(0 if failures == 0 else 1)
