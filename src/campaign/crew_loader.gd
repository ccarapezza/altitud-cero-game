extends RefCounted
## Las escenas se conservan al cancelar y volver a la mesa. La carga en segundo
## plano comienza en el primer cuadro del parte, con un solo cuerpo en curso.
## El hilo sólo lee el recurso. La instancia y sus materiales se preparan en
## el hilo principal y cada lectura se recoge incluso si se abandona el parte.
var _loader: Thread
var _pending := ""
var _ready: Dictionary[String, PackedScene] = {}
var _wanted := PackedStringArray()

func prepare(roster: CrewRoster) -> void:
	_wanted.clear()
	if roster:
		for post in roster.assignments:
			if not post or not post.ground or not post.member:
				continue
			var path := post.member.body
			if not path.is_empty() and not _wanted.has(path) and ResourceLoader.exists(path):
				_wanted.append(path)
	for path in _ready.keys():
		var index := _wanted.find(path)
		if index<0:
			_ready.erase(path)
		else:
			_wanted.remove_at(index)

func loading() -> bool:
	return not _pending.is_empty() or not _wanted.is_empty()

func _keep(path: String, scene: PackedScene) -> void:
	if scene:
		_ready[path] = scene
	else:
		push_warning("No se pudo leer "+path)

func collect(wait := false) -> void:
	if not _pending.is_empty():
		if not wait and _loader.is_alive():
			return
		var scene := _loader.wait_to_finish() as PackedScene
		# Thread conserva el valor devuelto incluso después de wait_to_finish.
		# Soltarlo para que la última escena se pueda descargar al despegar.
		_loader = null
		var index := _wanted.find(_pending)
		if index>=0:
			_keep(_pending,scene)
			_wanted.remove_at(index)
		_pending = ""
	while not _wanted.is_empty():
		var path := _wanted[0]
		# Si ya pidieron el plan, no abrir un trabajo en segundo plano para
		# bloquearlo de inmediato en el mismo cuadro.
		if wait or ResourceLoader.has_cached(path):
			_keep(path,load(path) as PackedScene)
		else:
			_loader = Thread.new()
			if _loader.start(ResourceLoader.load.bind(path,"PackedScene"))==OK:
				_pending = path
				return
			_loader = null
			push_warning("Falló la precarga de "+path)
		_wanted.remove_at(0)

func clear() -> void:
	_ready.clear()
	_wanted.clear()
	# Si se omite el plan, collect recoge la carga ya iniciada sin abrir
	# los demás cuerpos ni conservar una referencia durante el vuelo.

func close() -> void:
	clear()
	collect(true)
