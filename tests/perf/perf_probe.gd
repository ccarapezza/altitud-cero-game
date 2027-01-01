extends Node
## Medidor de rendimiento sobre las escenas reales, con ventana y GPU.
##   godot --path . --resolution 1920x1080 --fullscreen res://tests/PerfProbe.tscn -- --scene=res://tests/Radar.tscn
##   --seconds=8 --warmup=4   duración de la muestra y de la espera inicial
##   --fps=60                 tope de cuadros, 60 si se omite. Con 0 corre sin tope
##   --off=A,B                compara en bloques alternados de 1 s con esos nodos apagados (nombre o clase)
##   --shot=/abs/x.png        captura al terminar     --view=<0..2>  cámara de vuelo
##   --hitches                anota cada cuadro que supere 1,6 veces el objetivo y qué parte lo demoró
##   --call=<método>[:<dato>]@<s>  llama a un método de la escena en ese segundo de la muestra
##   --press=<acción>@<s>[@<duración>]   mantiene un control
## Los bloques alternados cancelan la deriva térmica: comparar dos corridas distintas en una notebook no alcanza.

const PARTS := ["cuadro","tick","process","dibujo2d","envio","gpu"]

class Mark extends Node:
	var on_process: Callable
	var on_tick: Callable
	func _process(_dt: float) -> void: on_process.call()
	func _physics_process(_dt: float) -> void: on_tick.call()

var path := "res://tests/Radar.tscn"
var seconds := 8.
var warmup := 4.
var fps := 60
var off := PackedStringArray()
var shot := ""
var view := -1
var hitches := false
var calls: Array[PackedStringArray] = []
var presses: Array[PackedStringArray] = []
var game: Node
var _tick0 := 0
var _tick := 0
var _p0 := 0
var _p1 := 0
var _d0 := 0
var _last := 0
var _start := 0
var _began := 0
var _on := false
var _samples: Array[Array] = [[],[]]
var _muted: Dictionary[Node,Array] = {}
var _views: Array[Viewport] = []
var _blocked := false
var _done := false

