class_name PilotIntent
extends RefCounted
## Lo que el piloto QUIERE hacer en este tick. Lo escribe un `Controller` (jugador, IA, guion, replay) y lo
## ejecuta el `Aircraft`, que así no sabe quién lo maneja. Patrón Command: el input es un dato.

var pitch := 0.0      ## -1..1 · + = tirar (morro arriba)
var roll := 0.0       ## -1..1 · + = alabeo a la derecha
var yaw := 0.0        ## -1..1 · + = timón a la derecha (morro a la derecha)
var throttle := 0.0   ## -1..1 · + = más acelerador (es una velocidad de cambio, no una posición)
var fire := false
var release_bombs := false
var launch_missile := false
var cycle_target := false
var emcon := false    ## estado deseado de EMCON (silencio de emisiones)
var assisted := false ## ayuda de alabeo y trayectoria, sin cambiar el perfil físico


## Suelta los mandos (EMCON se conserva: es un estado, no un gesto).
func release() -> void:
	pitch = 0.0
	roll = 0.0
	yaw = 0.0
	throttle = 0.0
	fire = false
	release_bombs = false
	launch_missile = false
	cycle_target = false
