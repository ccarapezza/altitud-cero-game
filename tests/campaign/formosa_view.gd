extends Node3D
## F6 · Flechas para rodear, rueda para acercar, clic para disparar, R para reponer, B puente, P proa, H hélice.
var ocean := SouthAtlantic.new()
var ship: DamageableShip
var angle := .36
var elevation := .26
var distance := 151.
enum View { GENERAL, BRIDGE, BOW, PROPELLER }
var view := View.GENERAL
var focus := Vector3.UP*2.4
var capture := OS.get_cmdline_user_args().has("--capture")

func _ready() -> void:
	add_child(ocean)
	ocean.water.reset(4.)
	ocean.cover_camera.make_current()
	_reset()
	if capture:
		await _save("formosa")
		_focus(View.BRIDGE)
		await _save("formosa-puente")
		_focus(View.BOW)
		await _save("formosa-proa")
		_focus(View.PROPELLER)
		await _save("formosa-helice")
		_focus(View.GENERAL)
		await get_tree().process_frame
		for i in 5:
			ship.hit_segment(ship.to_global(Vector3(10,5,25)),ship.to_global(Vector3(10,5,-25)),1.)
		await get_tree().create_timer(1.5).timeout
		await _save("formosa-dano")
		get_tree().quit()

func _reset() -> void:
	if ship:
		ship.queue_free()
	ship = preload("res://scenes/ships/Formosa.tscn").instantiate()
	ship.scale = Vector3.ONE*.25
	add_child(ship)

func _save(id: String) -> void:
	for i in 6:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://docs/estudio/"+id+".png")

func _focus(next: View) -> void:
	view = View.GENERAL if view == next else next
	ocean.water.visible = view != View.PROPELLER
	match view:
		View.GENERAL:
			angle = .36
			elevation = .26
			distance = 151.
			focus = Vector3.UP*2.4
		View.BRIDGE:
			angle = -.69
			elevation = .38
			distance = 46.
			focus = Vector3(-55.,15.,0.)*.25
		View.BOW:
			angle = .66
			elevation = .32
			distance = 31.
			focus = Vector3(66.,7.4,0.)*.25
		View.PROPELLER:
			angle = -1.09
			elevation = -.16
			distance = 13.
			focus = Vector3(-72.,-4.5,0.)*.25

func _process(delta: float) -> void:
	angle += Input.get_axis("ui_left","ui_right")*delta
	elevation = clampf(elevation+Input.get_axis("ui_down","ui_up")*delta,-1.5 if view == View.PROPELLER else .06,1.5)
	var camera := ocean.cover_camera
	camera.position = Vector3(sin(angle)*cos(elevation),sin(elevation),cos(angle)*cos(elevation))*distance*.25
	if view != View.GENERAL:
		camera.position += focus
	camera.look_at(focus)
	ocean.water.advance(delta,0.)
	ocean.water.center_on(camera.position)
	ocean.cloud_layer.update_weather(ocean.water,0.,0.)
	ship.position.y = ocean.water.height_m(Vector2.ZERO,2)*.16

func _unhandled_input(event: InputEvent) -> void:
	if not event.is_pressed():
		return
	if event is InputEventKey and not event.is_echo():
		match event.keycode:
			KEY_B: _focus(View.BRIDGE)
			KEY_P: _focus(View.BOW)
			KEY_H: _focus(View.PROPELLER)
	if event is InputEventKey and event.keycode == KEY_R:
		_reset()
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: distance = maxf(8. if view == View.PROPELLER else 25.,distance*.9)
			MOUSE_BUTTON_WHEEL_DOWN: distance = minf(500.,distance*1.1)
			MOUSE_BUTTON_LEFT:
				var camera := ocean.cover_camera
				var ray := camera.project_ray_normal(event.position)
				ship.hit_segment(camera.position,camera.position+ray*200.,1.)
