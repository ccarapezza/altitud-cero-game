class_name CampaignController
extends PlayerController
## El avión interpreta los ejes igual en las dos escenas. La salida de
## observación no usa las acciones de combate del polígono.

var sortie: Sortie
var observing := false

func write_intent(intent: PilotIntent, delta: float) -> void:
	super.write_intent(intent, delta)
	intent.emcon = false
	# La ayuda de descenso largo modula la orden sostenida. Soltar centra
	# los mandos con el mismo margen de recuperación que en vuelo normal.
	if assisted and sortie and sortie.leg == Sortie.Leg.DESCENT and sortie.definition.refuel and intent.pitch < 0.:
		var p := sortie.player
		if absf(p.bank_deg()) < 22. and p.jet.path > -1.12:
			var sink := -p.velocity.y*tuning.meters_per_unit
			var correction := clampf((103.-sink)*.0105,-.27,1.)
			intent.pitch *= correction
	observing = Input.is_action_pressed(&"observe_contact")

func _weapons(intent: PilotIntent) -> void:
	intent.fire = Input.is_action_pressed(&"campaign_cannon")
	intent.release_bombs = Input.is_action_pressed(&"campaign_bomb") or Input.is_action_just_pressed(&"campaign_bomb")
	intent.cycle_target = false
	intent.launch_missile = false
