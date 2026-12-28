class_name NavalWing
extends Wingman
## El Dos ocupa la pista después de que el guía la despeja. En final
## entra en espera al costado del eje para dejar lugar a una frustrada.
var runway: RunwayProfile
var gear_ratio := 1.
var runway_run := false
var separated := false
var contact := true
var received := false
var signal_s := 0.
var scan_s := 0.
var weather := 0.
var signalled := false
var search_open := false
var orbit := 0.

func line_up() -> void:
	runway_run = true
	speed_mps = 0.
	heading = 0.
	position = Vector3(28.,runway.elevation_m+2.08,-7.)/_scale_m
	basis = Basis.IDENTITY
	reset_physics_interpolation()

func has_echo() -> bool:
	return received and scan_s >= sortie.definition.naval.sweep_s and not separated

func _physics_process(dt: float) -> void:
	if not runway or sortie.leg == Sortie.Leg.DONE:
		return
	if runway_run:
		if not leader.landing.airborne:
			return
		speed_mps = minf(150.,speed_mps+dt*5.2)
		position.x += speed_mps*dt/_scale_m
		if speed_mps > 87.:
			climb_mps = move_toward(climb_mps,24.,dt*8.)
			position.y += climb_mps*dt/_scale_m
			_orient()
			if position.y*_scale_m > runway.elevation_m+28.:
				runway_run = false
		return
	gear_ratio = move_toward(gear_ratio,0.,dt*.65)
	if sortie.leg == Sortie.Leg.FINAL:
		orbit += dt*.103
		var hold := Vector3(runway.length_m*.5+1300.*cos(orbit),332.,1900.+1300.*sin(orbit))
		var offset := hold-position*_scale_m
		_steer(atan2(offset.z,offset.x),142.,hold.y,0.,dt)
		return
	if sortie.leg in [Sortie.Leg.SEARCH,Sortie.Leg.RETURN]:
		var distance := position.distance_to(leader.position)*_scale_m
		contact = weather < .81 and distance < 620.
		if not contact:
			separated = true
			if weather >= .81:
				_steer(_course,185.,maxf(64.,position.y*_scale_m),0.,dt)
				return
			if sortie.leg == Sortie.Leg.RETURN and distance>2000.:
				_steer(PI,207.,155.,0.,dt)
				return
			_change(State.REJOIN,position-leader.position)
		elif separated:
			separated = false
			_change(State.REJOIN,position-leader.position)
	if sortie.leg == Sortie.Leg.SEARCH and contact:
		if signalled:
			received = true
		if received and search_open and absf(bank)<.7 and speed_mps>80. and position.y*_scale_m>=sortie.definition.naval.search_band_m.x:
			scan_s += dt
		if received and search_open and signal_s < 2.7:
			signal_s += dt
			_steer(heading,speed_mps,leader.altitude_m()+40.,6.,dt)
			return
	super._physics_process(dt)
