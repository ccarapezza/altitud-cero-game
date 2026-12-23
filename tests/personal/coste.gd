extends Node3D
## Medición local sin VSync. Se avanza a 30 Hz para comparar las mismas poses.
const DATA := preload("res://data/campaign/trueno.tres")
const Loader := preload("res://src/campaign/crew_loader.gd")
var sea := SouthAtlantic.new()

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
		film.begin(DATA.briefing,DATA,sea,Campaign.DEFAULTS.duplicate(),false)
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
	get_tree().quit()

func _memory(label: String) -> void:
	print("%s · %.1f MiB de video · %d nodos" % [label,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.,
			Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
