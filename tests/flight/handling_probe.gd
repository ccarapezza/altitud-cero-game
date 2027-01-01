extends Node
## Respuesta del A-4B en el bucle de campaña. El último argumento es opcional.
## godot --headless --fixed-fps 120 res://tests/FlightHandling.tscn -- /tmp/vuelo.csv

const HZ := 120
var game: Campaign
var file: FileAccess
var failures := 0

func _ready() -> void:
	if Engine.physics_ticks_per_second != HZ:
		push_error("La serie de referencia espera física a 120 Hz.")
		get_tree().quit(1)
		return
	var args := OS.get_cmdline_user_args()
	if not args.is_empty():
		file = FileAccess.open(args[0], FileAccess.WRITE)
		if file == null:
			get_tree().quit(1)
			return
		file.store_line("caso,tick,entrada,gas,nudos,altura_m,inclinacion_der,cabeceo,trayectoria,curso,viraje_deg_s,carga,camara,este_m,sur_m,rotacion_deg,fov")
	game = preload("res://scenes/Campaign.tscn").instantiate()
	add_child(game)
	game.settings = Campaign.DEFAULTS.duplicate()
	_run.call_deferred()

func _check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
	print("OK     " if ok else "FALLA  ", label)

func _run() -> void:
	var right := await _case("alabeo", true, &"roll_right", 42)
	var left := await _case("izquierda", true, &"roll_left", 42)
	_check(right[1].bank < .12 and right[36].bank > 30 and right[36].bank < 55,
		"alabeo progresivo al pulsar y respuesta visible en 300 ms")
	_check(right[43].bank > right[42].bank and absf(right.back().bank) < .5,
		"la nivelación al soltar es progresiva")
	_check(absf(right.back().track + left.back().track) < .01, "simetría izquierda / derecha")
	var reversal := 0.0
	var peak: float = right[42].camera
	for i in range(42, right.size()):
		peak = maxf(peak, right[i].camera)
		reversal = maxf(reversal, peak - right[i].camera)
	_check(reversal < .1 and right[162].camera > right[42].camera,
		"la cámara acompaña el final del viraje, retroceso máx. %.3f°" % reversal)

	var slow := await _case("gas_bajo", true, &"roll_right", 42, .20)
	var fast := await _case("gas_alto", true, &"roll_right", 42, .95)
	_check(slow[62].rate > fast[62].rate and slow[62].fov < fast[62].fov, "la velocidad abre el viraje y el campo visual")
	game.settings.reduced = true
	var reduced := await _case("reducido", true, &"roll_right", 42, .95)
	_check(absf(reduced[62].fov-reduced[0].fov)<.01 and reduced[62].fov<fast[62].fov,
		"movimiento reducido conserva el campo visual")
	game.settings.reduced = false
	var a := await _case("manual_34", false, &"roll_right", 34)
	var b := await _case("manual_35", false, &"roll_right", 35)
	var c := await _case("manual_56", false, &"roll_right", 56)
	var d := await _case("manual_57", false, &"roll_right", 57)
	for pair: Array in [[a,b],[c,d]]:
		var bank1: float = pair[0].back().bank
		var bank2: float = pair[1].back().bank
		_check(bank1 > 20 and bank2 > bank1 and bank2-bank1 < 2.0, "manual, 1 tick de diferencia, %.2f° / %.2f°" % [bank1,bank2])
	_check(a.back().alt < 299, "en manual el viraje sin compensar pierde altura")
	var climb := await _case("ascenso_sostenido", true, &"pitch_down", 120)
	var dive := await _case("solo_descenso", true, &"pitch_up", 144)
	_check(absf(climb.back().track) < .01 and absf(dive.back().track) < .01, "subir o bajar no introduce guiñada")
	_check(climb.back().alt > 380.0 and dive.back().alt > 40 and dive.back().alt < 135, "recorrido vertical y recuperación")
	var tap := await _case("subir_manual", false, &"pitch_down", 24)
	var fine := await _case("toque_manual", false, &"pitch_down", 12)
	_check(fine.back().path > .05 and fine.back().path < tap.back().path and tap.back().path < 5.5,
		"toques de cabeceo manuales, %.2f° / %.2f°" % [fine.back().path,tap.back().path])
	for assisted in [true, false]:
		var label := "asistido" if assisted else "manual"
		_revolution(await _case("tonel_"+label, assisted, &"roll_right", 270), 270, "tonel "+label)
		_revolution(await _case("rulo_"+label, assisted, &"pitch_down", 1160), 1160, "rulo "+label)
		_revolution(await _case("exterior_"+label, assisted, &"pitch_up", 1820, .5, 1000.), 1820, "rulo exterior "+label)
	if file:
		file.close()
	_stress()
	game.music.stop()
	game.click.stop()
	var drain := Time.get_ticks_msec()+220
	while Time.get_ticks_msec() < drain:
		await get_tree().process_frame
	print("FlightHandling: %d fallo(s)" % failures)
	get_tree().quit(0 if failures==0 else 1)

