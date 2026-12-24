class_name MissionTuning
extends Resource
## Tunables de la ESTRUCTURA DE MISIÓN (los tres actos) y del ESCENARIO DE PRUEBA.
## El escenario de prueba no es una misión de la campaña: es un polígono para probar el juego entero
## (ingreso alto → picada → rasante → ataque) con una flota chica adelante tuyo.
## Los cambios del grupo "Escenario de prueba" se aplican al reiniciar el intento.

@export_group("Actos")
@export var ingreso_alt := 700.0         ## m: por encima = Acto I (ingreso alto)
@export var rasante_alt := 60.0          ## m: por debajo = Acto III (al ras; la banda Agua es 40 m)
@export var picada_path_deg := 18.0      ## grados de descenso para considerarte "comprometido a la picada"
@export var auto_camera := true          ## en cada transición, la cámara salta a la vista default del acto

@export_group("Escenario de prueba")
@export var target_dist := 2400.0        ## distancia del punto de partida al buque principal (unidades; ×4 = metros)
@export_range(0, 2) var escorts := 2     ## buques de escolta además del principal
@export var escort_spread := 220.0       ## separación lateral de las escoltas (unidades; el anillo AA mide 90)
@export var escort_lead := 130.0         ## cuánto se adelantan las escoltas hacia vos (unidades)

@export_group("Guía en pantalla")
@export var dive_cue_dist := 1300.0      ## a esta distancia del blanco (unidades) el HUD te pide picar
@export var pullout_warn_s := 5.0        ## en picada: segundos antes del agua en que te pide nivelar
@export var turn_cue_deg := 35.0         ## si el blanco queda más abierto que esto, te pide virar
@export var notice_seconds := 4.0        ## cuánto duran los avisos grandes (derribado, buque hundido…)

@export_group("Puntos de partida (panel F1)")
@export var low_start_alt_m := 30.0      ## altura de los puntos de partida al ras (m; dentro de la banda Agua)
@export var low_start_speed := 52.0      ## velocidad de esos puntos (unidades/s; ≈ crucero)
@export var rasante_start_dist := 1000.0 ## "Rasante": a esta distancia del blanco (unidades)
@export var ataque_start_dist := 430.0   ## "Ataque": a esta distancia (unidades; el lock engancha a 460)
