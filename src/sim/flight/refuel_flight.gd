class_name RefuelFlight
extends RefCounted
## Vuelo relativo de precisión. Todos los cálculos de contacto se hacen a 120 Hz
## con la punta de la sonda, sin consultar la cámara, el audio ni las mallas.
enum Phase { JOIN, APPROACH, TRANSFER, RECOVER, FULL, DEPART, CLEAR, FAILED }

var profile: RefuelProfile
var probe_m: Vector3
var phase := Phase.JOIN
var elapsed := 0.
var since := 0.
var contact_s := 0.
var delivered := 0.
var disconnects := 0
var error_m := Vector3.ZERO # vector de la sonda a la canasta libre
var relative_mps := Vector3.ZERO
var tip_m := Vector3.ZERO
var _start_m: Vector3
var _velocity0: Vector3
var _attitude0: Basis
var _origin_m: Vector3
var _offset: Vector3
var _correction := Vector3.ZERO
var _trim_rate := Vector3.ZERO
var _roll := 0.
var _pitch := 0.
var _yaw := 0.

func begin(data: RefuelProfile, plane: Aircraft, tip: Vector3) -> void:
	profile = data
	probe_m = tip
	var scale := plane.tuning.meters_per_unit
	_start_m = plane.position * scale
	_velocity0 = plane.velocity * scale
	_attitude0 = plane.orient
	# La guiada usa la actitud completa. El derrape queda absorbido en ella.
	plane.jet.slip = 0.
	plane.jet.previous_slip = 0.
	plane.jet.slip_rate = 0.
	# Se establece un rumbo común. El cisterna sigue recto a su propia velocidad
	# aunque el jugador afloje el gas o se desacople.
	var closing := maxf(14.,_velocity0.x-data.speed_mps)
	_origin_m = Vector3(_start_m.x+closing*data.join_s*.5+data.precontact_m+tip.x,
		data.height_m,_start_m.z-data.socket_m.z+tip.z)
	_origin_m.x -= data.socket_m.x+data.trail_m.x
	tip_m = _start_m + plane.orient * tip
	error_m = free_basket(1.) - tip_m

func tanker_m() -> Vector3:
	return _origin_m + Vector3.RIGHT * (elapsed*profile.speed_mps)

func socket(side: float) -> Vector3:
	var p := profile.socket_m
	return tanker_m() + Vector3(p.x,p.y,side*p.z)

func free_basket(side: float) -> Vector3:
	var t := elapsed+side*1.77
	var wake := Vector3(.08*sin(t*1.2),.28*sin(t*.89)+.105*sin(t*2.37),
		.25*cos(t*.74)+.12*sin(t*1.89))
	return socket(side) + profile.trail_m + wake*profile.turbulence

func coupled() -> bool:
	return phase == Phase.TRANSFER or phase == Phase.FULL

func _change(next: Phase) -> void:
	phase = next
	since = 0.

func _miss() -> void:
	disconnects += 1
	_change(Phase.FAILED if profile.attempts>0 and disconnects>=profile.attempts else Phase.RECOVER)

func progress() -> float:
	return minf(contact_s/profile.transfer_s,1.)

func _join(plane: Aircraft,dt: float) -> void:
	# Hermite en el marco del cisterna. Preserva posición y velocidad de entrada
	# y entrega los mandos finos con una separación segura a ambas alas.
	var duration := profile.join_s
	var u := clampf(elapsed/duration,0.,1.)
	var s := u*u*(3.-2.*u)
	var v := Vector3.RIGHT*profile.speed_mps
	var a := _start_m-_origin_m
	var b := profile.socket_m+profile.trail_m-probe_m+Vector3(-profile.precontact_m,-3.25,4.2)
	var initial := _velocity0-v
	_offset = a.lerp(b,s)+initial*(duration*u*(1.-u)*(1.-u))
	relative_mps = (b-a)*(6.*u*(1.-u)/duration)+initial*((1.-u)*(1.-3.*u))
	# La entrada guiada deja margen para igualar gas y corregir la alineación
	# antes de llegar al punto de precontacto. Se conservan los errores.
	var input := Vector3((plane.throttle-.50)*9.,plane.intent.pitch*1.8,plane.intent.roll*1.8)
	var response := smoothstep(.12,.66,u)
	var demand := (input-_correction*.22)*response
	_trim_rate = _trim_rate.lerp(demand,1.-exp(-dt*3.))
	_correction += _trim_rate*dt
	_offset += _correction
	relative_mps += _trim_rate
	_roll = lerpf(_roll,.12*response*plane.intent.roll,1.-exp(-dt*5.))
	plane.orient = _attitude0.slerp(Basis(Vector3.BACK,.019+_trim_rate.y/profile.speed_mps),s)*Basis(Vector3.RIGHT,_roll)
	if u >= 1.:
		_pitch = .019
		_change(Phase.APPROACH)