func _revolution(trace: Array[Dictionary], ticks: int, label: String) -> void:
	var duration := 0.0
	var peak := 0.0
	var lost := false
	for i in range(1, ticks+1):
		var sample := trace[i]
		peak = maxf(peak, sample.camera_step)
		lost = lost or sample.gloc or sample.sweep < trace[i-1].sweep - .01
		if sample.sweep >= 360 and duration == 0.0:
			duration = float(i)/HZ
	_check(duration > 0.0 and not lost and peak < 4.0,
		"%s · vuelta continua en %.2f s, salto máximo de cámara %.2f°" % [label, duration, peak])

func _stress() -> void:
	# Salir del corredor de Trueno para probar límites con margen de altura.
	var p := Aircraft.new()
	p.tuning = preload("res://data/campaign/a4b_flight.tres")
	add_child(p)
	p.set_physics_process(false)
	var start := Vector3.UP * 1800
	var dt := 1.0 / HZ
	# Viraje nivelado con el mando de profundidad justo para compensar la carga.
	var angle := deg_to_rad(28.2)
	p.reset_state(start, Basis(Vector3.RIGHT, angle), 407.0 / (1.94384 * p.tuning.meters_per_unit), .665, 1.)
	p.intent.pitch = (1.0 / cos(angle) - 1.0) / p.jet.profile.pull_g
	for i in 2*HZ:
		p.step(dt)
	var before := _course(p.velocity)
	p.step(dt)
	var rate := (_course(p.velocity)-before) * HZ
	var expected := 1091.0 * tan(angle) / p.speed_kn()
	_check(absf(rate / expected - 1.0) < .04 and absf(p.velocity.y) < .15 and absf(p.speed_kn()-407) < 1,
		"%.1f kt, 28,2° de inclinación, %.3f°/s frente a %.3f°/s" % [p.speed_kn(), rate, expected])
	p.intent.release()
	p.reset_state(start, Basis.IDENTITY, 45.0, .5, 1.0)
	p.intent.throttle = 1.0
	for i in 60:
		p.step(dt)
	_check(p.jet.spool > .5 and p.jet.spool < p.throttle, "la turbina tarda en alcanzar el gas pedido")
	p.intent.release()
	for i in 4*HZ:
		p.step(dt)
	_check(p.speed > 45.5 and p.jet.spool > .66, "la potencia acelera el avión con el mando centrado")

	_release(p, start)
	_rudder(p, start)
	p.reset_state(start, Basis.IDENTITY, 24.0, .5, 1.0)
	p.intent.pitch = 1.0
	var stalled := false
	for i in 2*HZ:
		p.step(dt)
		stalled = stalled or (p.is_stalled() and p.stall_warning())
	_check(stalled and p.speed < 24.0, "tirar a poca velocidad puede provocar pérdida con aviso")
	p.intent.release()
	for i in 3*HZ:
		p.step(dt)
	# Aún sube muy inclinado. La carga de equilibrio en ascenso es cos(trayectoria).
	_check(not p.is_stalled() and not p.stall_warning() and absf(p.g_load()-cos(p.jet.path)) < .04,
		"descargar el ala recupera la sustentación de equilibrio en ascenso")
	p.intent.pitch = -1.0
	for i in 3*HZ:
		if p.jet.path < .13:
			break
		p.step(dt)
	p.intent.release()
	for i in HZ:
		p.step(dt)
	_check(p.g_load() > .9 and absf(p.jet.path) < .20, "al volver al horizonte se recupera 1 G")

	p.reset_state(start, Basis.IDENTITY, 45.0, .5, 1.0)
	p.intent.roll = 1.0
	for i in HZ:
		p.step(dt)
	p.intent.roll = -1.0
	p.step(dt)
	_check(p.jet.roll_rate > 0, "al invertir el mando primero se frena el alabeo")
	var resets := p.jet.reset_count
	var inverted := false
	var stable := true
	for i in 20*HZ:
		if i > 0 and i % (4*HZ) == 0:
			p.intent.roll *= -1.0
		p.intent.pitch = .7 * sin(i * dt * 1.5)
		p.step(dt)
		inverted = inverted or p.orient.y.y < -.8
		stable = stable and p.position.is_finite() and p.velocity.is_finite() \
			and absf(p.orient.determinant() - 1.0) < .001 and absf(p.g_load()) <= p.tuning.max_load + .001
	_check(stable and inverted and p.jet.reset_count == resets, "veinte segundos de maniobras e inversiones sin saltos ni reinicios")
	p.queue_free()

