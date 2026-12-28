class_name SectionStrike
extends RefCounted
## Una orden del guía y una decisión del numeral, con inventarios separados.
var orders := [-1.,-1.]
var departures := [-1.,-1.]
var contacts := [-1,-1]
var resolved := false
var impact := false
var hits := [false,false]
var wing_seen := false
var wing_sent := false
var committed := false

func order(at: float, radar: SearchRadar, linked: bool) -> bool:
	if committed or radar.selected < 0:
		return false
	committed = true
	orders[0] = at
	contacts[0] = radar.selected
	wing_sent = linked
	return true

func tick(at: float, data: NavalRoute, linked: bool, wing_reading: bool, release: Callable) -> void:
	if not committed or resolved:
		return
	var dt: float = at-orders[0]
	if linked and departures[0] >= 0. and dt < data.delay_s+4.:
		wing_seen = true
	if orders[1] < 0. and wing_reading and linked and (wing_seen or (wing_sent and dt > .75)) and dt < data.delay_s+4.:
		orders[1] = at
		contacts[1] = data.wing_focus
	for i in 2:
		if orders[i] >= 0. and departures[i] < 0. and at-orders[i] >= data.delay_s:
			departures[i] = at
			release.call(i)
	if dt >= 2.*data.delay_s+8.:
		resolved = true
		for i in 2:
			hits[i] = departures[i] >= 0. and contacts[i] == data.focus
			impact = impact or hits[i]

func snapshot() -> Dictionary:
	return {"orders":orders.duplicate(),"departures":departures.duplicate(),"contacts":contacts.duplicate(),
		"hits":hits.duplicate(),"impact":impact,"resolved":resolved,"wing_sent":wing_sent,"wing_seen":wing_seen,"committed":committed}

func restore(data: Dictionary) -> void:
	for key: String in data:
		set(key,data[key].duplicate() if data[key] is Array else data[key])
