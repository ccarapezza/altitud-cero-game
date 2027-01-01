class_name StageWarmup
extends Node
## Ensaya el decorado de la previa mientras se lee la ficha. Godot compila cada material la
## primera vez que una malla lo usa: al entrar de golpe, el hangar detenía la imagen un segundo.
## Acá se arma una copia que no se ve y sus mallas entran de a una por cuadro.

const VIEW := Vector2i(64,64)
var _view := SubViewport.new()
var _stage: FilmStage
var _scene: PackedScene
## Decorados ya compilados en esta sesión. Volver a la ficha no repite el ensayo.
var _known: Dictionary[PackedScene, bool] = {}
var _steps: Array[Callable] = []
## Mallas retiradas de la copia: [pieza, malla, materiales por superficie].
var _pieces: Array[Array] = []
var _coats: Array[ShaderMaterial] = []

func _ready() -> void:
	name = &"Ensayo"
	_view.size = VIEW
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_view)
	_view.add_child(Camera3D.new())
	# La primera piel con dispersión cambia el modo de dibujo de todo el juego y obliga a
	# recompilar lo ya cargado (300 ms que no se pueden repartir). Hacerlo en el arranque.
	var skin := StandardMaterial3D.new()
	skin.subsurf_scatter_enabled = true
	skin.subsurf_scatter_strength = .1
	var patch := MeshInstance3D.new()
	patch.mesh = QuadMesh.new()
	patch.material_override = skin
	patch.hide()
	_view.add_child(patch)

func prepare(mission: MissionDef) -> void:
	clear()
	var scene := mission.briefing.stage
	if _known.has(scene):
		return
	var copy := scene.instantiate()
	_stage = copy as FilmStage
	# Sólo se ensayan los decorados que declaran qué estrenan.
	if not _stage or _stage.looks().is_empty():
		_known[scene] = true
		_stage = null
		copy.free()
		return
	_scene = scene
	var camera := Camera3D.new()
	_stage.rehearsal = true
	_stage.process_mode = PROCESS_MODE_DISABLED
	_stage.hide()
	_stage.add_child(camera)
	_view.add_child(_stage)
	camera.make_current()
	for shader in _stage.looks():
		# El cuadro libre deja avanzar al hilo que compila. Sin él, la espera se junta al final.
		_steps.append_array([_translate.bind(shader),_rest])
	_steps.append_array(_stage.steps(mission,camera))
	_set_aside()
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS

func busy() -> bool:
	return not _steps.is_empty() or not _pieces.is_empty()

## Un paso del armado o una malla por cuadro. Lo llama la campaña con los cuerpos ya leídos.
func advance() -> void:
	if not _steps.is_empty():
		_steps.pop_front().call()
		_set_aside()
		if _steps.is_empty():
			_drop_repeated()
			_settle()
	elif not _pieces.is_empty():
		_restore(_pieces.pop_back())
		_settle()
	elif _stage:
		_view.render_target_update_mode = SubViewport.UPDATE_DISABLED

# Anotarlo junto con la última pieza. El plan puede abrirse en este mismo cuadro.
func _settle() -> void:
	if not busy():
		_known[_scene] = true

func clear() -> void:
	_view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_pieces.clear()
	_steps.clear()
	_coats.clear()
	if _stage:
		_stage.queue_free()
		_stage = null

func _exit_tree() -> void:
	clear()

func _translate(shader: Shader) -> void:
	var coat := ShaderMaterial.new()
	coat.shader = shader
	# Pedir la lista de parámetros obliga a traducirlo en este cuadro.
	shader.get_shader_uniform_list()
	_coats.append(coat)

func _rest() -> void:
	pass

# Godot compila lo que tenga malla, aunque esté oculto o fuera del árbol. Quitarla en el mismo
# cuadro del armado y devolverla al final, cuando cada pieza ya recibió su material definitivo.
func _set_aside() -> void:
	for node in _stage.find_children("*","MeshInstance3D",true,false):
		var piece := node as MeshInstance3D
		if not piece.mesh:
			continue
		var paints: Array[Material] = []
		for i in piece.get_surface_override_material_count():
			paints.append(piece.get_surface_override_material(i))
		_pieces.append([piece,piece.mesh,paints])
		piece.mesh = null

func _restore(entry: Array) -> void:
	var piece: MeshInstance3D = entry[0]
	piece.mesh = entry[1]
	var paints: Array[Material] = entry[2]
	for i in paints.size():
		piece.set_surface_override_material(i,paints[i])

# Alcanza con una pieza por combinación de sombreador y formato de malla.
func _drop_repeated() -> void:
	var seen: Dictionary[String, bool] = {}
	_pieces = _pieces.filter(func(entry: Array) -> bool:
		if not is_instance_valid(entry[0]):
			return false
		var key := _look(entry)
		var fresh := not seen.has(key)
		seen[key] = true
		return fresh)

func _look(entry: Array) -> String:
	var piece: MeshInstance3D = entry[0]
	var mesh: Mesh = entry[1]
	var key := ""
	for i in mesh.get_surface_count():
		var material: Material = piece.material_override
		if not material:
			material = entry[2][i] if entry[2][i] else mesh.surface_get_material(i)
		var coat := material as ShaderMaterial
		var source: Resource = coat.shader if coat else material
		var format := (mesh as ArrayMesh).surface_get_format(i) if mesh is ArrayMesh else 0
		key += "%d:%d:%s:%d " % [source.get_instance_id() if source else 0,format,piece.skin!=null,piece.cast_shadow]
	return key
