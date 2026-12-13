class_name MissionDirector
extends Node
## Orquesta la ESTRUCTURA EN 3 ACTOS (desacoplado, como el combate). Detecta las transiciones por
## ESTADO DEL JUEGO —no por scripting rígido— y emite `EventBus.act_changed`. Los oyentes (cámara, HUD,
## y más adelante spawns de amenaza / guiones / refuel) reaccionan sin conocer a este nodo.
##
##   Acto 1 · INGRESO  — volás alto hacia el objetivo (alto = te pintan; los Harriers patrullan).
##   Acto 2 · PICADA   — te comprometés: picás de gran altitud al ras.
##   Acto 3 · RASANTE  — el golpe naval (Wave Skimmer + EMCON + ataque).
##
## Transiciones (histéresis para no parpadear): al ras → RASANTE; descenso empinado desde altura →
## PICADA; muy alto → INGRESO. En la banda media sin descender, mantiene el acto actual.

var player: Aircraft
var camera: FlightCamera

@export var auto_camera := true          ## en cada transición, la cámara salta al default del acto
@export var ingreso_alt := 700.0         ## m: por encima = ingreso alto
@export var rasante_alt := 60.0          ## m: por debajo = rasante (al ras; la banda Agua es 40 m)
@export var picada_path_deg := 18.0      ## grados de descenso para considerarte "comprometido a la picada"

var _act: StringName = &""


func _ready() -> void:
	# Arranca en INGRESO y avisa (para que el HUD lo sepe), pero SIN tocar la cámara al inicio.
	_act = &"ingreso"
	EventBus.act_changed.emit(_act)


func _physics_process(_delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	var alt := player.altitude_m()
	var horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	var path_deg: float = rad_to_deg(atan2(player.velocity.y, maxf(horiz, 0.01)))

	var next: StringName = _act
	if alt <= rasante_alt:
		next = &"rasante"
	elif path_deg <= -picada_path_deg and alt < ingreso_alt:
		next = &"picada"
	elif alt >= ingreso_alt:
		next = &"ingreso"
	if next != _act:
		_transition(next)


func current_act() -> StringName:
	return _act


func _transition(a: StringName) -> void:
	_act = a
	EventBus.act_changed.emit(a)
	if auto_camera and camera != null:
		match a:
			&"ingreso":
				camera.go_tactical()   # la vista panorámica del ingreso alto
			&"picada":
				camera.go_chase()      # la picada es dramática detrás del avión
			# rasante: NO forzamos cámara — dejás elegir chase/cockpit para el ataque
