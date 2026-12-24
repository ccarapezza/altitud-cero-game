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
		_builder.set_color(tint.srgb_to_linear())
		_builder.add_vertex(rotation_basis*vertices[idx]+at)

func _box(at: Vector3, size: Vector3, tint: Color, rotation_basis := Basis.IDENTITY) -> void:
	var part := BoxMesh.new()
	part.size = size
	_part(part,at,tint,rotation_basis)

func _fastener(at: Vector3, axis: Vector3, size: float, tint: Color, sides := 6) -> void:
	var head := CylinderMesh.new()
	head.height = size*.69
	head.radial_segments = sides
	head.rings = 0
	head.bottom_radius = size
	head.top_radius = size*.92
	_part(head,at,tint,Basis(Quaternion(Vector3.UP,axis)))

func _shell(tint: Color) -> void:
	# Perfil continuo, con normales compartidas a ambos lados de la banda.
	var outline := PackedVector2Array([Vector2(-.97,0.),Vector2(-.97,.087),Vector2(-.963,.094),
			Vector2(-.905,.094),Vector2(-.893,.091),Vector2(-.87,.095),Vector2(-.46,.164),
			Vector2(-.451,.167),Vector2(-.442,.167),Vector2(-.43,.166),Vector2(.46,.166),
			Vector2(.527,.164),Vector2(.59,.16),Vector2(.65,.151),Vector2(.71,.137),
			Vector2(.782,.113),Vector2(.841,.079),Vector2(.865,.059),Vector2(.87,.043),
			Vector2(.873,0.)])
	var normals := PackedVector2Array()
	for i in outline.size():
		var diff := outline[mini(outline.size()-1,i+1)]-outline[maxi(0,i-1)]
		normals.append(Vector2(-diff.y,diff.x).normalized())
	const COUNT := 36
	for i in outline.size()-1:
		var band := tint
		if i in [2,7,17]:
			band = Color("#444638")
		if i in [1,3,6,8,16]:
			band = Color("#85846b")
		_builder.set_color(band.srgb_to_linear())
		for j in COUNT:
			for corner: int in [0,1,2,2,1,3]:
				var idx: int = i+(corner&1)
				var theta: float = (j+(corner>>1))*TAU/COUNT
				var radial := Vector3(0.,cos(theta),sin(theta))
				_builder.set_normal(Vector3.RIGHT*normals[idx].x+radial*normals[idx].y)
				_builder.add_vertex(Vector3.RIGHT*outline[idx].x+radial*outline[idx].y)
	_fastener(Vector3(.876,0.,0.),Vector3.RIGHT,.037,Color("#949177"),12)
	_fastener(Vector3(.895,0.,0.),Vector3.RIGHT,.027,Color("#655f4f"),10)
	_fastener(Vector3(.907,0.,0.),Vector3.RIGHT,.015,Color("#978974"),14)

func _build(is_rack: bool) -> ArrayMesh:
	_builder = SurfaceTool.new()
	_builder.begin(Mesh.PRIMITIVE_TRIANGLES)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/carga_exterior.gdshader")
	paint.set_shader_parameter(&"enamel",preload("res://assets/textures/pavimento.png"))
	paint.set_shader_parameter(&"bastidor",is_rack)
	_builder.set_material(paint)
	if is_rack:
		var center := Vector3(-.28,-.89,0.)
		_box(center,Vector3(1.76,.28,.2),Color("#777979"))
		_box(center+Vector3(0.,-.15,0.),Vector3(1.44,.09,.36),Color("#323c40"))
		for side in [-1.,1.]:
			_box(center+Vector3(0.,-.125,.099*side),Vector3(1.74,.034,.041),Color("#94968d"))
			_box(center+Vector3(0.,-.046,.102*side),Vector3(1.50,.107,.012),Color("#474f52"))
			for k in 9:
				var local := Vector3(-.719+.18*k,-.049,.112*side)
				_fastener(center+local,Vector3.BACK*side,.015,Color("#acae9d"))
			for end in [-1.,1.]:
				_box(center+Vector3(.754*end,-.14,.121*side),Vector3(.08,.075,.057),Color("#717375"))
		_box(center+Vector3(.88,-.061,0.),Vector3(.006,.112,.153),Color("#444947"))
		for side in [-1.,1.]:
			_fastener(center+Vector3(.886,-.06,.046*side),Vector3.RIGHT,.016,Color("#c0b594"))
		for x in [-.39,.39]:
			_box(center+Vector3(x,-.12,0.),Vector3(.14,.12,.66),Color("#697176"))
			# Dos puntos de apoyo por puesto. Quedan a la vista tras la suelta.
			var foot := center+Vector3(x,-.26,0.)
			_box(foot,Vector3(.10,.16,.076),Color("#525a5d"))
			_fastener(foot+Vector3(.052,0.,0.),Vector3.RIGHT,.022,Color("#ada895"))
			_box(foot+Vector3(0.,-.055,0.),Vector3(.14,.035,.135),Color("#969992"))
			for side in [-1.,1.]:
				_box(center+Vector3(x,-.097,.34*side),Vector3(.15,.052,.11),Color("#969992"))
				_box(center+Vector3(x,-.093,.26*side),Vector3(.123,.128,.061),Color("#656963"))
				_fastener(center+Vector3(x,-.106,.394*side),Vector3.BACK*side,.031,Color("#a8a995"))
				_box(foot+Vector3(0.,.023,.042*side),Vector3(.082,.086,.012),Color("#2a363a"))
	else:
		var olive := Color("#696848")
		_shell(olive)
		for k in 4:
			var spin := Basis(Vector3.RIGHT,k*PI*.5+PI*.25)
			_box(spin*Vector3(-.773,.151,0.),Vector3(.334,.152,.009),olive,spin)
			_box(spin*Vector3(-.78,.105,0.),Vector3(.304,.016,.024),Color("#525343"),spin)
			_box(spin*Vector3(-.932,.165,0.),Vector3(.022,.122,.013),Color("#89876c"),spin)
	_builder.index()
	var built := _builder.commit()
	_builder = null
	return built
