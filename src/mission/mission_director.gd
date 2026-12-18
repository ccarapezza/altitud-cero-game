class_name MissionDirector
extends Node
## Orquesta la ESTRUCTURA EN 3 ACTOS y el ESCENARIO DE PRUEBA (desacoplado, como el combate).
##
##   Acto 1 · INGRESO  — volás alto hacia el objetivo (alto = te pintan; los Harriers patrullan).
##   Acto 2 · PICADA   — te comprometés: picás de gran altitud al ras.
##   Acto 3 · RASANTE  — el golpe naval (Wave Skimmer + EMCON + ataque).
##
## Transiciones por ESTADO DEL JUEGO, no por scripting rígido (con histéresis para no parpadear): al ras →
## RASANTE; descenso empinado desde altura → PICADA; muy alto → INGRESO. En la banda media sin descender,
## mantiene el acto actual. Emite `EventBus.act_changed`; los oyentes reaccionan sin conocer a este nodo.
##
## ESCENARIO DE PRUEBA (no es una misión de campaña): arrancás alto y lejos, con una flota chica adelante.
## El director pone los buques, sabe si la misión está en curso o cumplida, reinicia el intento cuando caés
## (o cuando lo pedís) y decide QUÉ TE PIDE EL JUEGO AHORA (`cue()`): el HUD lo pasa a texto. Todo lo
## tuneable vive en `MissionTuning` (pestaña "Misión" del panel F1).

enum Status { ACTIVE, COMPLETE }


## Un punto de partida del escenario: dónde y cómo arranca el avión. "inicio" es el intento completo; los
## demás sirven para probar un tramo sin volar todo lo anterior (panel F1 → Laboratorio).
class StartPoint extends RefCounted:
	var id: StringName = &""
	var title := ""
	var note := ""
	var dist := 0.0        ## distancia al buque principal (unidades)
	var alt_m := 0.0       ## altura (metros)
	var speed := 0.0       ## velocidad (unidades/s)


var player: Aircraft
var combat: CombatSystem
var camera: FlightCamera
var tuning: MissionTuning

var _act: StringName = &""
var _status := Status.ACTIVE
var _cue: StringName = &""
var _notice: StringName = &""
var _notice_left := 0.0
var _elapsed := 0.0
var _pending := false
var _pending_start: StringName = &"inicio"
var _pending_notice: StringName = &""
var _main_ship: EnemyShip            ## el buque principal de la flota de prueba


func _ready() -> void:
	add_to_group(&"mission")   # así lo encuentran las herramientas de debug, sin acoplarse
	if tuning == null:
		tuning = MissionTuning.new()
	EventBus.player_down.connect(_on_player_down)
	EventBus.ship_destroyed.connect(_on_ship_destroyed)
	_begin(&"inicio", &"")


func _physics_process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if _pending:
		apply_pending_start()
		return
	if _status == Status.ACTIVE:
		_elapsed += delta
		if _notice_left > 0.0:
			_notice_left -= delta
			if _notice_left <= 0.0:
				_notice = &""
	_update_act()
	_cue = _compute_cue()


# ─────────────────────────────────────────────────────────────────────────────
# Lo que leen el HUD y las herramientas
# ─────────────────────────────────────────────────────────────────────────────
func current_act() -> StringName:
	return _act


func status() -> Status:
	return _status


func is_complete() -> bool:
	return _status == Status.COMPLETE


## Qué te pide el juego AHORA, como identificador (el HUD decide las palabras):
## rumbo · virar · picar · bajar · nivelar · mas_bajo · emcon · acercarse · lockear · exocet · bomba ·
## canon · sin_fuel · cumplida.
func cue() -> StringName:
	return _cue


## Aviso grande del momento: derribado · estrellado · reinicio · hundido · cumplida (o &"" si no hay).
func notice() -> StringName:
	return _notice


## Segundos que le quedan al aviso (para desvanecerlo). El de misión cumplida no vence.
func notice_left() -> float:
	return _notice_left


## Segundos de vuelo del intento actual (se congela al cumplir la misión).
func elapsed() -> float:
	return _elapsed


func ships_alive() -> int:
	return combat.ships_alive() if combat != null else 0


func ships_total() -> int:
	return combat.ships_total() if combat != null else 0


## El buque de referencia (el del rombo): el que tenés enganchado; si no, el principal de la flota; y si ya
## lo hundiste, el más cercano que quede a flote.
func target() -> EnemyShip:
	if combat == null or player == null:
		return null
	if combat.has_lock():
		return combat.locked_ship as EnemyShip
	if _main_ship != null and is_instance_valid(_main_ship) and _main_ship.is_alive():
		return _main_ship
	return combat.nearest_ship(player.position)


