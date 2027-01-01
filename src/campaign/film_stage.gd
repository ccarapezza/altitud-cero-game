class_name FilmStage
extends Node3D
## Escenario opcionalmente animado. La unidad local es el metro.
## Si se asigna, se puede ocultar este grupo durante un diálogo presencial.
var people: Node3D
## En una elipsis, cada doble conserva las cargas que siguen montadas.
var detached := false
var remaining_stores := PackedInt32Array()
## La copia que arma StageWarmup no se muestra: no debe cambiar ajustes globales.
var rehearsal := false
var action: StringName
var action_time := 0.

func prepare(_mission: MissionDef, _camera: Camera3D) -> void:
	pass

## El armado de prepare en tramos cortos, para repartirlo en varios cuadros.
func steps(mission: MissionDef, camera: Camera3D) -> Array[Callable]:
	return [prepare.bind(mission,camera)]

## Sombreadores que el armado estrena. StageWarmup los traduce de a uno antes de empezar.
func looks() -> Array[Shader]:
	return []

func sample(_time: float) -> void:
	pass

func change_light(_cue: StringName) -> void:
	pass

## En una conversación presencial el escenario decide qué personaje reacciona.
func perform(_line: RadioCue, _strength: float, _progress: float, _delta: float) -> void:
	pass
