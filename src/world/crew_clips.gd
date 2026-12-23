extends RefCounted
## Animaciones de control exportadas desde Blender. Tiempo normalizado
## para reproducir un paso al ritmo del personaje o un gesto al de la frase.
const LIBRARY := preload("res://data/personal/animaciones/hangar.tres")
var _animation: Animation
var _tracks: Dictionary[StringName,int] = {}

func _init(name: StringName) -> void:
	_animation = LIBRARY.get_animation(name)
	for i in _animation.get_track_count():
		_tracks[_animation.track_get_path(i).get_name(0)] = i

func at(channel: StringName, phase: float) -> Vector3:
	return _animation.value_track_interpolate(_tracks[channel],clampf(phase,0.,1.)*_animation.length)
