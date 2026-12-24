extends Node3D
## Medición local sin VSync. Se avanza a 30 Hz para comparar las mismas poses.
const DATA := preload("res://data/campaign/trueno.tres")
const Loader := preload("res://src/campaign/crew_loader.gd")
var sea := SouthAtlantic.new()
var _failed := false

func _ready() -> void:
	if DisplayServer.get_name()=="headless":
		push_error("La prueba de costo necesita el renderizador de Godot.")
		get_tree().quit(1)
		return
	add_child(sea)
	sea.set_airframe(DATA.airframe)
	_measure.call_deferred()

func _measure() -> void:
	for run in 2:
		var loader := Loader.new()
		var t := Time.get_ticks_usec()
		loader.prepare(DATA.roster)
		while loader.loading():
			loader.collect()
			await RenderingServer.frame_post_draw
		print("Pasada %d · precarga %.1f ms" % [run+1,(Time.get_ticks_usec()-t)*.001])
		t = Time.get_ticks_usec()
		loader.collect(true)
		var film := MissionFilm.new()
		add_child(film)
		film.begin(DATA.briefing,DATA,sea,Campaign.DEFAULTS.duplicate())
		film.set_process(false)
		film.radio.set_process(false)
		print("Preparar plano %.1f ms" % ((Time.get_ticks_usec()-t)*.001))
		for i in 36:
			await RenderingServer.frame_post_draw
		var samples := {"Cuadro (µs)":[],"Radio y actuación (µs)":[],"Llamadas":[],"Primitivas":[]}
		var previous := Time.get_ticks_usec()
		for i in 129:
			t = Time.get_ticks_usec()
			film.radio._process(1./30.)
			film._process(1./30.)
			var animation := Time.get_ticks_usec()-t
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			if i>10:
				samples["Cuadro (µs)"].append(now-previous)
				samples["Radio y actuación (µs)"].append(animation)
				samples["Llamadas"].append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
				samples["Primitivas"].append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
			previous = now
		for label: String in samples:
			var values: Array = samples[label]
			values.sort()
			print("%s · mediana %d · p95 %d" % [label,values[59],values[112]])
		_memory("En escena")
		await _check_cut(film)
		t = Time.get_ticks_usec()
		film.stop()
		loader.clear()
		film.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
		print("Salir %.1f ms" % ((Time.get_ticks_usec()-t)*.001))
		for i in 8:
			await RenderingServer.frame_post_draw
		_memory("Tras salir")
	# Dejar que el mezclador suelte las voces antes de cerrar a paso fijo.
	var end := Time.get_ticks_msec()+250
	while Time.get_ticks_msec()<end:
		await get_tree().process_frame
	get_tree().quit(1 if _failed else 0)

func _check_cut(film: MissionFilm) -> void:
	# Con los dos relojes detenidos, la chapa por encima del soporte debe
	# aparecer completa desde el primer cuadro después del cambio de cámara.
	var last := film.sequence.shots.size()-1
	film.shot_index = last-2
	film._next()
	film._process(film._duration-.1)
	for i in 4:
		await RenderingServer.frame_post_draw
	film._next()
	film._process(1./30.)
	await RenderingServer.frame_post_draw
	var first := get_viewport().get_texture().get_image()
	await RenderingServer.frame_post_draw
	var settled := get_viewport().get_texture().get_image()
	var total := 0.
	var count := 0
	for x in range(first.get_width()/5,first.get_width()/2,4):
		for y in range(first.get_height()/9,first.get_height()/4,4):
			total += absf(first.get_pixel(x,y).get_luminance()-settled.get_pixel(x,y).get_luminance())
			count += 1
	var error := total/maxi(count,1)
	print("Corte al vientre · diferencia media de luminancia %.4f" % error)
	if error>.045:
		_failed = true
		push_error("Cambió el fuselaje con la cámara y la actuación inmóviles.")

func _memory(label: String) -> void:
	print("%s · %.1f MiB de video · %d nodos" % [label,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
