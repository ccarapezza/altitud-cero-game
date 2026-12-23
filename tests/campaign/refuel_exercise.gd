extends Campaign
## F6 salta los primeros 44 s de formación y conserva los mandos reales.
## El resto del intento, incluida la salida del cisterna, sigue en campaña.

func _ready() -> void:
	super._ready()
	_start.call_deferred()

func _start() -> void:
	super._start()
	var p := run.player
	var t := mission.airframe.flight
	var d := run.director
	var before := maxf(.0,mission.descent_at-105.)
	var at := before/(p.speed*t.meters_per_unit)
	var burn := p.tuning.fuel_burn*lerpf(t.fuel_idle,1.,p.throttle)
	p.reset_state(Vector3(before/t.meters_per_unit,p.position.y,0.),Basis.IDENTITY,p.speed,p.throttle,p.fuel-at*burn)
	for partner in run.formation:
		partner.deploy()
		if partner.number == 4:
			partner.hide()
			d.fourth_returned = true
	d.elapsed = at
	d._opened = true
	while d._lesson_index<mission.lessons.size() and mission.lessons[d._lesson_index].end_m<=mission.descent_at:
		d._lesson_index += 1
