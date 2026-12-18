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
	_check(sqrt(before/128.) > 1.12,"mar de fondo con más de 1,12 m de altura cuadrática media")
	water.advance(0.,1.)
	_check(_energy(water) > before*1.35, "aumenta el oleaje al entrar el chubasco")

func _energy(water: OceanSurface) -> float:
	var total := 0.
	for i in 128:
		var height := water.height_m(Vector2(i*5.4,i*1.9))
		total += height*height
	return total

func _clouds(south: SouthAtlantic) -> void:
	var layer := south.cloud_layer
	var water := south.water
	var field := CloudLayer.FIELD
	_check(Vector3i(field.get_width(),field.get_height(),field.get_depth()) == Vector3i(192,192,24),
			"volumen de nubes importado con los 24 cortes")
	_check(layer.size.x <= 512 and layer.size.y <= 288 and layer.disable_3d,
			"la capa de nubes mantiene el límite de resolución sin renderizar otra escena 3D")
	south._follow(Transform3D.IDENTITY,0.,0.)
	var clear_base := layer.base_m
	var origin := layer.offset
	var shadow: Vector3 = water.material.get_shader_parameter(&"cloud_shadow")
	_check(clear_base > 300. and clear_base + CloudLayer.THICKNESS_M < 1000.,
			"Trueno empieza por debajo de las nubes y el polígono por encima")
	var moved := Transform3D(Basis.IDENTITY,Vector3(130,80,40))
	south._follow(moved,0.,0.)
	_check(layer.offset == origin,"las nubes no se desplazan al recentrar el océano")
	south._follow(moved,1.,0.)
	var drift: Vector3 = water.material.get_shader_parameter(&"cloud_shadow") - shadow
	_check((layer.offset - origin).is_equal_approx(-CloudLayer.WIND_MPS) and
			(Vector2(drift.x,drift.y)*CloudLayer.TILE_M + CloudLayer.WIND_MPS).length() < .002,
			"viento y sombra avanzan juntos en metros por segundo")
	south.squall(1.)
	south._follow(moved,0.,0.)
	_check(layer.base_m < 200. and layer.base_m > 5., "el chubasco baja la base y deja libre la pasada rasante")
	south.squall(0.)
	south._follow(moved,0.,0.)
	_check(layer.base_m == clear_base, "la base recupera su altura cuando aclara")

func _run() -> void:
	var tree := get_tree()
	var game := preload("res://scenes/Campaign.tscn").instantiate() as Campaign
	tree.root.add_child(game)
	tree.current_scene = game
	game.settings = Campaign.DEFAULTS.duplicate()
	game._apply()
	await _frames(2)
	_grid(game.south.water)
	_clouds(game.south)
	_check(not game.south.spray.visible, "la portada no emite spray")
	game.choose(&"launch")
	await _frames(3)
	_check(game.south.surface_rush == 0. and not game.south.spray.visible, "sin estela a 300 m")
	var jet := game.run.player
	jet.reset_state(Vector3.UP * 5.,Basis.IDENTITY,45.,.5,.7)
	await _frames(12)
	_check(game.south.spray.visible and game.south.spindrift > .025 and game.south.surface_rush > .35,
			"la estela, las gotas y el audio ya entran a 20 m")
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
	var clouds := game.south.cloud_layer
	var before_pause := clouds.offset
	game._pause()
	await _frames(6)
	_check(water.clock == clock and game.run.sound.surf.stream_paused, "la pausa detiene el oleaje y el audio")
	_check(clouds.offset == before_pause, "la pausa detiene el viento")
	game.choose(&"retry")
	await _frames(4)
	_check(not game.south.spray.visible and water.clock < clock, "reintentar limpia la pasada anterior")
	_check(clouds.offset.distance_to(CloudLayer.ORIGIN_M) < 2., "reintentar restablece los bancos iniciales")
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
	# A 2,20 m de altitud el vientre toca en el origen y pasa holgado 64 m más allá.
	var height := 2.2
	player.reset_state(Vector3.UP*height/south.water.meters,Basis.IDENTITY,45.,.5,.7)
	_check(player._touches_water(), "el vientre toca una cresta aunque el centro quede fuera del agua")
	player.reset_state(Vector3(64.,height,0.)/south.water.meters,Basis.IDENTITY,45.,.5,.7)
	_check(south.water.height_m(Vector2(64.,0.)) < 0. and not player._touches_water(),
			"a la misma altura se puede pasar sobre el seno de la ola")
	# El ala baja toca antes que el fuselaje, por encima del antiguo piso fijo.
	var tip := Vector3(-1.98,-.12,4.16)
	var attitude := Basis(Vector3.RIGHT,PI*.5)
	var crest := south.water.height_m(Vector2.ZERO)
	var center := Vector3.UP*(crest-.12) - attitude*tip
	player.reset_state(center / south.water.meters,attitude,45.,.5,.7)
	_check(player.altitude_m()>2.4 and player._touches_water(), "el ala en alabeo toca la ola antes que el centro")
	await _frames(5)
	var hit := south.impact
	_check(hit != null and player.water_impact and not player.visible and not south.spray.visible
			and audio.surf.stream_paused, "choque desde cabina sin superponer spray ni motor")
	if hit:
		var distance := hit.camera.position.length()
		await _frames(24)
		_check(hit.camera.current and hit.camera.position.length() > distance + 10.,
				"la cámara se retira mientras se separan las piezas")
	_key(KEY_ENTER)
	await _frames(4)
	_check(not south.impact and camera.current and camera.is_cockpit() and not panel.visible and player.visible
			and not player.water_impact and not audio.surf.stream_paused, "reinicio restaura cabina, HUD oculto y audio")
	south.reduce_motion = true
	player.reset_state(Vector3.DOWN,Basis.IDENTITY,45.,.5,.7)
	await _frames(3)
	_check(south.impact != null, "el impacto se puede repetir con movimiento reducido")
	if south.impact:
		var shot := south.impact.camera.transform
		await _frames(17)
		_check(shot == south.impact.camera.transform,"reducir movimiento fija el plano del impacto")
	_key(KEY_ENTER)
	await _frames(4)
	south.reduce_motion = false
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