## Soltar los mandos en asistido no debe sentirse como una maniobra contraria.
func _release(p: Aircraft, start: Vector3) -> void:
	var dt := 1.0/HZ
	p.intent.release()
	p.reset_state(start, Basis.IDENTITY, 45.0, .6, 1.0)
	p.intent.assisted = true
	p.intent.pitch = 1.0
	for i in HZ/2:
		p.step(dt)
	var climb := p.jet.path
	p.intent.release()
	var low := 99.0
	for i in 5*HZ:
		p.step(dt)
		low = minf(low, p.g_load())
		if i == HZ/2:
			climb = p.jet.path/climb
	_check(low > -2.0 and climb > .8 and absf(p.jet.path) < .01,
		"al soltar tras tirar se conserva la trepada y se nivela sin golpe, mín. %.1f G" % low)
	p.reset_state(start, Basis.IDENTITY, 45.0, .6, 1.0)
	p.intent.roll = 1.0
	for i in 42:
		p.step(dt)
	var peak := p.jet.roll_rate
	p.intent.release()
	var back := 0.0
	for i in 3*HZ:
		p.step(dt)
		back = maxf(back, -p.jet.roll_rate)
	_check(back < peak*.6 and absf(p.bank_deg()) < .5, "las alas vuelven más despacio que con la palanca, %.0f°/s" % rad_to_deg(back))
	p.intent.assisted = false

