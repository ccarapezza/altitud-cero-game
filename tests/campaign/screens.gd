extends Node
## Capturas para revisar arte. Pasar una carpeta existente después de --.
## Con --airframe después de la carpeta se generan sólo las vistas del A-4B.
## --pintura encuadra las marcas de Trueno por ambas bandas y desde atrás.
## --pintura --giro registra nueve segundos para buscar destellos en los bordes.
## --sue recorre la portada, las vistas de identificación y el vuelo de la segunda misión.
## --sue --giro registra 13 s del vuelo de prueba con los mandos asistidos.
## --hercules muestra ambos cisternas en sus respectivas misiones.
## La navegación y la física se prueban por separado en CampaignSmoke.
var game: Campaign
var folder: String

func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	folder = args[0]
	if args.has("--hercules"):
		_hercules.call_deferred()
		return
	game = preload("res://scenes/Campaign.tscn").instantiate()
	if not args.has("--fichas") and not args.has("--pintura") and not args.has("--sue"):
		game.missions[0] = preload("res://data/campaign/observacion.tres")
	add_child(game)
	_capture.call_deferred()

func _shot(id: String) -> void:
	await get_tree().process_frame
	await _save_frame(id)

func _save_frame(id: String) -> void:
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var path := folder.path_join(id)
	var error: Error
	if id.begins_with("giro-"):
		path += ".jpg"
		error = frame.save_jpg(path,.99)
	elif id.begins_with("kc130-"):
		path += ".webp"
		error = frame.save_webp(path,true,.95)
	else:
		path += ".png"
		error = frame.save_png(path)
	if error != OK:
		push_error("No se pudo guardar "+path)
		get_tree().quit(1)
	print(path,"  draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _capture() -> void:
	if OS.get_cmdline_user_args().has("--sue"):
		await _etendard()
		await _finish()
		return
	if OS.get_cmdline_user_args().has("--pintura"):
		await _paintwork()
		await _finish()
		return
	if OS.get_cmdline_user_args().has("--fichas"):
		game.choose(&"brief")
		var sheet := game.menu.sheet
		for i in sheet.views.size():
			if i>0:
				sheet.next_view()
			await _settle()
			await _shot("ficha-%s-%d" % [game.mission.airframe.id,i+1])
		await get_tree().process_frame
		_close_game()
		await _finish()
		return
	if OS.get_cmdline_user_args().has("--armamento"):
		await _weapons()
		await _finish()
		return
	if OS.get_cmdline_user_args().has("--airframe"):
		await _airframe()
		await _finish()
		return
	await _shot("home")
	game.choose(&"brief")
	await _settle()
	await _shot("brief")
	game.choose(&"help")
	await _shot("help")
	game.choose(&"back")
	game.choose(&"launch")
	var run := game.run
	run.player.set_physics_process(false)
	run.wingman.set_physics_process(false)
	run.director.set_physics_process(false)
	run.director.distance_m = run.director.definition.vessel_at
	run.director.transmission.emit(&"llamada")
	for i in 12:
		await get_tree().process_frame
	await _shot("entry")
	run.player.reset_state(Vector3(run.merchant.position.x-235,19,0),Basis(Vector3.RIGHT,.17),45,.5,.63)
	run.wingman.deploy()
	run.director.leg = Sortie.Leg.WAIT
	run.director.distance_m = 940
	run.director.transmission.emit(&"repetir")
	for i in 12:
		await get_tree().process_frame
	await _shot("fly")
	run.director.leg = Sortie.Leg.IDENTIFY
	run.director.sight = 1.
	await _shot("report")
	run.camera.set_mode(FlightCamera.Mode.COCKPIT)
	await _shot("cockpit")
	game._pause()
	await _shot("pause")
	game.choose(&"settings")
	await _shot("settings")
	game.choose(&"back")
	game.choose(&"resume")
	run.director.respond(true)
	run.director.elapsed = 146.0
	run.director._finish(&"completa")
	await get_tree().process_frame
	await _shot("result")
	game.choose(&"archive")
	await _shot("archive")
	game.choose(&"voices")
	await _shot("parca")
	game.choose(&"next_memory")
	await _shot("voices")
	game.choose(&"home")
	game.choose(&"practice")
	await _shot("practice")
	_close_game()
	var training := preload("res://scenes/Training.tscn").instantiate()
	add_child(training)
	await _shot("training")
	training.queue_free()
	await _finish()

func _detail(id: String, offset: Vector3, center: Vector3, fov: float) -> void:
	var cam := game.south.cover_camera
	var origin := game.south.showcase.position
	cam.fov = fov
	cam.position = origin + offset
	cam.look_at(origin + center)
	await _shot(id)

func _hercules() -> void:
	const Tutor := preload("res://tests/campaign/refuel_pilot.gd")
	game = preload("res://tests/Reabastecimiento.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	await _wait_frames(2)
	get_viewport().disable_3d = true
	for i in 9800:
		if game.run.tanker:
			Tutor.steer(game.run)
			if game.run.director.refueling.contact_s >= 5.:
				break
		await get_tree().physics_frame
	if not game.run.tanker or game.run.director.refueling.contact_s < 5.:
		push_error("Trueno no llegó a la transferencia.")
		get_tree().quit(1)
		return
	get_viewport().disable_3d = false
	await _wait_frames(5)
	await _shot("kc130-contacto")
	await _cisterna()
	_close_game()
	await _wait_frames(2)
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	game.choose(&"sheffield")
	game.choose(&"plan")
	await _wait_frames(5)
	game._finish_film()
	var n := game.run.naval
	n.player.landing.set_airborne()
	n._rendezvous()
	game._finish_film()
	await _wait_frames(5)
	await _cisterna()
	_close_game()
	await _finish()

func _cisterna() -> void:
	var stage := game.run.tanker
	var id := stage.flight.profile.registration.to_lower().replace("-","")
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var mask := get_viewport().canvas_cull_mask
	get_viewport().canvas_cull_mask = 0
	var cam := Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.environment = game.run.camera.environment
	cam.far = game.run.camera.far
	cam.near = .025
	cam.fov = 25.
	game.run.add_child(cam)
	cam.make_current()
	# Todas las vistas de inspección se definen en metros locales del cisterna.
	await _kc_detail(cam,stage,id+"-derecha",Vector3(39,13,34),Vector3(0,1,3.82))
	await _kc_detail(cam,stage,id+"-cabina",Vector3(19,1.1,16.7),Vector3(8.7,.1,0))
	await _kc_detail(cam,stage,id+"-morro",Vector3(19,-.46,-16.7),Vector3(8.77,.1,0))
	if id == "tc70":
		await _kc_detail(cam,stage,id+"-formacion",Vector3(-78,-3.1,54),Vector3(-17.28,0,4))
		await _kc_detail(cam,stage,id+"-barquilla",Vector3(-13,-.96,16.74),Vector3(-3,1,13.82))
	get_viewport().canvas_cull_mask = mask

func _kc_detail(cam: Camera3D, stage: RefuelStage, id: String, offset: Vector3, at: Vector3) -> void:
	cam.look_at_from_position(stage.to_global(offset),stage.to_global(at),Vector3.UP)
	await _wait_frames(4)
	await _shot("kc130-"+id)

func _etendard() -> void:
	# El foco de la segunda opción debe presentar el mismo avión que la ficha.
	await _wait_frames(3)
	game.menu.buttons[1].grab_focus()
	await _wait_frames(6)
	if OS.get_cmdline_user_args().has("--giro"):
		await _flight_demo()
		game._dispose()
		_close_game()
		return
	await _shot("sue-menu")
	game.menu.activate()
	await _settle()
	await _shot("sue-sistemas")
	game.menu.sheet.next_view()
	await _settle()
	await _shot("sue-carga")
	game.choose(&"back")
	game.menu.hide()
	game.south.set_process(false)
	var jet := game.south.showcase as JetExterior
	jet.rotation = Vector3.ZERO
	jet.power = .61
	game.south.daylight.rotation_degrees = Vector3(-33,-47,0)
	await _detail("sue-estribor",Vector3(.2,.62,6.23),Vector3(0,.13,0),23.)
	await _detail("sue-deriva",Vector3(-2.23,.75,1.69),Vector3(-1.26,.34,0),37.)
	await _detail("sue-frente",Vector3(4.52,.11,2.04),Vector3(.11,-.04,0),29.)
	await _detail("sue-tobera",Vector3(-3.05,.46,.63),Vector3(-1.42,.14,0),30.)
	await _detail("sue-arriba",Vector3(-2.51,4.65,2.31),Vector3(-.28,0,0),34.)
	game.south.daylight.rotation_degrees = Vector3(-36,133,0)
	await _detail("sue-babor",Vector3(2.75,1.39,-4.14),Vector3(.26,.12,0),29.)
	await _detail("sue-cabina",Vector3(1.88,.58,-1.47),Vector3(1.082,.023,0),37.)
	await _detail("sue-vientre",Vector3(2.25,-4.87,-2.43),Vector3(-.215,0,0),32.)
	jet.set_numeral()
	await _detail("sue-numeral",Vector3(.9,-2.86,-4.89),Vector3(.11,-.2,0),25.)
	game.south.daylight.rotation_degrees = Vector3(-42,-60,0)
	game.south.set_process(true)
	game.choose(&"sue_prueba")
	game.choose(&"launch")
	await _wait_frames(41)
	await _shot("sue-vuelo")
	game.run.camera.set_mode(FlightCamera.Mode.COCKPIT)
	await _wait_frames(21)
	await _shot("sue-interior")
	game._dispose()
	_close_game()

func _flight_demo() -> void:
	game.settings.merge({&"assist":true,&"invert":false,&"reduced":false},true)
	game.menu.activate()
	game.choose(&"launch")
	var run := game.run
	var camera := Camera3D.new()
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.far = run.camera.far
	run.add_child(camera)
	camera.make_current()
	run.hud.hide()
	await _wait_frames(12)
	for frame in 390:
		match frame:
			115: Input.action_press(&"throttle_up")
			143:
				run.camera.make_current()
				camera.queue_free()
				run.hud.show()
				Input.action_press(&"roll_right")
			161: Input.action_press(&"pitch_down",.46)
			163: Input.action_release(&"roll_right")
			171: Input.action_release(&"throttle_up")
			205: Input.action_release(&"pitch_down")
			229: run.camera.set_mode(FlightCamera.Mode.COCKPIT)
			238: Input.action_press(&"roll_left",.77)
			250: Input.action_press(&"pitch_down",.42)
			257: Input.action_release(&"roll_left")
			292: Input.action_release(&"pitch_down")
			306: run.camera.set_mode(FlightCamera.Mode.CHASE)
			328: Input.action_press(&"roll_right",.64)
			342: Input.action_release(&"roll_right")
		await get_tree().process_frame
		if frame<143:
			var t := frame/142.
			var u := lerpf(t,smoothstep(0.,1.,t),.65)
			var angle := lerpf(.87,2.55,u)
			var pose := run.player.view_transform()
			camera.position = pose*Vector3(4.94*cos(angle),lerpf(-.27,1.92,u),4.94*sin(angle))
			camera.look_at(pose*Vector3(lerpf(.38,-.38,u),.04,0),pose.basis.y)
			camera.fov = 28.+2.7*u
		await _save_frame("giro-%03d" % frame)

func _paintwork() -> void:
	game.menu.hide()
	game.south.set_process(false)
	var jet := game.south.showcase as JetExterior
	var roster := game.mission.roster
	jet.rotation = Vector3.ZERO
	jet.power = 0.
	if OS.get_cmdline_user_args().has("--giro"):
		jet.assign(roster.aircraft(0))
		game.south.daylight.rotation_degrees = Vector3(-33.,-64.,0.)
		await _wait_frames(6)
		for frame in 270:
			var t := frame/269.
			var u := lerpf(t,smoothstep(0.,1.,t),.58)
			var angle := lerpf(1.21,-1.24,u)
			var high := pow(sin(PI*u),2.)
			var center := Vector3(-1.04+.52*high,.323-.16*high,0.)
			var radius := 1.81+2.18*high
			var camera := center + Vector3(-radius*cos(angle),.29+1.04*high,radius*sin(angle))
			await _detail("giro-%03d" % frame,camera,center,30.)
		await get_tree().process_frame
		_close_game()
		return
	for i in 4:
		var post := roster.aircraft(i)
		jet.assign(post)
		var side := -1. if i%2==0 else 1.
		game.south.daylight.rotation_degrees = Vector3(-34.,-23. if side>0 else 157.,0.)
		await _detail(post.registration,Vector3(.07,.54,5.1*side),Vector3(.07,.18,0.),22.)
		if i==0:
			await _detail("proa",Vector3(1.41,.24,-1.42),Vector3(.93,.08,0.),24.)
			await _detail("panza",Vector3(-1.25,-2.31,-.21),Vector3(-.61,0.,0.),44.)
		if i==1:
			await _detail("deriva",Vector3(-1.68,.59,1.48),Vector3(-1.04,.33,0.),33.)
			await _detail("bordes",Vector3(-2.66,.66,.38),Vector3(-1.06,.29,0.),34.)
			await _detail("seguimiento",Vector3(-5.12,1.64,.16),Vector3(-.4,.16,0.),22.)
	game.choose(&"brief")
	game.choose(&"plan")
	while game._plan_requested:
		await get_tree().process_frame
	var film := game.film
	film.set_paused(true)
	film.radio.get_parent().hide()
	film.camera.attributes = null
	film.camera.fov = 31.
	for i in 2:
		var at := Vector3(3.19,1.23,0.)+Vector3(-4.,0.,-9.)*i
		film.camera.position = at + Vector3(.44,.28,(-1. if i==0 else 1.)*2.54)
		film.camera.look_at(at)
		await _wait_frames(4)
		await _shot("tren-"+roster.aircraft(i).registration)
	await get_tree().process_frame
	film.stop()
	_close_game()

func _airframe() -> void:
	game.menu.hide()
	game.south.set_process(false)
	var plane := game.south.showcase as JetExterior
	plane.rotation = Vector3(.19,-.025,.05)
	await _detail("a4b",Vector3(2.63,.82,3.57),Vector3(0,.165,0),28.)
	await _detail("cupula",Vector3(1.41,.4,-.82),Vector3(.728,.201,0),20.)
	await _detail("tobera",Vector3(-3.08,.56,1.89),Vector3(-.64,.205,0),29.)
	var light := game.south.daylight
	var previous := light.rotation
	light.rotation_degrees = Vector3(-20,-38,0)
	await _detail("toma",Vector3(1.93,.6,1.54),Vector3(.489,.139,0),24.)
	light.rotation = previous
	plane.rotation = Vector3.ZERO
	await _detail("planta",Vector3(0,4.5,.01),Vector3(0,.1,0),32.)
	for percent in [0,50,100]:
		plane.power = percent / 100.
		await _detail("motor%d" % percent,Vector3(-2.55,.164,.356),Vector3(-1.305,.035,0),21.)
	_close_game()

func _settle() -> void:
	while game._preparing() or (game.menu.sheet and game.menu.sheet.is_processing()):
		await get_tree().process_frame

func _close_game() -> void:
	game.music.stop()
	game.click.stop()
	remove_child(game)
	game.queue_free()

func _finish() -> void:
	var drain := Time.get_ticks_msec()+220
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	get_tree().quit()

## Captura a 30 fps. Todos los desplazamientos y disparos pasan por el vuelo real.
func _weapons() -> void:
	game.choose(&"practice")
	game.menu.buttons[2].grab_focus()
	await _shot("practica")
	await _wait_frames(37)
	game.menu.activate()
	var r := game.run
	await _wait_frames(30)
	await _shot("inicio")
	Input.action_press(&"campaign_cannon")
	await _wait_frames(11)
	await _shot("rafaga")
	await _wait_frames(14)
	Input.action_release(&"campaign_cannon")
	await _wait_frames(18)
	r.camera.set_mode(FlightCamera.Mode.COCKPIT)
	await _wait_frames(29)
	Input.action_press(&"campaign_cannon")
	await _wait_frames(13)
	await _shot("cabina")
	await _wait_frames(8)
	Input.action_release(&"campaign_cannon")
	await _wait_frames(26)
	r.camera.set_mode(FlightCamera.Mode.CHASE)
	await _wait_frames(34)
	Input.action_press(&"observe_contact")
	await _wait_frames(21)
	await _shot("soporte")
	await _wait_frames(29)
	Input.action_press(&"campaign_bomb")
	await _wait_frames(4)
	await _shot("suelta")
	Input.action_release(&"campaign_bomb")
	await _wait_frames(21)
	await _shot("frenado")
	await _wait_frames(54)
	await _shot("caida")
	for i in 100:
		if r.director.weapons.splashes:
			break
		await get_tree().process_frame
	await _wait_frames(9)
	await _shot("agua")
	await _wait_frames(23)
	Input.action_release(&"observe_contact")
	await _wait_frames(50)
	await _shot("vacio")
	r.director.end_exercise()
	await _wait_frames(5)
	await _shot("parte")
	await _wait_frames(59)
	_close_game()

func _wait_frames(count: int) -> void:
	for i in count:
		await get_tree().process_frame
