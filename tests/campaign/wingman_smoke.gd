extends Node
## Ensaya la formación con la escena real y los mismos mandos que el piloto.
var game: Campaign
var failures := 0
var trace := OS.get_cmdline_user_args().has("--trace")

func _ready() -> void:
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
	print("OK     " if ok else "FALLA  ", message)

func _run() -> void:
	await _exercise(&"roll_right", 236, 1300)
	await _exercise(&"pitch_down", 1078, 4500)
	await _exercise(&"pitch_up", 195, 1900)
	game.choose(&"launch")
	var w := game.run.wingman
	var p := game.run.player
	_check_shell(p,w)
	w.position = p.position + Vector3(1.0, 0.0, -3.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_check(w.state == Wingman.State.AVOID, "el riesgo de cruce tiene prioridad")
	game._pause()
	var pose := w.transform
	await get_tree().create_timer(.15, false, true).timeout
	_check(w.transform == pose, "la pausa detiene al numeral")
	game.choose(&"resume")
	for i in 240:
		await get_tree().physics_frame
	_check(w.position.distance_to(p.position) * p.tuning.meters_per_unit > 30, "recupera separación")
	await _check_engine(p,w)
	game._dispose()
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+240
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	print("WingmanSmoke: %d fallo(s)" % failures)
	get_tree().quit(0 if failures == 0 else 1)

func _check_shell(p: Aircraft, w: Wingman) -> void:
	var tanks := p.find_child("Depositos",true,false) as Node3D
	var body := p.find_child("Fuselaje",true,false) as MeshInstance3D
	var first := p.find_child("Matriculas",true,false) as MeshInstance3D
	var second := w.find_child("Matriculas",true,false) as MeshInstance3D
	_check(tanks != null and tanks.visible, "depósitos montados en Trueno")
	if not body or not first or not second:
		_check(false, "faltan piezas del exterior")
		return
	var skin := _finish(body, "Camuflaje")
	_check(skin != null and skin.albedo_texture != null and skin.ao_texture != null
		and skin.roughness_texture != null and skin.metallic_texture != null
		and skin.normal_enabled and skin.normal_texture != null
		and (body.mesh.surface_get_format(0) & Mesh.ARRAY_FORMAT_TEX_UV) != 0, "UV, pintura y materiales del fuselaje")
	_check_finishes(p.jet_exterior)
	var a := first.get_active_material(0) as BaseMaterial3D
	var b := second.get_active_material(0) as BaseMaterial3D
	_check(a != null and b != null and a.albedo_texture != null and a.albedo_texture == b.albedo_texture
		and a.uv1_offset.y == 0 and b.uv1_offset.y == .5, "matrículas independientes en un solo atlas")
	_check_paint(first,p.jet_exterior)
	var glass := p.find_child("Cristal",true,false) as MeshInstance3D
	_check(glass != null and glass.material_override is ShaderMaterial
		and glass.material_override.shader == preload("res://shaders/cristal.gdshader")
		and glass.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "cristal separado del marco")

func _check_paint(markings: MeshInstance3D, shell: JetExterior) -> void:
	var quadrants := {}
	var vertices: PackedVector3Array = markings.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for vertex in vertices:
		quadrants[Vector2(signf(vertex.x),signf(vertex.z))] = true
	_check(quadrants.size()==4 and markings.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
		"la matrícula va a proa y popa en ambas bandas sin proyectar sombra")
	var covered := true
	for name_part in ["Deriva","EstabilizadorBabor","EstabilizadorEstribor"]:
		var piece := shell.get_node(name_part) as MeshInstance3D
		var finish := _finish(piece,"Camuflaje")
		covered = covered and finish!=null and finish.normal_enabled and not _finish(piece,"Aluminio")
	_check(covered,"deriva y estabilizadores con relieve y cantos pintados")

	var copy := game.mission.airframe.exterior.instantiate() as JetExterior
	var plates := copy.get_node("Matriculas") as MeshInstance3D
	var atlas := [preload("res://assets/models/a4b_matriculas.png"), preload("res://assets/models/a4b_numerales.png")]
	var correct := true
	for i: int in [0,1,2,3,0]:
		copy.assign(game.mission.roster.aircraft(i),true)
		var code := plates.get_active_material(0) as StandardMaterial3D
		var digits := copy.door_numbers() as StandardMaterial3D
		correct = correct and code.albedo_texture==atlas[i>>1] and code.uv1_offset.y==(i%2)*.5 \
			and digits.albedo_texture==code.albedo_texture and digits.uv1_offset.y==code.uv1_offset.y \
			and digits.uv1_offset.x>.5 and digits.uv1_scale.y==.5
	copy.free()
	_check(correct,"las cuatro matrículas y las cifras del tren cambian juntas, incluso al volver a Uno")

func _finish(piece: MeshInstance3D, finish: String) -> BaseMaterial3D:
	var index := (piece.mesh as ArrayMesh).surface_find_by_name(finish)
	return piece.get_active_material(index) as BaseMaterial3D if index >= 0 else null

func _has_crease(piece: MeshInstance3D, finish: String) -> bool:
	# Las costuras UV pueden duplicar vértices sin interrumpir la iluminación.
	var mesh := piece.mesh as ArrayMesh
	var arrays := mesh.surface_get_arrays(mesh.surface_find_by_name(finish))
	var positions: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var seen: Dictionary[Vector3, Vector3] = {}
	for i in positions.size():
		var point := positions[i]
		if seen.has(point) and seen[point].dot(normals[i]) < .999:
			return true
		seen[point] = normals[i]
	return false

func _check_finishes(shell: JetExterior) -> void:
	for part in ["Fuselaje","Tomas","Depositos","Sonda","Antenas","Cabina"]:
		var piece := shell.get_node(part) as MeshInstance3D
		_check(_finish(piece,"Camuflaje") != null and not _has_crease(piece,"Camuflaje"),
			"normales continuas sobre la pintura de " + part)
	var probe := shell.get_node("Sonda") as MeshInstance3D
	var metal := _finish(probe,"Aluminio")
	var rubber := _finish(probe,"Caucho")
	_check(metal and rubber and metal.metallic > .95 and rubber.metallic == 0.
		and metal.roughness < rubber.roughness and _has_crease(probe,"Aluminio"),
		"sonda con cantos duros y acabados de metal y caucho separados")
	var seat := shell.get_node("Puesto") as MeshInstance3D
	var fabric := _finish(seat,"Tejido")
	var visor := _finish(shell.get_node("Piloto"),"Visor")
	_check(fabric and visor and fabric.roughness > .8 and visor.roughness < .2,
		"arnés mate y visor pulido")

func _check_engine(p: Aircraft, w: Wingman) -> void:
	var shell := p.jet_exterior
	if not shell or not w.jet_exterior:
		_check(false, "faltan los exteriores del A-4B")
		return
	Input.action_press(&"throttle_up")
	for i in 100:
		await get_tree().physics_frame
	Input.action_release(&"throttle_up")
	_check(is_equal_approx(shell.power,p.jet.spool) and shell.power > .7 and shell.power < p.throttle
		and absf(shell.power - w.jet_exterior.power) > .01, "la tobera sigue el régimen propio y la inercia de la turbina")
	game.settings.reduced = true
	game.run.apply_settings(game.settings)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not shell.exhaust.visible and not w.jet_exterior.exhaust.visible and shell.nozzle.visible,
		"reducir movimiento elimina la distorsión y conserva la tobera")
	game.settings.reduced = false
	game.run.apply_settings(game.settings)
	await get_tree().process_frame
	_check(shell.exhaust.visible, "se recupera el efecto térmico")
	p.reset_state(p.position,p.orient,p.speed,1.,0.)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(shell.power == 0. and not shell.exhaust.visible, "sin combustible al reiniciar, el escape se enfría")
	game.south.squall(1.)
	_check(game.south.mist.get_shader_parameter(&"weather") == 1., "el chubasco alcanza la bruma")