func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var value := arg.get_slice("=",1)
		match arg.get_slice("=",0):
			"--scene": path = value
			"--seconds": seconds = value.to_float()
			"--warmup": warmup = value.to_float()
			"--fps": fps = value.to_int()
			"--off": off = value.split(",")
			"--shot": shot = value
			"--view": view = value.to_int()
			"--hitches": hitches = true
			"--call": calls.append(value.split("@"))
			"--press": presses.append(value.split("@"))
	process_mode = PROCESS_MODE_ALWAYS
	Engine.max_fps = fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var first := Mark.new()
	first.process_priority = -4000
	first.process_physics_priority = -4000
	first.on_process = func() -> void: _p0 = Time.get_ticks_usec()
	first.on_tick = func() -> void: _tick0 = Time.get_ticks_usec()
	add_child(first)
	var last := Mark.new()
	last.process_priority = 4000
	last.process_physics_priority = 4000
	last.on_process = func() -> void: _p1 = Time.get_ticks_usec()
	last.on_tick = func() -> void: _tick += Time.get_ticks_usec()-_tick0
	add_child(last)
	RenderingServer.frame_pre_draw.connect(func() -> void: _d0 = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(_frame)
	var before := Time.get_ticks_msec()
	game = (load(path) as PackedScene).instantiate()
	add_child(game)
	print("PerfProbe: %s · carga %d ms" % [path,Time.get_ticks_msec()-before])
	_start = Time.get_ticks_usec()

# Registrar también las vistas que nacen durante la muestra (ficha, carta, retratos).
func _track(node: Node) -> void:
	if node is Viewport:
		_views.append(node)
		RenderingServer.viewport_set_measure_render_time(node.get_viewport_rid(),true)

func _forget(node: Node) -> void:
	if node is Viewport:
		_views.erase(node)

func _scan(node: Node) -> void:
	_track(node)
	for child in node.get_children():
		_scan(child)

func _find(node: Node, id: String, found: Array[Node]) -> Array[Node]:
	var script := node.get_script() as Script
	if node.name == id or node.is_class(id) or (script and script.get_global_name() == id):
		found.append(node)
		return found
	for child in node.get_children():
		_find(child,id,found)
	return found

func _mute(value: bool) -> void:
	if value == _blocked:
		return
	_blocked = value
	if value:
		var found: Array[Node] = []
		for id in off:
			_find(game,id,found)
		for node in found:
			if _muted.has(node):
				continue
			var state := [node.process_mode]
			_muted[node] = state
			node.process_mode = PROCESS_MODE_DISABLED
			if node is SubViewport:
				state.append(node.render_target_update_mode)
				node.render_target_update_mode = SubViewport.UPDATE_DISABLED
			elif node is Node3D or node is CanvasItem:
				state.append(node.visible)
				node.visible = false
		return
	for node in _muted:
		if not is_instance_valid(node):
			continue
		var state := _muted[node]
		node.process_mode = state[0]
		if node is SubViewport:
			node.render_target_update_mode = state[1]
		elif node is Node3D or node is CanvasItem:
			node.visible = state[1]
	_muted.clear()

func _frame() -> void:
	if _done:
		return
	var now := Time.get_ticks_usec()
	var row := [now-_last,_tick,_p1-_p0,_d0-_p1,now-_d0,0.]
	_last = now
	_tick = 0
	var elapsed := (now-_start)/1e6
	if elapsed < warmup:
		return
	if not _on:
		_on = true
		_began = now
		_scan(get_tree().root)
		get_tree().node_added.connect(_track)
		get_tree().node_removed.connect(_forget)
		var run: CampaignRun = game.get("run") if game is Campaign else null
		if view >= 0 and run:
			run.camera.set_mode(view)
		return
	for v in _views:
		if v is Window or v.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			row[5] += RenderingServer.viewport_get_measured_render_time_gpu(v.get_viewport_rid())*1000.
	var t := (now-_began)/1e6
	for item in calls.duplicate():
		if t >= item[1].to_float():
			calls.erase(item)
			print("  %.2f s · %s" % [t,item[0]])
			var words: PackedStringArray = item[0].split(":")
			if words.size() > 1:
				game.call_deferred(words[0],StringName(words[1]))
			else:
				game.call_deferred(words[0])
	for item in presses.duplicate():
		var until: float = item[1].to_float()+(item[2].to_float() if item.size() > 2 else .2)
		if t >= until:
			presses.erase(item)
			Input.action_release(item[0])
		elif t >= item[1].to_float() and not Input.is_action_pressed(item[0]):
			print("  %.2f s · control %s" % [t,item[0]])
			Input.action_press(item[0])
	var block := int(t)%2 if off else 0
	# Sólo descartar la transición entre bloques de la comparación A/B.
	if not off or (block == int(_blocked) and fmod(t,1.) > .08):
		_samples[block].append(row)
		if hitches and row[0] > 1.6e6/(fps if fps else 60):
			print("  TIRÓN %.2f s · %s" % [t,_line(row)])
	if off:
		_mute(block == 1)
	if t >= seconds:
		_done = true
		_report.call_deferred()

func _line(row: Array) -> String:
	var parts := PackedStringArray()
	for i in PARTS.size():
		parts.append("%s %.2f" % [PARTS[i],row[i]/1000.])
	return "  ".join(parts)

func _percentile(rows: Array, part: int, at: float) -> float:
	var values := []
	for row: Array in rows:
		values.append(row[part])
	values.sort()
	return values[mini(values.size()-1,int(values.size()*at))]/1000.

func _report() -> void:
	_mute(false)
	for block in 2:
		var rows: Array = _samples[block]
		if rows.is_empty():
			continue
		print("%s · %d cuadros" % ["sin "+",".join(off) if block else "completo",rows.size()])
		for i in PARTS.size():
			var total := 0.
			for row: Array in rows:
				total += row[i]
			print("  %-9s media %6.2f  p50 %6.2f  p99 %6.2f  máx %6.2f ms" % [PARTS[i],total/rows.size()/1000.,
				_percentile(rows,i,.5),_percentile(rows,i,.99),_percentile(rows,i,1.)])
	print("  draw calls %d · primitivas %d · nodos %d · VRAM %d MB" % [
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)/1048576.])
	if shot:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(shot)
	# Fuera de la muestra, dejar que el mezclador retire los canales de la escena.
	game.queue_free()
	var drain := Time.get_ticks_msec()+300
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	get_tree().quit()
