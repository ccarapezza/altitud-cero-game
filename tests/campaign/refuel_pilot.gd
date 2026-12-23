extends RefCounted
## Piloto de pruebas. Sólo usa las mismas acciones que el teclado o el mando.

static func hold(action: StringName, pressed: bool) -> void:
	if pressed != Input.is_action_pressed(action):
		if pressed:
			Input.action_press(action)
		else:
			Input.action_release(action)

static func steer(run: CampaignRun, interrupt := false) -> void:
	var f := run.director.refueling
	var target := .5
	var side := 0.
	var up := 0.
	match f.phase:
		RefuelFlight.Phase.APPROACH:
			side = f.error_m.z
			up = f.error_m.y
		RefuelFlight.Phase.TRANSFER:
			side = f.error_m.z if absf(f.error_m.z)>.66 else 0.
			up = f.error_m.y if absf(f.error_m.y)>.66 else 0.
			if interrupt and f.disconnects==0 and f.contact_s>6.:
				side = 3.
		RefuelFlight.Phase.FULL:
			target = .18
		RefuelFlight.Phase.DEPART:
			if f.since > 1.:
				target = .52
			else:
				target = .18
	hold(&"roll_left",side<-.27)
	hold(&"roll_right",side>.27)
	hold(&"pitch_up",up<-.27)
	hold(&"pitch_down",up>.27)
	hold(&"throttle_up",run.player.throttle < target-.02)
	hold(&"throttle_down",run.player.throttle > target+.02)
