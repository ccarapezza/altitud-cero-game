class_name CampaignController
extends PlayerController
## El avión interpreta los ejes igual en las dos escenas. La salida de
## observación no usa las acciones de combate del polígono.

var sortie: Sortie
var observing := false

func write_intent(intent: PilotIntent, delta: float) -> void:
	super.write_intent(intent, delta)
	intent.emcon = false
	# La palanca derecha mueve la cruz del Agave durante la búsqueda. Mientras
	# tanto no es timón. Las teclas del timón siguen disponibles.
	if sortie and sortie.leg == Sortie.Leg.SEARCH and not Input.get_vector(&"cursor_left",&"cursor_right",&"cursor_up",&"cursor_down").is_zero_approx():
		intent.yaw = 0.
	# La ayuda de descenso largo modula la orden sostenida. Soltar centra
	# los mandos con el mismo margen de recuperación que en vuelo normal.
	if assisted and sortie and sortie.leg == Sortie.Leg.DESCENT and sortie.definition.refuel and intent.pitch < 0.:
		var p := sortie.player
		if absf(p.bank_deg()) < 22. and p.jet.path > -1.12:
			var sink := -p.velocity.y*tuning.meters_per_unit
			var correction := clampf((103.-sink)*.0105,-.27,1.)
			intent.pitch *= correction
	# En la búsqueda asistida, poder dar una orden sostenida de ascenso
	# o descenso con teclado sin perder de vista el instrumento.
	if assisted and sortie and sortie.leg==Sortie.Leg.SEARCH and not is_zero_approx(intent.pitch):
		var p := sortie.player
		if absf(p.bank_deg())<32. and absf(p.jet.path)<.75:
			var vertical := p.velocity.y*tuning.meters_per_unit
			var rate := 34. if intent.pitch>0. else 25.
			var factor := clampf((rate-vertical*signf(intent.pitch))*.043,-.28,1.)
			intent.pitch *= factor
	observing = Input.is_action_pressed(&"observe_contact")

func _weapons(intent: PilotIntent) -> void:
	intent.fire = Input.is_action_pressed(&"campaign_cannon")
	intent.release_bombs = Input.is_action_pressed(&"campaign_bomb") or Input.is_action_just_pressed(&"campaign_bomb")
	intent.cycle_target = false
	intent.launch_missile = false
