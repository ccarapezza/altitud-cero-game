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
@export_range(.1, 1.0) var firm_from := 0.6 ## desde esta fracción la palanca se endurece
@export_range(.05, 1.0) var firm_rate := 0.22 ## ritmo en el tramo duro. Con 1 todo el recorrido es parejo
@export var roll_stick_time := 0.11    ## recorrido completo de alabeo con teclado, s
@export var zero_lift_deg := -0.1      ## incidencia de sustentación nula
@export var spool_s := 0.45            ## tiempo de respuesta de la turbina
@export var density_height_m := 0.     ## escala exponencial de densidad, cero mantiene el perfil constante
@export var engine_pitch := 1.         ## tono del motor respecto del bucle de referencia
## Cargas de juego a velocidad de crucero, no son límites del avión histórico.
@export var pull_g := 13.0
@export var push_g := 9.5

@export_group("Timón y derrape")
@export var rudder_time := 0.2         ## recorrido completo del timón con teclado, s
@export var slip_max_deg := 6.0        ## derrape con timón a fondo a la velocidad de referencia
@export var yaw_frequency := 5.6       ## frecuencia natural de la guiñada, rad/s
@export var yaw_damping := 0.55        ## amortiguación relativa. Con menos, la cola oscila más
@export var side_force := 0.17         ## fuerza lateral del fuselaje, fracción de la pendiente de sustentación
@export var slip_drag := 0.025         ## resistencia extra, crece con el cuadrado del derrape
@export var dihedral := 3.5            ## alabeo inducido por el derrape, rad/s por radián
## Sólo en manual. La asistencia coordina el viraje mientras no se use el timón.
@export var adverse_yaw := 0.008       ## el morro se atrasa al alabear, radianes por rad/s
@export var slip_lag := 0.32           ## retraso del morro al cambiar la inclinación, s
@export var slip_settle := 0.7         ## tiempo en volver a coordinar un viraje sostenido, s

@export_group("Ayuda al soltar los mandos")
@export var bank_gain := 3.6           ## velocidad de nivelación de las alas
@export var bank_hold_s := 0.20        ## margen para combinar alabeo y cabeceo
@export var bank_rate := 1.55          ## velocidad máxima al nivelar solo, rad/s. Menor que la del piloto
@export var ease_s := 0.45             ## entrada gradual de la ayuda después de soltar, s
@export var path_gain := 2.0           ## corrección de trayectoria al centrar
@export var level_g := 4.4             ## aceleración de nivelación normal
@export var level_push_g := 2.5        ## descarga al bajar solo el morro tras una trepada
@export var recovery_g := 10.5         ## autoridad extra al recuperar cerca del mar
@export var recovery_alt_m := 28.0     ## referencia para calcular la curvatura

@export_group("Seguimiento")
@export var camera_time := 0.135
@export var camera_roll_time := 0.17
