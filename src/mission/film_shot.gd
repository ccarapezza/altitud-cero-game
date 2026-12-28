class_name FilmShot
extends Resource
## En coordenadas del escenario. La duración se estira si la voz necesita más tiempo.
@export_range(.2,120.,.1) var seconds := 5.
@export var track: StringName
@export var caption: String
@export var note: String
@export var eye: Vector3
@export var end_eye: Vector3
## Desvío máximo del travelling en el centro del recorrido, en metros.
@export var arc := Vector3.ZERO
@export var target: Vector3
@export var end_target: Vector3
@export_range(10.,100.) var fov := 40.
## Profundidad de campo opcional del plano. Se libera al cortar a otra cámara.
@export var lens: CameraAttributesPractical
## Plano de recurso sin actores. Sólo reemplaza encuadre y movimiento de cámara.
@export var cutaway: FilmShot
## Contraplano desde el inicio de esta intervención hasta el siguiente plano.
@export var reverse_cue: StringName
## Segundos desde el inicio de la voz. Un valor negativo anticipa la reacción.
@export var reverse_offset := 0.
@export var reverse: FilmShot
## Acción del decorado en el reloj local del plano, independiente de la cámara.
@export var action: StringName
## Cambio de luz del decorado al entrar en este plano. Vacío conserva el anterior.
@export var light_cue: StringName
