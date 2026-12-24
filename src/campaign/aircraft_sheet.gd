class_name AircraftSheet
extends Control
## Lámina del parte. El avión vive en un mundo propio, en metros. Tanto
## el dibujo como las referencias usan la proyección de la misma cámara.
signal view_changed

const HEAD := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")
const TEXT := preload("res://assets/fonts/NotoSans-SemiBold.ttf")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const IVORY := Color("#f4efdd")
const GOLD := Color("#ffc073")
const SKY := Color("#92cbe8")
const PALE := Color("#c1d9e2")
const DARK := Color("#081722")
const RULE := Color("#92cbe850")
const PAGE := Vector2(1920,1080)
const PLATE := Rect2(348,160,1224,568)
const TURN := .55
const LEAD := .29
const TRACE := .45
const STAGGER := .055
const DISTANCE := 40.

var mission: MissionDef
var views: Array[AircraftDiagram] = []
var index := 0
var plane: Node3D
var camera := Camera3D.new()
var view := SubViewport.new()
var reduced := false
var use_pad: bool:
	get: return Bindings.use_pad
var loading := false
var _registration := ""
var _paper := ShaderMaterial.new()
var _age := 0.
var _from: Vector3
var _center: Vector3
var _height: float
var _hover := -1
var _tabs: Array[Rect2] = []
var _pins: Array[AircraftCallout] = []
var _points := PackedVector3Array()
var _ends := PackedVector2Array()
var _was_2d := false

func _enter_tree() -> void:
	# La lámina tapa toda la portada. Evitar dibujar el mar detrás del papel.
	_was_2d = get_viewport().disable_3d
	get_viewport().disable_3d = true

func _exit_tree() -> void:
	get_viewport().disable_3d = _was_2d

