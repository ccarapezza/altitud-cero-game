class_name JetExterior
extends Node3D
## El material es compartido. Cada avión tiene su propio régimen de motor.

## Puntos de contacto del A-4B en metros locales. Vientre, morro, puntas
## de ala, cargas, cola y cabina, también en vuelo invertido.
const CONTACTS_M := [
	Vector3(0.,-.88,0.), Vector3(5.86,-.13,0.), Vector3(3.25,-.68,0.),
	Vector3(-1.98,-.12,4.16), Vector3(-1.98,-.12,-4.16),
	Vector3(-.91,-.96,1.76), Vector3(-.91,-.96,-1.76),
	Vector3(-5.3,-.38,0.), Vector3(-5.1,2.82,0.), Vector3(3.1,1.33,0.),
]

@onready var nozzle: MeshInstance3D = $Tobera
@onready var exhaust: MeshInstance3D = $AireCaliente
var power := .5
var reduce_motion := false
var _age := 0.0

func set_numeral() -> void:
	# La segunda matrícula ocupa la mitad inferior de la hoja de calcas.
	var markings := get_node_or_null("Matriculas") as MeshInstance3D
	if markings:
		var paint := markings.get_active_material(0).duplicate() as StandardMaterial3D
		paint.uv1_offset.y = .5
		markings.material_override = paint

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	nozzle.set_instance_shader_parameter(&"power", power)
	exhaust.visible = not reduce_motion and power > .02
	if exhaust.visible:
		_age += delta
		exhaust.set_instance_shader_parameter(&"age", _age)
		exhaust.set_instance_shader_parameter(&"power", power)
