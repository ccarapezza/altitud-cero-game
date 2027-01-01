class_name LandingGear
extends RefCounted
## Rodaje y contacto a paso fijo. La altura del avión sigue referida al mar.
var strip: RunwayProfile
var wheels: PackedVector3Array
var ground := true
var gear := 1.
var down := true
var flap := 0
var extension := 0.
var braking := false
var airborne := false
var air_time := 0.
var failure := &""
var touches := 0
var sink := 0.
var heading := 0.
var assist_final := false

func _init(runway: RunwayProfile, points: PackedVector3Array) -> void:
	strip = runway
	wheels = points

func height(basis: Basis) -> float:
	var clearance := 0.
	for wheel in wheels:
		clearance = maxf(clearance,-(basis*wheel).y)
	return clearance

func supported(center: Vector3, basis: Basis) -> bool:
	for wheel in wheels:
		if not strip.paved(center+basis*wheel):
			return false
	return true

func lift_scale() -> float:
	return 1.+extension*.52

func drag() -> float:
	return gear*.000092+extension*.000133

func set_airborne() -> void:
	air_time = 1.
	ground = false
	airborne = true
	gear = 0.
	down = false
	extension = 0.
	flap = 0
	braking = false

func step(p: Aircraft, dt: float) -> void:
	if failure != &"":
		return
	if ground:
		down = true
	gear = move_toward(gear,1. if down else 0.,dt*.57)
	extension = move_toward(extension,flap*.5,dt*.65)
	if ground:
		air_time = 0.
		_roll(p,dt)
	else:
		air_time += dt
		p.jet.step(p,dt)
		_touch(p)

func _roll(p: Aircraft, dt: float) -> void:
	var t := p.jet.profile
	var j := p.jet
	var m := t.meters_per_unit
	j.spool = lerpf(j.spool,p.throttle if p.fuel>0. else 0.,1.-exp(-dt/t.spool_s))
	var drag_force := (t.drag_k+j.external_drag+drag())*p.speed*p.speed
	var acceleration := j.spool*t.thrust_max-drag_force-(7.6 if braking else .21)/m
	var prev := p.speed
	p.speed = maxf(0.,p.speed+acceleration*dt)
	j.settle_slip(p.intent.yaw,dt)
	# El timón y la rueda de nariz se mueven juntos.
	heading += clampf(p.intent.roll+p.intent.yaw,-1.,1.)*dt*lerpf(.33,.055,smoothstep(0.,75.,p.speed*m))*smoothstep(0.,4.,p.speed*m)
	var yaw := Basis(Vector3.UP,-heading)
	var target := maxf(0.,p.intent.pitch)*.18*smoothstep(35.,75.,p.speed*m)
	p.aoa = move_toward(p.aoa,target,dt*.31)
	p.orient = j.body_frame(yaw,p.aoa)
	p.velocity = yaw.x*p.speed
	p.position += yaw.x*(prev+p.speed)*dt*.5
	p.position.y = (strip.elevation_m+height(p.orient))/m
	p._g_load = 1.
	if not supported(p.position*m,p.orient):
		failure = &"excursion"
		return
	var cl := p._lift_coef(p.aoa,deg_to_rad(t.zero_lift_deg))*lift_scale()
	if p.aoa > .035 and t.lift_k*p.speed*p.speed*cl >= t.gravity*1.04 and not braking:
		ground = false
		airborne = true
		j.path = 0.
		j.bank = 0.
		j.alpha_rate = 0.
		j.roll_rate = 0.
		j.previous_alpha = p.aoa

func _touch(p: Aircraft) -> void:
	var m := p.tuning.meters_per_unit
	var pos := p.position*m
	if not strip.land(pos):
		return
	var clearance := height(p.orient)
	var h := pos.y-strip.elevation_m
	if h > clearance or p.velocity.y > 0. and h > 1.:
		return
	sink = -p.velocity.y*m
	if not supported(pos,p.orient):
		failure = &"excursion"
	elif gear < .99:
		failure = &"sin_tren"
	elif absf(p.jet.bank) > .19 or p.orient.y.y < .8:
		failure = &"ala"
	elif sink > 7.2 or p.orient.x.y < -.12:
		failure = &"golpe"
	else:
		touches += 1
		p.position.y = (strip.elevation_m+clearance)/m
		if sink > 4.6:
			p.velocity.y = sink*.38/m
			p.speed = p.velocity.length()
			p.jet.path = asin(p.velocity.y/p.speed)
			p.aoa = asin(p.orient.x.y)-p.jet.path
			return
		heading = atan2(p.velocity.z,p.velocity.x)
		p.velocity.y = 0.
		p.speed = p.velocity.length()
		p.aoa = maxf(0.,asin(p.orient.x.y))
		p.jet.path = 0.
		p.jet.bank = 0.
		ground = true
