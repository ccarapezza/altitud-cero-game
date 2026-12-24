class_name AircraftDiagram
extends Resource
## El encuadre es ortográfico. Las referencias se distribuyen de arriba
## abajo en cada margen, omitiendo las piezas ausentes en esta salida.
@export var title: String
@export var direction := Vector3(0.,0.,1.)
@export var center_m := Vector3.ZERO
@export_range(.1,100.) var height_m := 6.
@export var left: Array[AircraftCallout] = []
@export var right: Array[AircraftCallout] = []
