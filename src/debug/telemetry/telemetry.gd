class_name Telemetry
extends RefCounted
## Telemetría del avión. Recibe una muestra por tick de simulación y guarda, para los gráficos, una versión
## DECIMADA: 30 tramos por segundo, cada uno con el mínimo y el máximo de sus ticks (no se pierden picos y
## dibujar es barato). Si se pide, además vuelca cada tick crudo a un CSV. La alimenta el autoload `Debug`;
## el juego no la conoce.

const SECONDS := 15.0            ## ventana visible de los gráficos (en tiempo de simulación)
const BUCKETS_PER_SECOND := 30

## Un canal medido. `lo`/`hi` fijan la escala; si son iguales, el gráfico se autoescala a lo que hay en la ventana.
class Channel:
	var id: StringName
	var label := ""
	var unit := ""
	var decimals := 0
	var color := Color.WHITE
	var lo := 0.0
	var hi := 0.0
	var last := 0.0                       ## último valor crudo
	var mins := PackedFloat32Array()      ## anillo: mínimo de cada tramo
	var maxs := PackedFloat32Array()      ## anillo: máximo de cada tramo
	var acc_min := INF
	var acc_max := -INF

var channels: Array[Channel] = []
var capacity := 0          ## tramos en la ventana
var count := 0             ## tramos válidos
var samples := 0           ## ticks recibidos en total
var _head := 0
var _per_bucket := 1
var _acc_n := 0
var _values := PackedFloat32Array()
var _file: FileAccess
var _file_path := ""
var _time := 0.0


func _init() -> void:
	_add(&"alt", "ALTITUD", "m", 0, Color(0.45, 0.8, 1.0))
	_add(&"speed", "VELOCIDAD", "kn", 0, Color(0.55, 1.0, 0.6))
	_add(&"vs", "VEL. VERTICAL", "m/s", 0, Color(0.8, 0.75, 1.0))
	_add(&"g", "G", "G", 1, Color(1.0, 0.62, 0.35))
	_add(&"aoa", "AoA", "°", 1, Color(1.0, 0.85, 0.35))
	_add(&"throttle", "ACELERADOR", "%", 0, Color(0.9, 0.9, 0.9), 0.0, 100.0)
	_add(&"fuel", "FUEL", "%", 1, Color(0.4, 0.9, 0.85), 0.0, 100.0)
	_add(&"signature", "FIRMA", "%", 0, Color(1.0, 0.45, 0.45), 0.0, 100.0)
	_add(&"stick_pitch", "PALANCA ↕", "", 2, Color(0.75, 0.8, 0.85), -1.0, 1.0)
	_add(&"stick_roll", "PALANCA ↔", "", 2, Color(0.6, 0.66, 0.72), -1.0, 1.0)
	_values.resize(channels.size())
	resize(Engine.physics_ticks_per_second)


func _add(id: StringName, label: String, unit: String, decimals: int, color: Color, lo: float = 0.0, hi: float = 0.0) -> void:
	var c := Channel.new()
	c.id = id
	c.label = label
	c.unit = unit
	c.decimals = decimals
	c.color = color
	c.lo = lo
	c.hi = hi
	channels.append(c)


## Dimensiona la ventana para un tick de simulación dado (se llama al arrancar).
func resize(ticks_per_second: int) -> void:
	_per_bucket = maxi(1, roundi(float(ticks_per_second) / float(BUCKETS_PER_SECOND)))
	capacity = roundi(SECONDS * float(BUCKETS_PER_SECOND))
	count = 0
	_head = 0
	_acc_n = 0
	for c: Channel in channels:
		c.mins.resize(capacity)
		c.maxs.resize(capacity)
		c.acc_min = INF
		c.acc_max = -INF


## Una muestra. Llamar una vez por tick, DESPUÉS del tick del avión.
func push(a: Aircraft, delta: float) -> void:
	var mpu: float = a.tuning.meters_per_unit
	_values[0] = a.altitude_m()
	_values[1] = a.speed_kn()
	_values[2] = a.velocity.y * mpu
	_values[3] = a.g_load()
	_values[4] = a.aoa_deg()
	_values[5] = a.throttle_pct()
	_values[6] = a.fuel_pct()
	_values[7] = a.signature() * 100.0
	_values[8] = a.intent.pitch
	_values[9] = a.intent.roll
	samples += 1
	_acc_n += 1
	var close := _acc_n >= _per_bucket
	for i: int in range(channels.size()):
		var c := channels[i]
		var v := _values[i]
		c.last = v
		c.acc_min = minf(c.acc_min, v)
		c.acc_max = maxf(c.acc_max, v)
		if close:
			c.mins[_head] = c.acc_min
			c.maxs[_head] = c.acc_max
			c.acc_min = INF
			c.acc_max = -INF
	if close:
		_acc_n = 0
		_head = (_head + 1) % capacity
		count = mini(count + 1, capacity)
	_time += delta
	if _file != null:
		var parts := PackedStringArray([String.num(_time, 4)])
		for i: int in range(channels.size()):
			parts.append(String.num(_values[i], 4))
		_file.store_line(",".join(parts))


## Índice en los anillos del tramo más viejo de la ventana (los siguientes van a continuación, módulo `capacity`).
func oldest() -> int:
	return posmod(_head - count, capacity)


# ─────────────────────────────────────────────────────────────────────────────
# Grabación a CSV (cruda: una fila por tick)
# ─────────────────────────────────────────────────────────────────────────────
func is_recording() -> bool:
	return _file != null


## Empieza a grabar en `user://telemetry/`. Devuelve la ruta absoluta del archivo ("" si no pudo).
func start_recording() -> String:
	stop_recording()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://telemetry"))
	var stamp := Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	var path := "user://telemetry/vuelo_%s.csv" % stamp
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null:
		push_error("Telemetría: no pude crear %s" % path)
		return ""
	var head := PackedStringArray(["t"])
	for c: Channel in channels:
		head.append(String(c.id))
	_file.store_line(",".join(head))
	_time = 0.0
	_file_path = ProjectSettings.globalize_path(path)
	return _file_path


## Corta la grabación. Devuelve la ruta del archivo que quedó.
func stop_recording() -> String:
	if _file == null:
		return ""
	_file.close()
	_file = null
	return _file_path
