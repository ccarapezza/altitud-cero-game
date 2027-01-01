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

## Bisagra del timón en metros, de abajo hacia arriba. Ver tail_surface en tools/skyhawk.py.
@export var rudder_hinge_m := PackedVector3Array([Vector3(-4.604,1.315,0.),Vector3(-4.9097,2.785,0.)])
@export_range(0.,35.) var rudder_deg := 22.

## Bisagras del ala y del estabilizador derechos, de la raíz a la punta. Las izquierdas son su reflejo.
@export var aileron_hinge_m := PackedVector3Array([Vector3(-1.8661,-.2278,2.26),Vector3(-1.9734,-.1034,3.94)])
@export_range(0.,30.) var aileron_deg := 18.
@export var elevator_hinge_m := PackedVector3Array([Vector3(-4.4427,1.0642,.04),Vector3(-5.4005,1.2762,2.04)])
@export_range(0.,30.) var elevator_deg := 20.

@onready var _rudder := get_node_or_null("Timon") as Node3D
@onready var _ailerons: Array[Node3D] = _pair("Aleron")
@onready var _elevators: Array[Node3D] = _pair("Elevador")
@onready var nozzle: MeshInstance3D = $Tobera
@onready var exhaust: MeshInstance3D = $AireCaliente
var power := .5
var reduce_motion := false
var _age := 0.0
var _controls := Vector3.ZERO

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

func _pair(part: String) -> Array[Node3D]:
	var found: Array[Node3D] = []
	for side: String in ["Babor","Estribor"]:
		var node := get_node_or_null(part+side) as Node3D
		if node:
			found.append(node)
	return found

## Mandos de -1 a 1. x alabea a la derecha, y levanta el morro, z lleva el morro a la derecha.
func steer(controls: Vector3) -> void:
	if controls == _controls:
		return
	_controls = controls
	if _rudder:
		_swing(_rudder,rudder_hinge_m[0],rudder_hinge_m[1],rudder_deg*controls.z)
	for i in _ailerons.size():
		# Sube el alerón del lado hacia el que se inclina el avión y baja el otro.
		_flap(_ailerons[i],aileron_hinge_m,i*2-1,aileron_deg*controls.x*(i*2-1))
	for i in _elevators.size():
		_flap(_elevators[i],elevator_hinge_m,i*2-1,elevator_deg*controls.y)

## up es el ángulo del borde de fuga hacia arriba, en grados.
func _flap(part: Node3D, hinge: PackedVector3Array, side: int, up: float) -> void:
	var mirror := Vector3(1.,1.,side)
	_swing(part,hinge[0]*mirror,hinge[1]*mirror,-up*side)

func _swing(part: Node3D, from: Vector3, to: Vector3, degrees: float) -> void:
	var turn := Basis((to-from).normalized(),deg_to_rad(degrees))
	part.transform = Transform3D(turn,from-turn*from)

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