## Distancia horizontal al buque de referencia (unidades). INF si no queda ninguno.
func target_distance() -> float:
	var ship := target()
	if ship == null:
		return INF
	return Vector2(ship.position.x - player.position.x, ship.position.z - player.position.z).length()


## Hacia dónde queda el buque de referencia respecto de tu morro, en radianes (+ = a tu derecha).
func target_bearing() -> float:
	var ship := target()
	if ship == null:
		return 0.0
	var fwd := player.forward()
	var nose := Vector2(fwd.x, fwd.z)
	var to := Vector2(ship.position.x - player.position.x, ship.position.z - player.position.z)
	if nose.length() < 0.001 or to.length() < 0.001:
		return 0.0
	return nose.angle_to(to)


# ─────────────────────────────────────────────────────────────────────────────
# Intentos: arrancar, reiniciar, saltar a un tramo
# ─────────────────────────────────────────────────────────────────────────────
## Reinicia el intento desde el principio (buques a flote, armamento completo, tanque lleno).
func restart() -> void:
	_request(&"inicio", &"reinicio")


## Reinicia el intento desde un punto de partida puntual. false si ese punto no existe.
func goto_start(id: StringName) -> bool:
	if start_point(id) == null:
		return false
	_request(id, &"")
	return true


func start_points() -> Array[StartPoint]:
	var mpu: float = player.tuning.meters_per_unit if player != null else 4.0
	var high_m: float = (player.tuning.alt_start if player != null else 250.0) * mpu
	var cruise: float = player.tuning.speed_start if player != null else 40.0
	var list: Array[StartPoint] = []
	list.append(_point(&"inicio", "Inicio · Acto I", "El intento completo: alto y lejos de la flota.",
		tuning.target_dist, high_m, cruise))
	list.append(_point(&"picada", "Punto de picada", "Alto, justo donde el HUD te pide picar.",
		tuning.dive_cue_dist, high_m, cruise))
	list.append(_point(&"rasante", "Rasante · Acto III", "Ya al ras, con recorrido para cargar el overdrive.",
		tuning.rasante_start_dist, tuning.low_start_alt_m, tuning.low_start_speed))
	list.append(_point(&"ataque", "Ataque", "Al ras y a distancia de lock.",
		tuning.ataque_start_dist, tuning.low_start_alt_m, tuning.low_start_speed))
	return list


func start_point(id: StringName) -> StartPoint:
	for sp: StartPoint in start_points():
		if sp.id == id:
			return sp
	return null


func _point(id: StringName, title: String, note: String, dist: float, alt_m: float, speed: float) -> StartPoint:
	var sp := StartPoint.new()
	sp.id = id
	sp.title = title
	sp.note = note
	sp.dist = dist
	sp.alt_m = alt_m
	sp.speed = speed
	return sp


## El reinicio se hace al principio del tick siguiente: quien lo pide puede estar a mitad del suyo (el avión
## avisa que cayó desde adentro de su propio paso de simulación).
func _request(start_id: StringName, notice_id: StringName) -> void:
	_pending = true
	_pending_start = start_id
	_pending_notice = notice_id


## El plano del impacto puede terminar entre dos ticks físicos.
func apply_pending_start() -> void:
	if _pending:
		_pending = false
		_begin(_pending_start, _pending_notice)


func _begin(start_id: StringName, notice_id: StringName) -> void:
	var sp := start_point(start_id)
	if sp == null:
		sp = start_point(&"inicio")
	if combat != null:
		combat.clear_field()
		_spawn_fleet()
		combat.rearm()
	if player != null and is_instance_valid(player):
		var mpu: float = player.tuning.meters_per_unit
		# El avión arranca sobre el eje X mirando a +X; el buque principal queda derecho adelante.
		var pos := Vector3(tuning.target_dist - sp.dist, sp.alt_m / mpu, 0.0)
		player.reset_state(pos, Basis.IDENTITY, sp.speed, player.tuning.throttle_cruise, player.tuning.fuel_start)
		player.reload_bombs()
		player.intent.emcon = false   # cada intento arranca igual: emitiendo
	_status = Status.ACTIVE
	_elapsed = 0.0
	_notice = notice_id
	_notice_left = tuning.notice_seconds if notice_id != &"" else 0.0
	_set_act(_resting_act(), false)   # sin tocar la cámara: la vista que elegiste se respeta
	_cue = _compute_cue()
	EventBus.mission_started.emit()


