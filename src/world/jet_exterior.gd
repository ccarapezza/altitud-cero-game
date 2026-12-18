class_name JetExterior
extends Node3D
## El material es compartido. Cada avión tiene su propio régimen de motor.
@onready var nozzle: MeshInstance3D = $Tobera
@onready var exhaust: MeshInstance3D = $AireCaliente
var power := .5
var reduce_motion := false
var _age := 0.0

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	nozzle.set_instance_shader_parameter(&"power", power)
	exhaust.visible = not reduce_motion and power > .02
	if exhaust.visible:
		_age += delta
		exhaust.set_instance_shader_parameter(&"age", _age)
		exhaust.set_instance_shader_parameter(&"power", power)
