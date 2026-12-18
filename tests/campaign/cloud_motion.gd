extends Node
## Prueba gráfica a 16:9. Aísla la capa que recibe bruma.gdshader.
## godot --path . --resolution 960x540 res://tests/CloudMotion.tscn

const FRAMES := 100
var camera := Camera3D.new()
var water := OceanSurface.new()
var clouds := CloudLayer.new()
var failures := 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("CloudMotion requiere renderizado gráfico.")
		get_tree().quit(1)
		return
	water.hide()
	add_child(water)
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera.fov = 60.3
	add_child(camera)
	add_child(clouds)
	clouds.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_run.call_deferred()

func _run() -> void:
	clouds.size = Vector2i(320,180)
	await _pass("desde abajo", Vector3(385,300,0), 14.)
	await _pass("desde arriba", Vector3(385,1000,0), -24.)
	await _pass("entrada", Vector3(490,515,0), 0.)
	await _pass("horizonte", Vector3(600,396,0), 0.)
	await _pass("trepada en viraje", Vector3(395,315,0), 19., 87., 7.5)
	print("CloudMotion: %d fallo(s)" % failures)
	get_tree().quit(0 if failures == 0 else 1)

func _pass(label: String, start: Vector3, pitch: float, climb := 0., turn := 0.) -> void:
	var older := PackedByteArray()
	var last := PackedByteArray()
	var reversals := 0
	var edges := 0
	var edge_reversals := 0
	var moving := 0
	var samples := 0
	for i in range(-3,FRAMES):
		# Mismos 180 m/s y paso de 1/60 s en cualquier equipo.
		var t := maxi(0,i)/60.
		var pose := Basis(Vector3.UP,deg_to_rad(turn*t))*Basis(Vector3.BACK,deg_to_rad(pitch))
		camera.position = (start+Vector3(180.*t,climb*t,0.))/water.meters
		camera.look_at(camera.position+pose.x,pose.y)
		water.clock = t
		clouds.update_weather(water,0.,0.)
		await RenderingServer.frame_post_draw
		if i < 0:
			continue
		# Agrupar los cuatro rayos vecinos antes de medir el canal de opacidad.
		var frame := clouds.get_texture().get_image()
		frame.resize(160,90,Image.INTERPOLATE_BILINEAR)
		var now := frame.get_data()
		if i >= 2:
			for y in range(0,90,2):
				for x in range(0,160,2):
					var p := (160*y+x)*4+3
					var first := last[p]-older[p]
					var second := now[p]-last[p]
					var edge := last[p] > 12 and last[p] < 243
					if edge:
						edges += 1
					samples += 1
					if absi(second) > 2:
						moving += 1
						if first*second < 0 and absi(first) > 2:
							reversals += 1
							if edge:
								edge_reversals += 1
		older = last
		last = now
	# El viraje recorre más bordes por cuadro. Una imagen vacía o congelada
	# tampoco puede pasar la prueba.
	var percent := 100.*reversals/samples
	var limit := .45 if turn != 0. else .10
	var edge_percent := 100.*edge_reversals/maxi(1,edges)
	print("%s · cambios bruscos de sentido %.3f %% · en bordes %.3f %%" % [label,percent,edge_percent])
	var edge_limit := .08 if turn != 0. else .01
	if percent > limit or moving < samples*.01 or edges < samples*.02 or edge_percent > edge_limit:
		failures += 1