## La flota de prueba: el buque principal derecho adelante y las escoltas abiertas a los costados, un poco
## adelantadas hacia vos. Los anillos AA no se tocan: hay un pasillo por el medio.
func _spawn_fleet() -> void:
	var main := Vector3(tuning.target_dist, 0.0, 0.0)
	_main_ship = combat.spawn_ship(main)
	for i: int in range(tuning.escorts):
		var side := -1.0 if i == 0 else 1.0
		combat.spawn_ship(main + Vector3(-tuning.escort_lead, 0.0, side * tuning.escort_spread))


func _on_player_down(reason: StringName) -> void:
	EventBus.mission_failed.emit(reason)
	_request(&"inicio", reason)


func _on_ship_destroyed(_ship: Node) -> void:
	if combat == null or _status != Status.ACTIVE:
		return
	if combat.ships_alive() == 0:
		_status = Status.COMPLETE
		_notice = &"cumplida"
		_notice_left = tuning.notice_seconds   # no se descuenta con la misión cumplida: queda fijo
		EventBus.mission_complete.emit()
	else:
		_notice = &"hundido"
		_notice_left = tuning.notice_seconds


# ─────────────────────────────────────────────────────────────────────────────
# Actos
# ─────────────────────────────────────────────────────────────────────────────
func _update_act() -> void:
	var alt := player.altitude_m()
	var horiz: float = Vector2(player.velocity.x, player.velocity.z).length()
	var path_deg: float = rad_to_deg(atan2(player.velocity.y, maxf(horiz, 0.01)))

	var next: StringName = _act
	if alt <= tuning.rasante_alt:
		next = &"rasante"
	elif path_deg <= -tuning.picada_path_deg and alt < tuning.ingreso_alt:
		next = &"picada"
	elif alt >= tuning.ingreso_alt:
		next = &"ingreso"
	_set_act(next, true)


## El acto que corresponde a un avión recién puesto en su lugar (sin historia de vuelo).
func _resting_act() -> StringName:
	if player != null and player.altitude_m() <= tuning.rasante_alt:
		return &"rasante"
	return &"ingreso"


func _set_act(a: StringName, move_camera: bool) -> void:
	if a == _act:
		return
	_act = a
	EventBus.act_changed.emit(a)
	if move_camera and tuning.auto_camera and camera != null:
		match a:
			&"ingreso":
				camera.go_tactical()   # la vista panorámica del ingreso alto
			&"picada":
				camera.go_chase()      # la picada es dramática detrás del avión
			# rasante: NO forzamos cámara — dejás elegir chase/cockpit para el ataque


# ─────────────────────────────────────────────────────────────────────────────
# Guía: qué te pide el juego ahora
# ─────────────────────────────────────────────────────────────────────────────
func _compute_cue() -> StringName:
	if _status == Status.COMPLETE:
		return &"cumplida"
	if player == null or combat == null:
		return &""
	if player.is_flameout():
		return &"sin_fuel"
	if target() == null:
		return &""
	var alt := player.altitude_m()
	var dist := target_distance()
	var off_axis := absf(target_bearing()) > deg_to_rad(tuning.turn_cue_deg)

	match _act:
		&"ingreso":
			if off_axis:
				return &"virar"
			return &"picar" if dist <= tuning.dive_cue_dist else &"rumbo"
		&"picada":
			var sink_ms: float = -player.velocity.y * player.tuning.meters_per_unit
			if player.jet:
				var margin := player.jet.pullout_margin_m(player, tuning.pullout_warn_s)
				if not player.intent.assisted:
					margin += maxf(0.0, sink_ms) * tuning.pullout_warn_s
				if alt <= tuning.low_start_alt_m + margin or (player.intent.assisted and _cue == &"nivelar" and sink_ms > 3.0):
					return &"nivelar"
				if sink_ms > 3.0:
					return &"descendiendo"
				return &"picar"
			var seconds_to_water: float = alt / maxf(sink_ms, 1.0)
			return &"nivelar" if seconds_to_water <= tuning.pullout_warn_s else &"bajar"

	# Rasante: de lo más urgente a lo menos. Primero no dejarte ver; después, el arma.
	if alt > combat.tuning.detect_alt_m and not player.is_emcon():
		return &"mas_bajo"
	if not player.is_emcon():
		return &"emcon"
	if combat.exocet_stock > 0 and combat.has_lock():
		return &"exocet"       # el misil guía solo: con el blanco enganchado no hace falta apuntarle
	if off_axis and dist > combat.tuning.aa_range:
		return &"virar"
	if combat.exocet_stock > 0:
		return &"lockear" if dist <= combat.tuning.lock_range else &"acercarse"
	if player.bombs_remaining() > 0:
		return &"bomba"
	return &"canon"
