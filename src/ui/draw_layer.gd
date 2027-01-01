class_name DrawLayer
extends Node2D
## Una parte de un instrumento que conserva su dibujo mientras no cambien sus datos.
## Godot guarda las primitivas de cada CanvasItem. Repetir _draw en cada cuadro obliga a
## triangular de nuevo círculos, arcos y textos que ya estaban listos.
##
## La función de dibujo recibe la capa y los MISMOS datos que se comparan. No debe leer
## estado por su cuenta: si un dato influye en el dibujo, tiene que viajar en `present`.
## Lo que sólo gira o se desplaza mueve la capa (`position`, `rotation`) y no la redibuja.
## Es Node2D porque Godot redondea a píxeles enteros la posición de los Control.

## Tamaño del Control que la contiene.
var size: Vector2:
	get: return (get_parent() as Control).size

var _paint: Callable
var _data: Array = []
var _ready_to_paint := false
var _wanted := false

static func on(parent: CanvasItem, paint: Callable) -> DrawLayer:
	var layer := DrawLayer.new()
	layer._paint = paint
	layer.visible = false
	parent.add_child(layer)
	if parent is Control:
		parent.resized.connect(layer.queue_redraw)
	Bindings.changed.connect(layer.queue_redraw)
	return layer

func present(data: Array = []) -> void:
	_wanted = true
	if not _ready_to_paint or data != _data:
		_data = data
		_ready_to_paint = true
		queue_redraw()
	if not visible:
		show()

## Oculta las capas que nadie presentó desde la llamada anterior. Ocultar y volver a mostrar
## dentro del mismo cuadro forzaría un redibujo.
static func settle(layers: Array[DrawLayer]) -> void:
	for layer in layers:
		if not layer._wanted and layer.visible:
			layer.hide()
		layer._wanted = false

func _draw() -> void:
	if _ready_to_paint:
		_paint.callv([self]+_data)