## El timón cruza el avión, curva el rumbo y se asienta al soltarlo.
func _rudder(p: Aircraft, start: Vector3) -> void:
	var dt := 1.0/HZ
	var tracks: Array[float] = []
	for side: float in [1.0, -1.0]:
		p.intent.release()
		p.reset_state(start, Basis.IDENTITY, 45.0, .6, 1.0)
		p.intent.assisted = true
		for i in HZ:
			p.step(dt)
		if side > 0.0:
			_check(p.jet.slip == 0.0, "sin timón el vuelo asistido queda coordinado")
		var height := p.altitude_m()
		p.intent.yaw = side
		for i in 2*HZ:
			p.step(dt)
		var nose := wrapf(_course(p.orient.x)-_course(p.velocity), -180., 180.)
		var bank := -p.bank_deg()
		_check(nose*side > 4. and nose*side < 8. and bank*side > 2. and bank*side < 12.,
			"timón a fondo · morro %.1f° fuera de la trayectoria, alas %.1f°" % [nose, bank])
		p.intent.yaw = 0.
		for i in 3*HZ:
			p.step(dt)
		tracks.append(_course(p.velocity))
		_check(absf(rad_to_deg(p.jet.slip)) < .05 and absf(p.bank_deg()) < .5 and absf(p.altitude_m()-height) < 6.,
			"al soltar el timón el morro vuelve a la trayectoria sin perder altura")
	_check(tracks[0] > 6. and absf(tracks[0]+tracks[1]) < .05, "el timón desvía el rumbo igual a ambos lados, %.1f°" % tracks[0])
	# Mando cruzado en manual: las alas inclinadas y el timón contrario resbalan sin virar tanto.
	var drift: Array[float] = []
	for pedal: float in [0., -1.]:
		p.intent.release()
		p.intent.assisted = false
		p.reset_state(start, Basis(Vector3.RIGHT, .5), 45.0, .6, 1.0)
		p.intent.yaw = pedal
		for i in HZ:
			p.step(dt)
		drift.append(_course(p.velocity))
	_check(drift[1] < drift[0]-2., "cruzar los mandos frena el viraje, %.1f° en lugar de %.1f°" % [drift[1],drift[0]])
	var spins: Array[float] = []
	for pedal: float in [0., 1., -1.]:
		p.intent.release()
		p.reset_state(start, Basis.IDENTITY, 20.0, .3, 1.0)
		p.intent.pitch = 1.
		p.intent.roll = 1. if pedal <= 0. else 0.
		p.intent.yaw = pedal
		for i in 2*HZ:
			p.step(dt)
			if i == HZ:
				spins.append(p._spin)
	_check(spins[0] > .05 and spins[1] > .05 and spins[2] < spins[0]*.5,
		"en pérdida el timón inicia el tirabuzón y el contrario lo corta, %.2f / %.2f / %.2f rad/s" % spins)
	p.intent.release()
	_blades()

## El timón del modelo sigue al pedal. Derecha es +Z, del lado del ala derecha.
func _blades() -> void:
	for id in ["trueno","sheffield"]:
		var mission := load("res://data/campaign/"+id+".tres") as MissionDef
		var p := Aircraft.new()
		p.tuning = mission.airframe.flight
		p.exterior = mission.airframe.exterior
		add_child(p)
		p.set_physics_process(false)
		p.reset_state(Vector3.UP*500.,Basis.IDENTITY,p.tuning.speed_start,.6,1.)
		p.intent.assisted = true
		var blade := p.jet_exterior.get_node("Timon") as MeshInstance3D
		var box := blade.mesh.get_aabb()
		var edge := Vector3(box.position.x,box.get_center().y,0.)
		var at := PackedFloat32Array()
		for pedal: float in [1.,-1.,0.]:
			p.intent.yaw = pedal
			for i in HZ:
				p.step(1./HZ)
			at.append((blade.transform*edge).z)
		var hinge := p.jet_exterior.rudder_hinge_m
		var fixed := true
		p.jet_exterior.steer(Vector3(0.,0.,1.))
		for point in hinge:
			fixed = fixed and (blade.transform*point).distance_to(point)<.001
		_check(at[0]>.15 and absf(at[0]+at[1])<.001 and absf(at[2])<.0001 and fixed,
			"%s · el timón gira sobre su bisagra, borde a %.0f cm" % [id,at[0]*100.])
		_flaps(p,id)
		p.free()