func setup(data: MissionDef, still: bool) -> void:
	mission = data
	Bindings.changed.connect(queue_redraw)
	reduced = still
	views = data.airframe.diagrams
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var paper := ColorRect.new()
	paper.show_behind_parent = true
	paper.mouse_filter = MOUSE_FILTER_IGNORE
	_paper.shader = preload("res://shaders/lamina.gdshader")
	paper.material = _paper
	add_child(paper)
	paper.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)
	_layout()
	_build_model()
	var width := 0.
	for diagram in views:
		var w := ceilf(TEXT.get_string_size(diagram.title,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x)+56.
		_tabs.append(Rect2(width,686,w,50))
		width += w
	for i in _tabs.size():
		_tabs[i].position.x += (PAGE.x-width)*.5+32.
	mouse_exited.connect(_set_hover.bind(-1))
	_select(0,true)

func _layout() -> void:
	_paper.set_shader_parameter(&"extent",size)
	queue_redraw()

func _light(direction: Vector3, tint: Color, energy: float, shadows := false) -> void:
	var lamp := DirectionalLight3D.new()
	lamp.light_color = tint
	lamp.light_energy = energy
	lamp.shadow_enabled = shadows
	lamp.directional_shadow_max_distance = 80.
	view.add_child(lamp)
	lamp.look_at_from_position(direction,Vector3.ZERO)

func _build_model() -> void:
	view.size = Vector2i(PLATE.size)
	view.transparent_bg = true
	view.own_world_3d = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ONCE
	view.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(view)
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#c2dafa")
	env.ambient_light_energy = .52
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	camera.environment = env
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	view.add_child(camera)
	_light(Vector3(5.,7.,4.),Color("#ffedcf"),1.26,true)
	_light(Vector3(-4.,2.,-4.),Color("#c4eaff"),1.39)
	_light(Vector3(4.,-5.,2.),Color("#ffeed6"),.75)
	plane = mission.airframe.exterior.instantiate() as Node3D
	view.add_child(plane)
	var lead := mission.roster.aircraft(0) if mission.roster else null
	if lead:
		_registration = lead.registration
	if plane is JetExterior:
		plane.power = 0.
		plane.reduce_motion = true
		plane.assign(lead)
	var kit := mission.weapons()
	if kit:
		kit.install(plane)

func _references(items: Array[AircraftCallout], right: bool) -> void:
	var start := _pins.size()
	var kit := mission.weapons()
	for item in items:
		if not item:
			continue
		var at := item.location(mission.airframe.probe_m,kit)
		if at.is_finite():
			_pins.append(item)
			_points.append(at)
	var count := _pins.size()-start
	var gap := minf(299.,558./maxi(1,count))
	for i in count:
		var y := 440.+(i-(count-1)*.5)*gap
		_ends.append(Vector2(1524. if right else 396.,y))

func _select(next: int, initial := false) -> void:
	index = next
	var diagram := views[index]
	_from = camera.basis.z if not initial else diagram.direction.normalized().rotated(Vector3.UP,.1)
	_center = camera.position-_from*DISTANCE if not initial else diagram.center_m
	_height = camera.size if not initial else diagram.height_m*1.09
	_pins.clear()
	_points.clear()
	_ends.clear()
	_references(diagram.left,false)
	_references(diagram.right,true)
	_age = _duration() if reduced else 0.
	set_process(true)
	_process(0.)
	if not initial:
		view_changed.emit()

func next_view() -> void:
	if views.size()>1:
		_select((index+1)%views.size())

func _duration() -> float:
	return maxf(TURN,LEAD+TRACE+STAGGER*(_pins.size()-1))

func _process(delta: float) -> void:
	var moving := _age<TURN or delta==0.
	_age += delta
	if moving:
		var diagram := views[index]
		var t := smoothstep(0.,TURN,_age)
		var target := _center.lerp(diagram.center_m,t)
		var direction := _from.slerp(diagram.direction.normalized(),t)
		camera.size = lerpf(_height,diagram.height_m,t)
		var up := Vector3.UP if absf(direction.y)<.9999 else Vector3.FORWARD*signf(direction.y)
		camera.look_at_from_position(target+direction*DISTANCE,target,up)
		view.render_target_update_mode = SubViewport.UPDATE_ONCE
	queue_redraw()
	if _age>=_duration():
		set_process(false)

func status(busy: bool) -> void:
	if loading != busy:
		loading = busy
		queue_redraw()

func _set_hover(i: int) -> void:
	if i != _hover:
		_hover = i
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if i>=0 else CURSOR_ARROW
		queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if views.size()<2 or not event is InputEventMouse:
		return
	var local: Vector2 = event.position-(size-PAGE)*.5
	for i in _tabs.size():
		if _tabs[i].has_point(local):
			_set_hover(i)
			if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
				if i!=index:
					_select(i)
				accept_event()
			return
	_set_hover(-1)

func _line(a: Vector2, b: Vector2, tint := RULE, weight := 1.) -> void:
	draw_line(a,b,tint,weight,true)

func _word(at: Vector2, value: String, font: Font, px: int, tint: Color, width: float, align := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var length := font.get_string_size(value,align,-1,px).x
	if length > width:
		px = maxi(16,floori(px*width/length))
	draw_string(font,at,value,align,width,px,tint)

func _header() -> void:
	var at := Vector2(107,83)
	for r in [36.,24.,12.]:
		draw_circle(at,r,IVORY if r==24. else SKY,true,-1,true)
	var service := mission.airframe.service
	var unit := mission.unit if service.is_empty() else service+"    /    "+mission.unit
	_word(Vector2(171,56),unit.to_upper(),MONO,21,SKY,810)
	var title := mission.airframe.designation.to_upper()
	_word(Vector2(168,131),title,HEAD,81,IVORY,676)
	var end := minf(676.,HEAD.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,81).x)
	_word(Vector2(200+end,121),_registration,MONO,38,GOLD,180)
	var facts := mission.airframe.facts
	var span := 810./maxi(1,facts.size())
	var x := 1038.
	for key in facts:
		_word(Vector2(x,68),key.to_upper(),MONO,21,SKY,span-18.)
		_word(Vector2(x,121),facts[key],HEAD,53,IVORY,span-18.)
		x += span
	_line(Vector2(72,157),Vector2(1848,157))

func _callout(i: int) -> void:
	var u := smoothstep(0.,TRACE,_age-LEAD-STAGGER*i)
	if u<=0.:
		return
	var anchor := PLATE.position+camera.unproject_position(plane.to_global(_points[i]))
	var end := _ends[i]
	var right := end.x>PAGE.x*.5
	var sign_x := 1. if right else -1.
	var item := _pins[i]
	var path := PackedVector2Array([anchor])
	for bend in item.guides:
		path.append(anchor+bend)
	var start := path[-1]
	var dx := minf(absf(end.y-start.y),maxf(0.,absf(end.x-start.x)-25.))
	path.append(Vector2(start.x+sign_x*dx,end.y))
	var tip := end+Vector2(324.*sign_x,0)
	path.append(tip)
	var length := 0.
	for k in range(1,path.size()):
		length += path[k-1].distance_to(path[k])
	var route := PackedVector2Array([anchor])
	var left := length*u
	for k in range(1,path.size()):
		var point := path[k]
		var last := route[-1]
		var dist := last.distance_to(point)
		if dist>.01:
			route.append(last.move_toward(point,left))
			left -= dist
			if left<=0.:
				break
	var gold := Color(GOLD,minf(1.,u*4.))
	draw_polyline(route,Color(DARK,.67*u),4.,true)
	draw_polyline(route,gold,1.65,true)
	draw_circle(anchor,9.,Color(DARK,.82*gold.a),true,-1,true)
	draw_circle(anchor,8.,gold,false,1.8,true)
	draw_circle(anchor,3.,gold,true,-1,true)
	var alpha := smoothstep(.42,1.,u)
	if alpha>0.:
		var x := minf(end.x,tip.x)
		_word(Vector2(x,end.y-14.),item.title.to_upper(),HEAD,34,Color(IVORY,alpha),324.)
		draw_multiline_string(TEXT,Vector2(x,end.y+34.),item.text,HORIZONTAL_ALIGNMENT_LEFT,324.,22,-1,Color(PALE,alpha))

func _switch() -> void:
	if views.size()<2:
		return
	ControlGlyphs.line(self,MONO,_tabs[0].position+Vector2(-158,34),"{switch_presentation}",24,PALE,142,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in views.size():
		var area := _tabs[i]
		var tint := GOLD if i==index else (IVORY if i==_hover else SKY)
		if i==index or i==_hover:
			draw_rect(area,Color(tint,.08))
		_line(area.position+Vector2(0,area.size.y),area.end,tint if i==index else RULE,3. if i==index else 1.)
		_word(area.position+Vector2(0,34),views[i].title,TEXT,23,tint,area.size.x,HORIZONTAL_ALIGNMENT_CENTER)

func _brief() -> void:
	var margin := (size.x-PAGE.x)*.5
	draw_rect(Rect2(-margin,756,size.x,196),Color("#102634"))
	draw_rect(Rect2(-margin,952,size.x,size.y-952),DARK)
	_line(Vector2(-margin,756),Vector2(PAGE.x+margin,756))
	_word(Vector2(72,802),mission.date,MONO,21,GOLD,340.)
	_word(Vector2(71,868),mission.title.to_upper(),HEAD,67,IVORY,340.)
	_word(Vector2(72,914),mission.station.to_upper(),MONO,22,SKY,340.)
	_line(Vector2(430,787),Vector2(430,921))
	var brief_width := 877. if not mission.briefing_note.is_empty() else 1366.
	_word(Vector2(478,802),mission.configuration.to_upper(),MONO,21,GOLD,brief_width)
	draw_multiline_string(TEXT,Vector2(478,844),mission.brief,HORIZONTAL_ALIGNMENT_LEFT,brief_width,23,-1,IVORY)
	if not mission.briefing_note.is_empty():
		_line(Vector2(1393,787),Vector2(1393,921))
		_word(Vector2(1435,802),mission.briefing_note_title.to_upper(),MONO,20,SKY,413.)
		draw_multiline_string(TEXT,Vector2(1435,844),mission.briefing_note,HORIZONTAL_ALIGNMENT_LEFT,413.,22,-1,PALE)
	if mission.briefing and mission.briefing.in_person:
		var note := "Preparando hangar…" if loading else "Hangar listo"
		_word(Vector2(1330,997),note.to_upper(),MONO,19,GOLD if loading else SKY,518.,HORIZONTAL_ALIGNMENT_RIGHT)

	ControlGlyphs.line(self,TEXT,Vector2(1315,1039),"{ui_accept}  Elegir      {ui_cancel}  Volver",23,PALE,533,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	if not mission:
		return
	draw_set_transform((size-PAGE)*.5)
	_header()
	draw_texture_rect(view.get_texture(),PLATE,false)
	for i in _pins.size():
		_callout(i)
	_switch()
	_brief()
