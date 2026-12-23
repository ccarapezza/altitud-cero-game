extends Node3D
## F6. Tres vistas sincronizadas de la acción de Blender sin adaptar las huellas.
const MISSION := preload("res://data/campaign/trueno.tres")
const Actor := preload("res://src/world/hangar_actor.gd")
const LIBRARY := preload("res://data/personal/animaciones/marcha.tres")
const Studio := preload("res://tests/personal/vestuario.gd")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const TITLES := ["PERFIL","FRENTE","TRES CUARTOS"]
const PHASES := ["CONTACTO","CARGA","PASO","IMPULSO"]
var studio := Studio.new()
var panel := Control.new()
var floors: Array[MeshInstance3D] = []
var figures: Array[Actor] = []
var players: Array[AnimationPlayer] = []
var paused := false
var blocking := false
var slow := false
var cursor := 0.
var frame := 0

func _ready() -> void:
	add_child(studio)
	var camera := studio.camera
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.52
	camera.position = Vector3(0.,1.18,5.)
	camera.rotation.x = -.06
	camera.make_current()
	for child in studio.get_children():
		if child is DirectionalLight3D:
			child.shadow_enabled = true
			child.shadow_blur = .5
			child.directional_shadow_max_distance = 10.
			child.shadow_normal_bias = .4
			break
	for i in 3:
		var actor := Actor.new()
		add_child(actor)
		figures.append(actor)
		actor.setup(MISSION.roster.at(&"uno"),studio.mark)
		for shadow in actor._shadows.values():
			shadow.hide()
		actor.rig.reset_bone_poses()
		actor.rotation.y = [PI*.5,0.,.71][i]
		var strip := MeshInstance3D.new()
		strip.mesh = PlaneMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://tests/personal/piso.gdshader")
		mat.set_shader_parameter(&"rumbo",actor.rotation.y)
		strip.material_override = mat
		floors.append(strip)
		add_child(strip)
		var player := AnimationPlayer.new()
		actor.rig.get_parent().add_child(player)
		player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
		player.add_animation_library(&"",LIBRARY)
		player.play(&"marcha")
		players.append(player)
	add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.draw.connect(_overlay)
	get_viewport().size_changed.connect(_layout)
	_layout()
	pose(0.)

func _layout() -> void:
	var ratio := get_viewport().get_visible_rect().size.aspect()
	studio.camera.size = maxf(2.52,3.38/ratio)
	for i in players.size():
		var width := studio.camera.size*ratio/3.
		figures[i].position.x = (i-1)*width
		floors[i].position.x = figures[i].position.x
		var plane := floors[i].mesh as PlaneMesh
		plane.size = Vector2(width,13.)
	panel.queue_redraw()

func pose(t: float) -> void:
	cursor = fposmod(t,24.)
	frame = floori(cursor)
	if blocking:
		frame -= frame%3
	for strip in floors:
		var paint := strip.material_override as ShaderMaterial
		paint.set_shader_parameter(&"avance",1.28*(float(frame) if blocking else cursor)/24.)
	for player in players:
		player.seek((float(frame) if blocking else cursor)/24.,true)
	panel.queue_redraw()

func _process(delta: float) -> void:
	if not paused:
		pose(cursor+delta*(6. if slow else 24.))

func _input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.keycode:
		KEY_SPACE:
			paused = not paused
		KEY_B:
			blocking = not blocking
		KEY_L:
			slow = not slow
		KEY_LEFT, KEY_RIGHT:
			paused = true
			cursor = frame+(3 if blocking else 1)*(1 if event.keycode==KEY_RIGHT else -1)
		KEY_HOME:
			cursor = 0.
	pose(cursor)

func _overlay() -> void:
	var size := panel.size
	var s := minf(size.x/1280.,size.y/720.)
	var gold := FlightRadio.GOLD
	var white := Color("#e0e3dd")
	var mode := "POSES" if blocking else "CICLO"
	var phase: String = PHASES[floori(frame/3.)%4]
	var side := "IZQ" if frame<12 else "DER"
	panel.draw_string(MONO,Vector2(34,35)*s,"TRUENO UNO    /    "+mode,HORIZONTAL_ALIGNMENT_LEFT,-1,roundi(17*s),gold)
	panel.draw_string(MONO,Vector2(0,35*s),"%02d / 24    %s  ·  %s" % [frame+1,phase,side],
			HORIZONTAL_ALIGNMENT_RIGHT,size.x-34*s,roundi(17*s),gold)
	for i in 3:
		panel.draw_string(MONO,Vector2(size.x*(i/3.),size.y-57*s),TITLES[i],
				HORIZONTAL_ALIGNMENT_CENTER,size.x/3.,roundi(16*s),white)
	panel.draw_rect(Rect2(0.,size.y-40*s,size.x,40*s),Color("#172632"))
	var keys := "ESPACIO  reproducir / pausa       ← →  cuadro       B  poses       L  cámara lenta"
	panel.draw_string(FlightRadio.FACE,Vector2(0.,size.y-14*s),keys,
			HORIZONTAL_ALIGNMENT_CENTER,size.x,roundi(16*s),white)