func _precision(plane: Aircraft, dt: float) -> void:
	var stick := Vector2(plane.intent.roll,plane.intent.pitch)
	var assist := profile.assistance * (1. if plane.intent.assisted else .36)
	var range_m := maxf(0.,error_m.x)
	var near := 1.-smoothstep(2.,18.,range_m)
	var speed := lerpf(2.5,1.05,near)
	var input := Vector3(0.,stick.y,stick.x)
	var demand := input * speed
	var free := phase==Phase.APPROACH
	# En aproximación se puede parar, alejarse o sumar hasta 2,65 m/s.
	# Cerca de la boca el ayudante frena, pero el gas a fondo sigue siendo excesivo.
	var close := clampf((plane.throttle-.30)*11.5,-2.8,2.65)
	var soft_limit := maxf(.52,range_m*.245)
	var brake := clampf(1.45-plane.throttle,0.,1.)
	demand.x = minf(close,lerpf(2.65,soft_limit,near*brake*minf(1.,.76+assist)))
	if phase == Phase.RECOVER or phase == Phase.DEPART:
		var escape := phase == Phase.DEPART
		demand = Vector3(-3.6 if escape else -2.45,-1.1 if escape else -.28,1.05 if escape else 0.)
	elif coupled():
		var excess := maxf(0.,plane.throttle-.69) + minf(0.,plane.throttle-.34)
		demand.x = clampf(1.25+error_m.x,-.5,.85)+excess*8.
		demand.y *= 2.45
		demand.z *= 2.45
	else:
		if range_m > profile.precontact_m + 22.:
			demand.x = maxf(.45,close)
	# La estela afecta la velocidad. La corrección crece al acercarse y se
	# atenúa al dar palanca. Hay que llevar la punta al cono de captura.
	var t := elapsed
	var gust := Vector3(0.,sin(t*1.42)+.6*sin(t*2.8),cos(t*1.28)+.52*sin(t*3.11))
	demand += gust*(.16+.15*near)*profile.turbulence
	var radial := Vector2(error_m.z,error_m.y).length()
	var center := assist * (1.-smoothstep(1.3,3.,radial)) * (.24+near*.8)
	if coupled():
		center = .36 + assist*.38
		# Dos zonas de estela a lo largo de la transferencia. La fase de
		# avance se conserva al cortar, el golpe vuelve a crecer al enganchar.
		var pct := progress()
		var first := smoothstep(.17,.30,pct)*(1.-smoothstep(.44,.54,pct))
		var second := smoothstep(.60,.72,pct)*(1.-smoothstep(.84,.95,pct))
		var wake := Vector3(0.,.32*first-1.54*second,1.98*first-.39*second)
		demand += wake * profile.turbulence * smoothstep(.2,1.6,since)
	if free or coupled():
		for axis in [1,2]:
			demand[axis] += error_m[axis]*center*(1.-absf(input[axis])*(.38 if coupled() else .92))
			if absf(error_m[axis]) > 8.:
				demand[axis] += clampf((absf(error_m[axis])-8.)*1.5,0.,4.)*signf(error_m[axis])
	relative_mps = relative_mps.lerp(demand,1.-exp(-dt*4.1))
	_offset += relative_mps*dt
	_roll = lerpf(_roll,.12*stick.x+.009*gust.z*profile.turbulence,1.-exp(-5.*dt))
	_pitch = lerpf(_pitch,.019+relative_mps.y/profile.speed_mps+.012*stick.y,1.-exp(-5.*dt))
	_yaw = lerpf(_yaw,-relative_mps.z/profile.speed_mps,1.-exp(-4.*dt))
	plane.orient = Basis(Vector3.UP,_yaw)*Basis(Vector3.BACK,_pitch)*Basis(Vector3.RIGHT,_roll)

func _transfer(plane: Aircraft, dt: float) -> void:
	var radial := Vector2(error_m.z,error_m.y).length()
	match phase:
		Phase.APPROACH:
			if error_m.x <= .12:
				if radial <= profile.capture_m and absf(relative_mps.x) <= profile.max_closure_mps:
					_change(Phase.TRANSFER)
				else:
					_miss()
		Phase.TRANSFER:
			if radial > profile.breakaway_m or error_m.x > .65 or error_m.x < -3.2:
				_miss()
				return
			# El KC entrega el cupo de la sección a caudal constante. Cada
			# segundo de espera o reenganche consume parte de la reserva.
			var slice := minf(dt,profile.transfer_s-contact_s)
			var space := maxf(.0,profile.target_fuel-plane.fuel)
			var amount := minf(space,profile.allotment*slice/profile.transfer_s)
			delivered += amount
			plane.fuel += amount
			contact_s += slice
			if contact_s >= profile.transfer_s:
				_change(Phase.FULL)
		Phase.RECOVER:
			if since >= 3.4:
				_change(Phase.APPROACH)
		Phase.FULL:
			if plane.throttle < .24 or radial > profile.breakaway_m or absf(error_m.x) > 3.2:
				_change(Phase.DEPART)
		Phase.DEPART:
			if since > 6.:
				_change(Phase.CLEAR)

func step(plane: Aircraft, dt: float) -> void:
	elapsed += dt
	since += dt
	if elapsed > profile.limit_s or plane.is_flameout():
		_change(Phase.FAILED)
		return
	if phase == Phase.JOIN:
		_join(plane,dt)
	else:
		_precision(plane,dt)
	var mpu := plane.tuning.meters_per_unit
	plane.position = (tanker_m()+_offset)/mpu
	plane.velocity = (Vector3.RIGHT*profile.speed_mps + relative_mps)/mpu
	plane.speed = plane.velocity.length()
	plane.jet.rudder = move_toward(plane.jet.rudder,0.,dt*4.)
	plane.jet.spool = lerpf(plane.jet.spool,plane.throttle,1.-exp(-dt*2.))
	plane.aoa = asin(clampf(plane.orient.x.y,-1.,1.))-asin(clampf(plane.velocity.y/plane.speed,-1.,1.))
	plane._g_load = 1.
	tip_m = tanker_m()+_offset+plane.orient*probe_m
	error_m = free_basket(1.)-tip_m
	_transfer(plane,dt)

func release(plane: Aircraft) -> void:
	# Recuperar el marco de viento sin reiniciar la reserva ni la posición.
	plane.precision_step = Callable()
	var direction := plane.velocity.normalized()
	plane.orient = Basis(Quaternion(Vector3.RIGHT,direction))
	plane.jet.trim_for_flight(plane)