func _exercise(action: StringName, hold: int, ticks: int) -> void:
	game.choose(&"launch")
	var w := game.run.wingman
	var p := game.run.player
	# La prueba de cobertura necesita empezar cerca del mar, incluso si
	# la misión incluye antes una cita en altura.
	if action == &"pitch_up":
		p.reset_state(Vector3.UP*300./p.tuning.meters_per_unit,Basis.IDENTITY,45.,.5,.7)
		w.deploy()
	var seen := {}
	var last := w.position
	var gap := INF
	var low := INF
	var span := 0.0
	var peak := 0.0
	var previous := -1
	var mpu := p.tuning.meters_per_unit
	for i in ticks:
		if i == 120:
			Input.action_press(action)
		if i == 120 + hold:
			Input.action_release(action)
		await get_tree().physics_frame
		if not is_instance_valid(w):
			_check(false, "la salida terminó antes de la prueba")
			break
		var rel := (w.position - p.position) * mpu
		if trace and (i%240 == 0 or previous != w.state):
			print("%s %.2f s %s rel %.1f %.1f %.1f v %.1f" % [action,i/120.0,Wingman.State.keys()[w.state],rel.x,rel.y,rel.z,w.speed_mps])
		previous = w.state
		seen[w.state] = true
		gap = minf(gap, rel.length())
		low = minf(low, w.position.y * mpu)
		span = maxf(span, rel.length())
		peak = maxf(peak, last.distance_to(w.position) * mpu * 120.0)
		last = w.position
		if w.basis.y.y < .25:
			_check(false, "el numeral se invirtió")
			break
	Input.action_release(action)
	_check(peak < 286.0 and low > 31.9 and gap > 16.0, "%s sin saltos, cota mínima %.1f m, separación mínima %.1f m" % [action,low,gap])
	_check(seen.has(Wingman.State.BREAK_AWAY) and seen.has(Wingman.State.REJOIN), "rompe y vuelve por decisión propia")
	if is_instance_valid(w):
		if action == &"pitch_up":
			_check(w.state == Wingman.State.COVER and w.position.y > p.position.y, "mantiene cobertura sobre el rasante")
		else:
			_check(w.state == Wingman.State.FORMATION and w.position.distance_to(p.position)*mpu < 70.0, "recupera formación tras separarse hasta %.1f m" % span)
	game._dispose()
	await get_tree().process_frame
