extends SceneTree
## Láminas para armamento.html, fuera del juego y de la importación normal.
## Con el proyecto importado y GPU disponible, desde la raíz
## godot --script res://docs/estudio/lamina_trueno.gd -- "$PWD/docs/estudio"
## El soporte y las cargas son formas de referencia visual, sin lógica de vuelo.

const SIZE := Vector2i(1920, 864)
var view := SubViewport.new()
var camera := Camera3D.new()
const KIT := preload("res://data/weapons/trueno.tres")

func _initialize() -> void:
	_render.call_deferred()

func _light(from: Vector3, tint: Color, energy: float, shadows := false) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 45.
	view.add_child(lamp)
	lamp.look_at_from_position(from, Vector3.ZERO)

func _render() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=1 or not DirAccess.dir_exists_absolute(args[0]):
		push_error("Indicá la carpeta de destino después de --")
		quit(1)
		return
	view.size = SIZE
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#cddce4")
	env.ambient_light_energy = .44
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	view.add_child(camera)
	camera.environment = env
	_light(Vector3(4.,-3.,-5.), Color("#ffedd3"), 1.03, true)
	_light(Vector3(-3.,3.,-1.), Color("#d6efff"), 1.35)
	_light(Vector3(4.,2.,5.), Color("#ffedc8"), .94)
	var plane := preload("res://scenes/A4B.tscn").instantiate()
	view.add_child(plane)
	var stores := KIT.install(plane)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	for angle: String in ["frente", "perfil"]:
		var front := angle == "frente"
		var center := Vector3(0.,.20,0.) if front else Vector3(.58,.0,0.)
		camera.size = 4.48 if front else 6.3
		camera.look_at_from_position(Vector3(20.,-3.35,0.) if front else Vector3(11.,-7.,20.), center)
		for full in [true,false]:
			for store in stores:
				store.visible = full
			for i in 5:
				await RenderingServer.frame_post_draw
			var file := "trueno-%s-%s.webp" % [angle, "carga" if full else "vacio"]
			if view.get_texture().get_image().save_webp(args[0].path_join(file), true, .94) != OK:
				quit(1)
				return
	quit()
