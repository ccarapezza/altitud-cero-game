class_name JetTuning
extends FlightTuning
## Perfil de vuelo de campaña. Las velocidades y aceleraciones usan la misma
## escala que el mundo. Las constantes de giro directo del laboratorio no intervienen.

@export_group("Respuesta del avión")
@export var roll_response := 0.078       ## tiempo de respuesta de la velocidad de alabeo, segundos
@export var roll_accel := 19.0           ## máximo cambio de velocidad de alabeo, rad/s²
@export var pitch_frequency := 17.0    ## frecuencia natural de la respuesta en ángulo de ataque, rad/s
@export var pitch_accel := 17.5         ## aceleración angular máxima, rad/s²
@export var pitch_damping := 0.9       ## amortiguación relativa
@export var stick_time := 0.245         ## recorrido completo de cabeceo con teclado, s
@export var zero_lift_deg := -0.1      ## incidencia de sustentación nula
@export var spool_s := 0.45            ## tiempo de respuesta de la turbina
@export var density_height_m := 0.     ## escala exponencial de densidad, cero mantiene el perfil constante
@export var engine_pitch := 1.         ## tono del motor respecto del bucle de referencia
## Cargas de juego a velocidad de crucero, no son límites del avión histórico.
@export var pull_g := 13.0
@export var push_g := 9.5

@export_group("Ayuda al soltar los mandos")
@export var bank_gain := 3.6           ## velocidad de nivelación de las alas
@export var bank_hold_s := 0.20        ## margen para combinar alabeo y cabeceo
@export var path_gain := 2.0           ## corrección de trayectoria al centrar
@export var level_g := 4.4             ## aceleración de nivelación normal
@export var recovery_g := 10.5         ## autoridad extra al recuperar cerca del mar
@export var recovery_alt_m := 28.0     ## referencia para calcular la curvatura

@export_group("Seguimiento")
@export var camera_time := 0.105
@export var camera_roll_time := 0.17
