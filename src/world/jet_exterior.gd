class_name JetExterior
extends Node3D
## El material es compartido. Cada avión tiene su propio régimen de motor.

## Posición del visor en metros locales. Cero conserva la cámara de campaña original.
@export var pilot_eye_m := Vector3.ZERO

## Puntos de contacto en metros locales. Vientre, morro, puntas
## de ala, cargas, cola y cabina, también en vuelo invertido.
@export var contacts_m := PackedVector3Array([
	Vector3(0.,-.88,0.), Vector3(5.86,-.13,0.), Vector3(3.25,-.68,0.),
	Vector3(-1.98,-.12,4.16), Vector3(-1.98,-.12,-4.16),
	Vector3(-.91,-.96,1.76), Vector3(-.91,-.96,-1.76),
	Vector3(-5.3,-.38,0.), Vector3(-5.1,2.82,0.), Vector3(3.1,1.33,0.),
])

@onready var nozzle: MeshInstance3D = $Tobera
@onready var exhaust: MeshInstance3D = $AireCaliente
var power := .5
var reduce_motion := false
var _age := 0.0

# Filas disponibles en la hoja de matrículas de este modelo.
@export var registrations := PackedStringArray(["C-215","C-212","C-225","C-240"])
@export var second_sheet: Texture2D

func assign(post: CrewAssignment, parked := false) -> void:
	if not post:
		return
	var row := registrations.find(post.registration)
	if row>=0:
		_mark(row)
	else:
		push_warning("Falta la calca de %s" % post.registration)
	var occupant := get_node_or_null("Piloto") as MeshInstance3D
	if not occupant:
		return
	occupant.visible = not parked
	if parked or not post.flight:
		return
	var kit := post.flight
	# En el doble exterior sólo cambian el tejido y la pintura del casco.
	for i in occupant.mesh.get_surface_count():
		match occupant.mesh.surface_get_name(i):
			"Tejido":
				CrewModel.tint(occupant,i,CrewModel.fabric_color(kit))
			"Casco":
				CrewModel.tint(occupant,i,kit.shell)

func set_numeral() -> void:
	_mark(1)

func _mark(row: int) -> void:
	# La segunda matrícula ocupa la mitad inferior de la hoja de calcas.
	var markings := get_node_or_null("Matriculas") as MeshInstance3D
	if markings:
		# Volver siempre a la hoja original al pasar de Tres o Cuatro a Uno.
		var paint := markings.mesh.surface_get_material(0).duplicate() as StandardMaterial3D
		if row >= 2 and second_sheet:
			paint.albedo_texture = second_sheet
		paint.uv1_offset.y = (row%2)*.5
		markings.material_override = paint

## Recorte de la misma fila para las tapas del tren desplegado en el hangar.
func door_numbers() -> Material:
	var markings := get_node_or_null("Matriculas") as MeshInstance3D
	if not markings:
		return null
	var paint := markings.get_active_material(0).duplicate() as StandardMaterial3D
	paint.uv1_offset.x = 268./512.
	paint.uv1_scale = Vector3(178./512.,.5,1.)
	return paint

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	nozzle.set_instance_shader_parameter(&"power", power)
	exhaust.visible = not reduce_motion and power > .02
	if exhaust.visible:
		_age += delta
		exhaust.set_instance_shader_parameter(&"age", _age)
		exhaust.set_instance_shader_parameter(&"power", power)
