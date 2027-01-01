class_name AgavePlot
extends RefCounted
## Proyección compartida entre el equipo y las láminas. El abanico y la
## ventana de referencia son convenciones gráficas del juego.
const MINT := Color("b9efb1")
const SKY := Color("86dbec")
const GOLD := Color("ffc073")
const SPREAD := 1.08
const EYE := SearchRadar.ORIGIN

static func _ray(angle: float) -> Vector2:
	var axis := Vector2.UP.rotated(angle)
	var d := -axis.dot(EYE)
	return axis*(d+sqrt(1.-EYE.length_squared()+d*d))

static func tube(c: CanvasItem, center: Vector2, radius: float, sweep: float, gain: int,
		window: Vector2, show_window: bool, active: bool, still: bool) -> void:
	field(c,center,radius,gain,window,show_window,active)
	beam(c,center,radius,sweep,active and not still)

## Todo lo que queda quieto durante un barrido.
static func field(c: CanvasItem, center: Vector2, radius: float, gain: int,
		window: Vector2, show_window: bool, active: bool) -> void:
	var origin := center+EYE*radius
	for i in 5:
		var metal := Color("0b1216") if i%2==0 else Color("435359")
		c.draw_circle(center,radius*(1.115-.023*i),metal,true,-1.,true)
	c.draw_circle(center,radius,Color("0b201e"),true,-1.,true)
	var fan := PackedVector2Array([origin])
	for i in 61:
		fan.append(origin+_ray(lerpf(-SPREAD,SPREAD,i/60.))*radius)
	c.draw_colored_polygon(fan,Color("15382d"))
	var alpha := .41 if active else .27
	for i in range(-3,4):
		var a := SPREAD*i/3.
		c.draw_line(origin,origin+radius*_ray(a),Color(MINT,alpha if i%3==0 else .14),1.6,true)
	for i in 4:
		var d := .4*(i+1)
		var a := minf(SPREAD,acos(clampf((d*d+EYE.length_squared()-1.)/(2.*d*EYE.y),-1.,1.)))
		c.draw_arc(origin,d*radius,-PI*.5-a,-PI*.5+a,60,Color(MINT,alpha),1.6,true)
		c.draw_line(origin-Vector2(5,d*radius),origin+Vector2(5,-d*radius),Color(MINT,.75),2.)
	if show_window:
		var angle := Vector2.UP.angle_to(window-EYE)
		var reach := window.distance_to(EYE)
		var sector := PackedVector2Array()
		for i in 17:
			var a := angle-.216+.027*i
			sector.append(origin+Vector2.UP.rotated(a)*radius*reach*1.19)
		for i in range(16,-1,-1):
			sector.append(origin+Vector2.UP.rotated(angle-.216+.027*i)*radius*reach*.78)
		c.draw_colored_polygon(sector,Color(SKY,.105))
		sector.append(sector[0])
		c.draw_polyline(sector,Color(SKY,.83),1.7,true)
	for i in 157:
		var pos := Vector2.from_angle(i*2.39996)*sqrt(float(i)/157.)*radius
		c.draw_circle(center+pos,(.006+maxf(0.,gain-6.)*.003)*radius,Color(MINT,gain*.037))

static func beam(c: CanvasItem, center: Vector2, radius: float, sweep: float, moving: bool) -> void:
	var origin := center+EYE*radius
	if moving:
		# Dos pasadas de lado a lado, con persistencia detrás del haz.
		var angle := lerpf(-SPREAD,SPREAD,1.-absf(2.*sweep-1.))
		for i in 19:
			var a := clampf(angle-(.014 if sweep<.5 else -.014)*i,-SPREAD,SPREAD)
			c.draw_line(origin,origin+radius*_ray(a),Color(MINT,.62 if i==0 else .2/(1.+i*.5)),radius*.014,true)
	c.draw_polyline(PackedVector2Array([origin+Vector2(-7,9),origin,origin+Vector2(7,9)]),MINT,2.,true)

static func echo(c: CanvasItem, pos: Vector2, size: float, strength: float, locked: bool) -> void:
	var tint := Color(MINT,clampf(.16+strength,.16,1.))
	c.draw_circle(pos,size*1.49,Color(MINT,strength*.15))
	c.draw_circle(pos,size*.87,Color(MINT,strength*.26))
	c.draw_line(pos-Vector2.RIGHT*size,pos+Vector2.RIGHT*size,tint,3.+strength*size*.39,true)
	if locked:
		c.draw_arc(pos,2.18*size,0,TAU,48,GOLD,2.8,true)
		c.draw_line(pos+Vector2(0,-2.18*size),pos+Vector2(0,-2.87*size),GOLD,2.8)

static func cross(c: CanvasItem, pos: Vector2, extent: float, near: bool) -> void:
	var tint := GOLD if near else Color("f3f0dc")
	for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.UP,Vector2.DOWN]:
		c.draw_line(pos+dir*extent*.32,pos+dir*extent,tint,2.2,true)
	if near:
		c.draw_arc(pos,extent*1.28,0,TAU,32,tint,1.2,true)

static func profile(c: CanvasItem, rect: Rect2, step: float, tick := 3.) -> Vector2:
	var points := PackedVector2Array()
	for p in [Vector2(0,.78),Vector2(.15,.16),Vector2(.26,.16),Vector2(.4,.78),
			Vector2(.58,.78),Vector2(.72,.16),Vector2(.83,.16),Vector2(1,.78)]:
		points.append(rect.position+rect.size*p)
	c.draw_line(rect.position+Vector2(0,rect.size.y),rect.end,Color(SKY,.58),tick,true)
	c.draw_polyline(points,Color(MINT,.4),tick,true)
	var n := clampi(floori(step),0,points.size()-2)
	var pos := points[n].lerp(points[n+1],clampf(step-n,0.,1.))
	var path := points.slice(0,n+1)
	path.append(pos)
	c.draw_polyline(path,GOLD,tick,true)
	c.draw_circle(pos,tick*3.,GOLD,true,-1.,true)
	return pos
