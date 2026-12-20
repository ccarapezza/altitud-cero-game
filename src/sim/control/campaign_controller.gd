class_name CampaignController
extends PlayerController
## El avión interpreta los ejes igual en las dos escenas. La salida de
## observación no usa las acciones de combate del polígono.

var firing := false
var observing := false

func write_intent(intent: PilotIntent, delta: float) -> void:
	super.write_intent(intent, delta)
	intent.emcon = false
	firing = Input.is_action_pressed(&"campaign_cannon")
	observing = Input.is_action_pressed(&"observe_contact")
