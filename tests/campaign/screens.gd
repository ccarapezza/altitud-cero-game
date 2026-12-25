extends Node
## Capturas para revisar arte. Pasar una carpeta existente después de --.
## Con --airframe después de la carpeta se generan sólo las vistas del A-4B.
## --pintura encuadra las marcas de Trueno por ambas bandas y desde atrás.
## --pintura --giro registra nueve segundos para buscar destellos en los bordes.
## La navegación y la física se prueban por separado en CampaignSmoke.
var game: Campaign
var folder: String

func _ready() -> void:
	folder = OS.get_cmdline_user_args()[0]
	game = preload("res://scenes/Campaign.tscn").instantiate()
	var args := OS.get_cmdline_user_args()
	if not args.has("--fichas") and not args.has("--pintura"):
		game.missions[0] = preload("res://data/campaign/observacion.tres")
	add_child(game)
	_capture.call_deferred()

func _shot(id: String) -> void:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var frame := get_viewport().get_texture().get_image()
	var moving := id.begins_with("giro-")
	var path := folder.path_join(id+(".jpg" if moving else ".png"))
	var error := frame.save_jpg(path,.99) if moving else frame.save_png(path)
	if error != OK:
		push_error("No se pudo guardar "+path)
		get_tree().quit(1)
	print(path,"  draws ",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))

func _capture() -> void:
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
	while game._crew_loader.loading() or (game.menu.sheet and game.menu.sheet.is_processing()):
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
