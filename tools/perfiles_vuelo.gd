extends Node
## F6 actualiza el GDD y Aviones. Con -- --check sólo comprueba los datos.
## Cargar los recursos con Godot incluye las propiedades heredadas que no
## aparecen en el texto del .tres. Se publican sólo las que usa el juego.
const OUTPUT := "res://docs/assets/vuelo-datos.js"
const SORTIES := ["trueno", "observacion", "armamento", "sheffield", "sue_prueba"]
const JET := [
	"meters_per_unit", "gravity", "alt_start", "speed_start", "speed_min", "speed_max", "speed_cap",
	"throttle_cruise", "throttle_change", "spool_s", "thrust_max", "density_height_m",
	"lift_k", "cl_slope", "zero_lift_deg", "drag_k", "induced_k", "stall_drag",
	"aoa_warn_deg", "aoa_crit_deg", "aoa_limit_margin", "stall_aoa_max_deg",
	"stall_break_deg", "stall_cl_frac", "glide_speed_kn", "vne", "compress_auth_min",
	"pitch_expo", "roll_expo", "stick_time", "firm_from", "firm_rate", "roll_stick_time", "roll_rate", "roll_accel", "roll_response",
	"pitch_rate", "pitch_frequency", "pitch_accel", "pitch_damping", "pull_g", "push_g",
	"rudder_time", "slip_max_deg", "yaw_frequency", "yaw_damping", "side_force", "slip_drag", "dihedral",
	"adverse_yaw", "slip_lag", "slip_settle",
	"max_load", "spin_rate_max", "spin_build", "spin_recover", "bank_gain", "bank_hold_s",
	"bank_rate", "ease_s", "path_gain", "level_g", "level_push_g", "recovery_g", "recovery_alt_m", "g_grey_start", "g_black",
	"g_neg_redout", "gloc_stress_limit", "gloc_recover", "fuel_start", "fuel_burn", "fuel_idle",
	"fuel_warn", "fuel_low_mult", "agua_band_alt", "skim_arm_time", "skim_hold_time",
	"skim_thrust_mult", "skim_vne_mult",
]
const TANKER := [
	"registration", "callsign", "height_m", "speed_mps", "join_s", "precontact_m",
	"initial_fuel", "target_fuel", "allotment", "transfer_s", "limit_s", "attempts",
	"capture_m", "breakaway_m", "max_closure_mps", "assistance", "turbulence",
]

func _fields(data: Resource, fields: Array) -> Dictionary:
	var result := {"source": data.resource_path.trim_prefix("res://")}
	for field: String in fields:
		result[field] = data.get(field)
	return result

func _roll(mission: MissionDef, hz: int) -> Dictionary:
	# Mismas entradas que tests/flight/etendard_probe.gd. Conservar la actitud
	# que ve el piloto y medir la vuelta completa con la rotación acumulada.
	var p := Aircraft.new()
	p.tuning = mission.airframe.flight
	p.exterior = mission.airframe.exterior
	add_child(p)
	p.set_physics_process(false)
	p.equip(mission.weapons())
	var scale_m := p.tuning.meters_per_unit
	p.reset_state(Vector3.UP*300./scale_m, Basis.IDENTITY, 400./(1.94384*scale_m), .51, 1.)
	p.intent.assisted = true
	p.intent.roll = 1.
	var angles := [0.]
	var turn := 0
	var rotation := 0.
	var dt := 1./hz
	for tick in range(1, 3*hz+1):
		p.step(dt)
		rotation += p.jet.roll_rate*dt
		if turn == 0 and rotation >= TAU:
			turn = tick
		if tick % 6 == 0:
			angles.append(roundi(-p.bank_deg()*10.)/10.)
	p.free()
	return {"degrees": angles, "turn_ticks": turn, "sample_ticks": 6}

func _snapshot() -> Dictionary:
	var hz := Engine.physics_ticks_per_second
	var jets := {}
	var tankers := {}
	var sorties := {}
	for key: String in SORTIES:
		var mission := load("res://data/campaign/"+key+".tres") as MissionDef
		var frame := mission.airframe
		var kit := mission.weapons()
		var refuel := mission.refuel
		if not jets.has(frame.id):
			var profile := _fields(frame.flight, JET)
			profile.name = frame.designation
			profile.frame = frame.resource_path.trim_prefix("res://")
			profile.roll = _roll(mission, hz)
			jets[frame.id] = profile
		var sortie := _fields(mission, ["title", "fuel_multiplier"])
		sortie.aircraft = frame.id
		sortie.loadout = _fields(kit, ["external_drag", "missile_drag"])
		sortie.fuel = refuel.initial_fuel if refuel else frame.flight.fuel_start
		# CampaignRun prepara el vuelo. NavalSortie sitúa al avión en la cabecera.
		sortie.runway = mission.naval != null
		sortie.height = refuel.height_m if refuel else mission.start_height
		if mission.naval:
			sortie.height = mission.naval.field.elevation_m
		if refuel:
			var id := refuel.resource_path.get_file().get_basename()
			tankers[id] = _fields(refuel, TANKER)
			sortie.tanker = id
		sorties[key] = sortie
	return {"hz": hz, "jets": jets, "sorties": sorties, "tankers": tankers}

func _ready() -> void:
	_generate.call_deferred()

func _generate() -> void:
	var data := _snapshot()
	var content := "// Generado con res://tools/PerfilesVuelo.tscn\nconst vuelo = "
	# La primera columna de cada aeronave corresponde a su misión de campaña.
	content += JSON.stringify(data, "  ", false) + ";\n"
	if OS.get_cmdline_user_args().has("--check"):
		if not FileAccess.file_exists(OUTPUT) or FileAccess.get_file_as_string(OUTPUT) != content:
			push_error("Perfiles de vuelo desactualizados. Ejecutá tools/PerfilesVuelo.tscn con F6.")
			get_tree().quit(1)
			return
	else:
		var file := FileAccess.open(OUTPUT, FileAccess.WRITE)
		if not file:
			push_error("No se pudo escribir "+OUTPUT)
			get_tree().quit(1)
			return
		file.store_string(content)
		file.close()
	print("Perfiles de vuelo · %d aviones · %d salidas · %d cisternas · %d Hz" % [
		data.jets.size(), data.sorties.size(), data.tankers.size(), data.hz])
	get_tree().quit()
