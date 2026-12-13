@abstract
class_name Controller
extends Node
## Quien maneja un `Aircraft`. Cada tick escribe la intención del piloto; el avión la ejecuta.
## Subclases: `PlayerController` (teclado/joystick), `ScenarioController` (guion de prueba) y, más adelante,
## la IA (Sea Harrier, numerales, tanquero) y el replay.

@abstract
func write_intent(intent: PilotIntent, delta: float) -> void
