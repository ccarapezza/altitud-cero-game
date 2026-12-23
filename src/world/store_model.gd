extends MeshInstance3D
## Doble visual del soporte y de la BRP. Una sola superficie compartida por
## pieza. Las formas y la pintura son una interpretación para el juego.
@export var support := false
static var _rack: ArrayMesh
static var _body: ArrayMesh
var _builder: SurfaceTool

func _ready() -> void:
	if support and not _rack:
		_rack = _build(true)
	if not support and not _body:
		_body = _build(false)
	mesh = _rack if support else _body

func _part(shape: PrimitiveMesh, at: Vector3, tint: Color, rotation_basis := Basis.IDENTITY) -> void:
	var arrays := shape.get_mesh_arrays()
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for idx in arrays[Mesh.ARRAY_INDEX]:
		_builder.set_normal(rotation_basis*normals[idx])
		_builder.set_color(tint)
		_builder.add_vertex(rotation_basis*vertices[idx]+at)

func _box(at: Vector3, size: Vector3, tint: Color, rotation_basis := Basis.IDENTITY) -> void:
	var part := BoxMesh.new()
	part.size = size
	_part(part,at,tint,rotation_basis)

func _band(x: float, length: float, front: float, rear: float, tint: Color) -> void:
	var ring := CylinderMesh.new()
	ring.height = length
	ring.top_radius = front
	ring.bottom_radius = rear
	ring.radial_segments = 16
	ring.rings = 0
	ring.cap_top = x > .86
	ring.cap_bottom = x < -.91
	_part(ring,Vector3.RIGHT*x,tint,Basis(Vector3.BACK,-PI*.5))

func _build(is_rack: bool) -> ArrayMesh:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = .67
	paint.metallic = .13
	_builder.set_material(paint)
	if is_rack:
		var center := Vector3(-.28,-.89,0.)
		_box(center,Vector3(1.76,.28,.2),Color("#777979"))
		_box(center+Vector3(0.,-.15,0.),Vector3(1.44,.09,.36),Color("#323c40"))
		for x in [-.39,.39]:
			_box(center+Vector3(x,-.12,0.),Vector3(.14,.12,.66),Color("#697176"))
	else:
		var olive := Color("#68694a")
		var seam := Color("#414635")
		_band(.88,.08,.035,.081,seam)
		_band(.79,.1,.081,.121,olive)
		_band(.694,.092,.121,.149,Color("#d7af53"))
		_band(.567,.162,.149,.166,olive)
		_band(.035,.902,.166,.166,olive)
		_band(-.434,.036,.166,.166,seam)
		_band(-.67,.436,.166,.094,olive)
		_band(-.929,.082,.094,.094,seam)
		for k in 4:
			var spin := Basis(Vector3.RIGHT,k*PI*.5+PI*.25)
			_box(spin*Vector3(-.773,.151,0.),Vector3(.334,.152,.009),olive,spin)
	_builder.index()
	var built := _builder.commit()
	_builder = null
	return built
