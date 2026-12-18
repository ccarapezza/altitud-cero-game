class_name CampaignController
extends PlayerController
## El avión interpreta los ejes igual en las dos escenas. La salida de
## observación no usa las acciones de combate del polígono.

func write_intent(intent: PilotIntent, delta: float) -> void:
	super.write_intent(intent, delta)
	intent.emcon = false
