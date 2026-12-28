extends RefCounted
## Piloto de prueba. Sólo usa mandos y lecturas visibles, a 120 Hz.
const Leg := Sortie.Leg
const Phase := RefuelFlight.Phase
const DT := 1./120.
var n: NavalSortie
var p: Aircraft
var assist := true
var abort_search := false
var marked := false
var lost := false
var rejoined := false
var landing_time := 0.
var include_drop := true
var tick := 0
var previous := -1
var show_trace := false
var pick := 0
var liftoff := false
var landed := false

func _init(run: CampaignRun, assistance: bool) -> void:
	n = run.naval
	p = n.player
	p.controller = null
	assist = assistance

func _vertical(target: float) -> float:
	var diff := target-p.velocity.y*p.tuning.meters_per_unit
	return clampf(diff*.052,-.53,.66)

func _bank(target: float) -> float:
	return clampf((target-p.jet.bank)*1.55-p.jet.roll_rate*.14,-.7,.7)

func steer() -> void:
	var q := p.intent
	q.release()
	q.assisted = assist
	var h := p.altitude_m()
	var gear := p.landing
	var gas := .51
	if previous!=n.leg:
		if show_trace:
			print(Leg.keys()[n.leg]," t ",snappedf(n.elapsed,.1)," h ",roundi(h)," kt ",roundi(p.speed_kn())," x ",roundi(p.position.x*4.))
		previous = n.leg
	match n.leg:
		Leg.RUNWAY:
			if gear.flap==0:
				n.command(&"flaps_more")
			q.pitch = 1. if p.speed_kn()>169. else 0.
			gas = 1.
		Leg.CLIMB:
			if gear.down and h>38.:
				n.command(&"gear")
			if gear.flap>0 and p.speed_kn()>218.:
				n.command(&"flaps_less")
			gas = .91
			q.pitch = _vertical(clampf((n.route.climb_m+56.-h)*.25,0.,24.))
		Leg.REFUEL:
			var f := n.refueling
			gas = .50
			if f.phase==Phase.APPROACH or f.coupled():
				q.roll = clampf(f.error_m.z*1.1,-1.,1.)
				q.pitch = clampf(f.error_m.y*1.1,-1.,1.)
				if include_drop and f.phase==Phase.TRANSFER and f.disconnects==0 and f.contact_s>5.:
					q.roll = 1.
			if f.phase==Phase.FULL or f.phase==Phase.DEPART and f.since<1.:
				gas = .18
		Leg.DESCENT:
			gas = .46
			q.roll = _bank(0.)
			q.pitch = _vertical(clampf((95.-h)*.23,-35.,8.))
		Leg.SEARCH:
			q.roll = _bank(0.)
			var radar := n.radar
			var go_low := radar.missed_once and (not radar.signalled or n.transit_left>0.)
			var target := 93. if go_low else n.route.search_band_m.x+48.
			q.pitch = _vertical(clampf((target-h)*.43,-26.,32.))
			if radar.missed_once and abort_search:
				n.command(&"go_home")
				return
			if radar.missed_once and not radar.signalled and n.low():
				n.command(&"section_call")
			if n.ready_to_scan() and not radar.emitting and radar.traces.is_empty():
				n.command(&"radar_emit")
			if not radar.traces.is_empty() and not marked:
				var point := radar.traces[pick]
				radar.cursor = Vector2(point.x,point.y)
				n.command(&"designate")
				marked = true
				n.command(&"missile_order")
		Leg.RETURN:
			var angle := atan2(p.velocity.z,p.velocity.x)
			var delta := angle_difference(angle,PI)
			q.roll = _bank(clampf(delta*2.3,-1.07,1.07))
			q.pitch = _vertical(clampf(((94. if n.last_dip else 132.)-h)*.3,-15.,18.))
			gas = .79
		Leg.FINAL:
			landing_time += DT
			if not gear.down and landing_time > 2.:
				n.command(&"gear")
			if gear.flap<2 and landing_time>4.:
				n.command(&"flaps_more")
			gas = .22
			if not assist:
				var target := -clampf((h-19.)*.36,1.55,5.3) if gear.flap==2 else 0.
				q.pitch = _vertical(target)
				q.roll = _bank(0.)
			if gear.ground:
				q.pitch = 0.
				gear.braking = true
				gas = 0.
	q.throttle = clampf((gas-p.throttle)*120.,-1.,1.)

func step() -> void:
	steer()
	tick += 1
	var ground := p.landing.ground
	var speed := p.speed_kn()
	var facing := p.orient.x
	p.step(DT)
	if ground!=p.landing.ground:
		var smooth := absf(speed-p.speed_kn())<1. and facing.dot(p.orient.x)>.999
		if ground:
			liftoff = smooth
		else:
			landed = smooth
	n.wing._physics_process(DT)
	n._physics_process(DT)
	if n.leg==Leg.SEARCH:
		lost = lost or n.wing.separated
		rejoined = rejoined or (lost and n.wing.contact)
	if show_trace and tick%2400==0:
		print("  ",Leg.keys()[n.leg]," h ",snappedf(p.altitude_m(),.1)," v ",roundi(p.speed_kn())," vz ",snappedf(p.velocity.y*4.,.1)," x ",roundi(p.position.x*4.)," z ",roundi(p.position.z*4.)," hdg ",roundi(rad_to_deg(atan2(p.velocity.z,p.velocity.x))))
