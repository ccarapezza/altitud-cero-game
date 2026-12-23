extends Campaign
## F6 abre el último tramo de la aproximación con tres aviones.
## Al salir de este ensayo, la portada vuelve a ofrecer la campaña completa.
var _short := true

func _ready() -> void:
	super._ready()
	_start.call_deferred()

func _home() -> void:
	_short = false
	super._home()

func _start() -> void:
	super._start()
	if _short:
		approach(run)

static func approach(r: CampaignRun) -> void:
	var d := r.director
	var p := r.player
	var m := r.definition
	var x := m.report_at-m.contact_lead_m-540.
	p.reset_state(Vector3(x,95.,0.)/p.tuning.meters_per_unit,Basis.IDENTITY,p.speed,p.throttle,.82)
	d._opened = true
	d._passed = true
	d._lesson_index = m.lessons.size()
	d.fourth_returned = true
	d._change(Sortie.Leg.DESCENT)
	r._depart(Vector2.ZERO)
	for partner in r.formation:
		partner.deploy()
		if partner.number == 4:
			partner.hide()