## Altura que gana el borde de fuga de cada superficie al mover la palanca.
func _flaps(p: Aircraft, id: String) -> void:
	var model := p.jet_exterior
	var moves: Array[PackedFloat32Array] = []
	for stick: Vector2 in [Vector2(1.,0.),Vector2(-1.,0.),Vector2(0.,1.),Vector2(0.,-1.),Vector2.ZERO]:
		p.reset_state(Vector3.UP*500.,Basis.IDENTITY,p.tuning.speed_start,.6,1.)
		p.intent.yaw = 0.
		p.intent.roll = stick.x
		p.intent.pitch = stick.y
		for i in HZ/2:
			p.step(1./HZ)
		var row := PackedFloat32Array()
		for part: String in ["AleronBabor","AleronEstribor","ElevadorBabor","ElevadorEstribor"]:
			var blade := model.get_node(part) as MeshInstance3D
			var box := blade.mesh.get_aabb()
			var edge := Vector3(box.position.x,box.get_center().y,box.get_center().z)
			row.append((blade.transform*edge).y-edge.y)
		moves.append(row)
	var right := moves[0]
	var left := moves[1]
	_check(right[1]>.05 and right[0]<-.05 and absf(right[0]+right[1])<.02 and absf(right[2])+absf(right[3])<.0001
		and left[0]>.05 and left[1]<-.05,"%s · alerones opuestos, sube el del lado del alabeo (%.0f cm)" % [id,right[1]*100.])
	_check(moves[2][2]>.08 and absf(moves[2][2]-moves[2][3])<.001 and moves[3][2]<-.08 and absf(moves[2][0])<.0001,
		"%s · el elevador sube al tirar (%.0f cm)" % [id,moves[2][2]*100.])
	var rest := 0.
	for value in moves[4]:
		rest = maxf(rest,absf(value))
	var fixed := true
	model.steer(Vector3.ONE)
	for side in [-1,1]:
		var suffix := "Babor" if side<0 else "Estribor"
		for pair: Array in [["Aleron",model.aileron_hinge_m],["Elevador",model.elevator_hinge_m]]:
			var hinge: PackedVector3Array = pair[1]
			var blade := model.get_node(String(pair[0])+suffix) as Node3D
			for point in hinge:
				var at := point*Vector3(1.,1.,side)
				fixed = fixed and (blade.transform*at).distance_to(at)<.001
	_check(fixed and rest<.0001,"%s · las bisagras no se desplazan y sin mando todo vuelve al ras" % id)

func _case(id: String, assisted: bool, action: StringName, ticks: int, throttle := .5, altitude := 300.0) -> Array[Dictionary]:
	game.settings.assist = assisted
	game.choose(&"launch")
	var r := game.run
	var p := r.player
	p.reset_state(Vector3.UP * (altitude/p.tuning.meters_per_unit), Basis.IDENTITY, p.tuning.speed_start, throttle, 1.0)
	await get_tree().physics_frame
	for i in HZ:
		await get_tree().physics_frame
	var rotation := r.camera.global_basis.get_rotation_quaternion()
	var direction := p.velocity
	var last_bank := -p.bank_deg()
	var sweep := 0.0
	var last := _course(p.velocity)
	var trace: Array[Dictionary] = []
	for t in range(ticks+2*HZ+1):
		if t == 0:
			Input.action_press(action)
		elif t == ticks:
			Input.action_release(action)
		var cur := _course(p.velocity)
		var rate := wrapf(cur-last,-180.,180.) * HZ
		var path := rad_to_deg(asin(clampf(p.velocity.normalized().y,-1.,1.)))
		var camera := _course(-r.camera.global_basis.z)
		var next := r.camera.global_basis.get_rotation_quaternion()
		var step := rad_to_deg(rotation.angle_to(next))
		rotation = next
		if action == &"roll_right":
			sweep += wrapf(-p.bank_deg()-last_bank,-180.0,180.0)
		else:
			var sign_pitch := -1.0 if action == &"pitch_up" else 1.0
			sweep += sign_pitch * rad_to_deg(direction.signed_angle_to(p.velocity, Vector3.BACK))
		direction = p.velocity
		last_bank = -p.bank_deg()
		trace.append({"sweep":sweep,"camera_step":step,"gloc":p.is_gloc(),"fov":r.camera.fov,
			"bank":-p.bank_deg(), "track":cur, "rate":rate, "alt":p.altitude_m(),
			"knots":p.speed_kn(), "path":path, "camera":camera})
		if file:
			var fields := PackedStringArray([id,str(t),str(1 if t<ticks else 0)])
			for v: float in [p.throttle,p.speed_kn(),p.altitude_m(),-p.bank_deg(),p.pitch_deg(),path,cur,rate,p.g_load(),camera,p.position.x*p.tuning.meters_per_unit,p.position.z*p.tuning.meters_per_unit,sweep,r.camera.fov]:
				fields.append("%.6f" % v)
			file.store_csv_line(fields)
		last = cur
		await get_tree().physics_frame
	game._dispose()
	await get_tree().process_frame
	return trace

func _course(v: Vector3) -> float:
	return rad_to_deg(atan2(v.z,v.x))
