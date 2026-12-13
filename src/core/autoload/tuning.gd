class_name TuningRegistry
extends Node
## Tuning (autoload) — los parámetros de balance en runtime, en un solo lugar.
##
## Cada conjunto de tunables es un `Resource` con `@export` (FlightTuning, CombatTuning, …) guardado como .tres.
## La raíz de composición los carga por acá (`Tuning.add`) y se los INYECTA a los sistemas, que los leen directo
## (`tuning.gravity`), sin pasar por este nodo. Este nodo agrega lo que hace falta para TUNEAR:
##   · cambiar un valor en vivo avisando a quien cachea derivados (`Resource.changed`);
##   · saber qué se tocó respecto del archivo, y volver atrás;
##   · comparar al vuelo "lo mío" contra "el original" (A/B);
##   · guardar al .tres (sólo corriendo desde el editor / binario de desarrollo);
##   · recargar solo si el .tres cambió en disco (lo editaste en el inspector con el juego abierto).
##
## No conoce ninguna clase de datos concreta: descubre las propiedades por reflexión, así que un Resource de
## tuning nuevo aparece en el panel con sólo registrarlo.
## (El `class_name` es sólo para poder nombrar sus tipos: `TuningRegistry.Prop`. Se usa siempre como `Tuning`.)

signal set_added(key: StringName)
signal values_changed(key: StringName)   ## cambió uno o más valores del conjunto → refrescar la UI

const WATCH_INTERVAL := 0.5   ## cada cuánto se mira si el .tres cambió en disco (s)


## Una propiedad tuneable, descubierta por reflexión sobre el Resource.
class Prop:
	var name: StringName
	var type := TYPE_NIL          ## TYPE_FLOAT / TYPE_INT / TYPE_BOOL; otros tipos se muestran sólo-lectura
	var group := ""               ## @export_group
	var subgroup := ""            ## @export_subgroup
	var doc := ""                 ## el comentario `##` del script
	var ranged := false           ## tiene @export_range (el rango es un límite de diseño, no una sugerencia)
	var min_value := 0.0
	var max_value := 1.0
	var step := 0.0               ## 0 = sin paso declarado


## Un conjunto registrado: el Resource vivo + lo que hay en disco.
class TuningSet:
	var key: StringName
	var title := ""
	var path := ""
	var resource: Resource
	var props: Array[Prop] = []
	var baseline: Dictionary[StringName, Variant] = {}   ## valores del archivo (lo que restaura "Revertir")
	var stash: Dictionary[StringName, Variant] = {}      ## tus cambios, guardados mientras mirás el original
	var mtime := 0


var _sets: Dictionary[StringName, TuningSet] = {}
var _order: Array[StringName] = []
var _comparing := false
var _watch := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS   # recargar/guardar también en pausa
	set_process(can_save())                   # vigilar el disco sólo en desarrollo


# ─────────────────────────────────────────────────────────────────────────────
# Registro
# ─────────────────────────────────────────────────────────────────────────────
## Carga un Resource de tuning y lo registra. Devuelve el Resource (el mismo objeto que usa el juego).
## Llamarlo dos veces con la misma clave devuelve el ya registrado (sobrevive a recargar la escena).
func add(key: StringName, title: String, path: String) -> Resource:
	if _sets.has(key):
		return _sets[key].resource
	var res: Resource = load(path)
	if res == null:
		push_error("Tuning: no pude cargar %s" % path)
		return null
	var ts := TuningSet.new()
	ts.key = key
	ts.title = title
	ts.path = path
	ts.resource = res
	ts.props = _reflect(res)
	ts.baseline = _snapshot(ts)
	ts.mtime = FileAccess.get_modified_time(path)
	_sets[key] = ts
	_order.append(key)
	set_added.emit(key)
	return res


## Da de baja un conjunto (lo usan las pruebas; el juego no lo necesita).
func remove(key: StringName) -> void:
	_sets.erase(key)
	_order.erase(key)


func keys() -> Array[StringName]:
	return _order.duplicate()


func title(key: StringName) -> String:
	return _sets[key].title if _sets.has(key) else ""


func properties(key: StringName) -> Array[Prop]:
	if not _sets.has(key):
		return []
	return _sets[key].props


func property(key: StringName, prop: StringName) -> Prop:
	for p: Prop in properties(key):
		if p.name == prop:
			return p
	return null


# ─────────────────────────────────────────────────────────────────────────────
# Valores
# ─────────────────────────────────────────────────────────────────────────────
func get_value(key: StringName, prop: StringName) -> Variant:
	return _sets[key].resource.get(prop) if _sets.has(key) else null


## Valor que tiene el archivo en disco (el "original" de la comparación).
func baseline_value(key: StringName, prop: StringName) -> Variant:
	return _sets[key].baseline.get(prop) if _sets.has(key) else null


## Cambia un valor EN VIVO. Los sistemas lo ven en el próximo tick; quien cachea derivados se entera por
## `Resource.changed`. No toca el disco (eso es `save`). Se ignora mientras se compara con el original.
func set_value(key: StringName, prop: StringName, value: Variant) -> void:
	if _comparing or not _sets.has(key):
		return
	var ts := _sets[key]
	var current: Variant = ts.resource.get(prop)
	if current == null:
		push_warning("Tuning: '%s' no existe en %s" % [prop, key])
		return
	if typeof(current) == TYPE_INT and typeof(value) == TYPE_FLOAT:
		var f: float = value
		value = roundi(f)                      # un slider entrega float: a un entero se llega redondeando
	var v: Variant = type_convert(value, typeof(current))
	if _same(v, current):
		return
	ts.resource.set(prop, v)
	ts.resource.emit_changed()
	values_changed.emit(key)


## ¿Este valor difiere del archivo? (Mirando el original sigue marcando lo que VOS cambiaste.)
func is_modified(key: StringName, prop: StringName) -> bool:
	if not _sets.has(key):
		return false
	var ts := _sets[key]
	var mine: Variant = ts.stash[prop] if _comparing and ts.stash.has(prop) else ts.resource.get(prop)
	return not _same(mine, ts.baseline.get(prop))


func modified_count(key: StringName) -> int:
	var n := 0
	for p: Prop in properties(key):
		if is_modified(key, p.name):
			n += 1
	return n


## Vuelve al valor del archivo. Sin `prop`, revierte el conjunto entero.
func revert(key: StringName, prop: StringName = &"") -> void:
	if _comparing or not _sets.has(key):
		return
	var ts := _sets[key]
	for p: Prop in ts.props:
		if prop == &"" or p.name == prop:
			ts.resource.set(p.name, ts.baseline[p.name])
	ts.resource.emit_changed()
	values_changed.emit(key)


# ─────────────────────────────────────────────────────────────────────────────
# A/B: tus cambios contra el original, al vuelo
# ─────────────────────────────────────────────────────────────────────────────
func is_comparing() -> bool:
	return _comparing


## `true`: el juego pasa a usar los valores del archivo (tus cambios quedan guardados aparte).
## `false`: vuelven tus cambios. Sirve para sentir la diferencia sin perder nada.
func set_comparing(on: bool) -> void:
	if on == _comparing:
		return
	_comparing = on
	for key: StringName in _order:
		var ts := _sets[key]
		if on:
			ts.stash = _snapshot(ts)
			_apply(ts, ts.baseline)
		else:
			_apply(ts, ts.stash)
			ts.stash = {}
		ts.resource.emit_changed()
		values_changed.emit(key)


# ─────────────────────────────────────────────────────────────────────────────
# Disco
# ─────────────────────────────────────────────────────────────────────────────
## Sólo se puede escribir `res://` corriendo desde el editor o el binario de desarrollo; en un build exportado no.
func can_save() -> bool:
	return OS.has_feature("editor")


## Escribe el conjunto a su .tres. Lo guardado pasa a ser el nuevo "original".
func save(key: StringName) -> Error:
	if not _sets.has(key):
		return ERR_DOES_NOT_EXIST
	if not can_save():
		return ERR_UNAVAILABLE
	set_comparing(false)
	var ts := _sets[key]
	var err := ResourceSaver.save(ts.resource, ts.path)
	if err != OK:
		push_error("Tuning: no pude guardar %s (error %d)" % [ts.path, err])
		return err
	ts.baseline = _snapshot(ts)
	ts.mtime = FileAccess.get_modified_time(ts.path)
	values_changed.emit(key)
	print("Tuning: guardado %s" % ts.path)
	return OK


func _process(delta: float) -> void:
	_watch += delta
	if _watch < WATCH_INTERVAL:
		return
	_watch = 0.0
	for key: StringName in _order:
		var ts := _sets[key]
		if not FileAccess.file_exists(ts.path):
			continue   # un guardado "atómico" (temporal + renombrar) lo hace desaparecer un instante: se reintenta
		var m := FileAccess.get_modified_time(ts.path)
		if m != ts.mtime:
			ts.mtime = m
			_reload(ts)


## El archivo cambió por fuera (inspector, git, editor de texto): gana el disco.
func _reload(ts: TuningSet) -> void:
	var fresh: Resource = ResourceLoader.load(ts.path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if fresh == null:
		return
	set_comparing(false)
	for p: Prop in ts.props:
		ts.resource.set(p.name, fresh.get(p.name))
	ts.baseline = _snapshot(ts)
	ts.resource.emit_changed()
	values_changed.emit(ts.key)
	print("Tuning: %s cambió en disco → recargado" % ts.path)


# ─────────────────────────────────────────────────────────────────────────────
# Reflexión
# ─────────────────────────────────────────────────────────────────────────────
static func _reflect(res: Resource) -> Array[Prop]:
	var docs := _parse_docs(res.get_script() as Script)
	var out: Array[Prop] = []
	var group := ""
	var subgroup := ""
	for info: Dictionary in res.get_property_list():
		var usage: int = info["usage"]
		var pname: String = info["name"]
		if (usage & PROPERTY_USAGE_GROUP) != 0:
			group = pname
			subgroup = ""
			continue
		if (usage & PROPERTY_USAGE_SUBGROUP) != 0:
			subgroup = pname
			continue
		if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) == 0 or (usage & PROPERTY_USAGE_STORAGE) == 0:
			continue
		var p := Prop.new()
		p.name = StringName(pname)
		p.type = info["type"]
		p.group = group
		p.subgroup = subgroup
		p.doc = docs.get(pname, "")
		var hint: int = info["hint"]
		if hint == PROPERTY_HINT_RANGE:
			var hint_string: String = info["hint_string"]
			var parts := hint_string.split(",")
			if parts.size() >= 2 and parts[0].is_valid_float() and parts[1].is_valid_float():
				p.ranged = true
				p.min_value = parts[0].to_float()
				p.max_value = parts[1].to_float()
				if parts.size() >= 3 and parts[2].is_valid_float():
					p.step = parts[2].to_float()
		out.append(p)
	return out


## Saca el comentario `##` de cada `@export var` del código fuente (al final de la línea, o el bloque de arriba).
## En un build exportado el fuente no viaja: no hay tooltips, y no pasa nada.
static func _parse_docs(script: Script) -> Dictionary[String, String]:
	var out: Dictionary[String, String] = {}
	if script == null or script.source_code == "":
		return out
	var rx := RegEx.create_from_string("^@export[^#]*?\\bvar\\s+(\\w+)[^#]*(?:##\\s*(.*))?$")
	var pending := ""
	for line: String in script.source_code.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("##"):
			pending = (pending + " " + s.trim_prefix("##").strip_edges()).strip_edges()
			continue
		var m := rx.search(s)
		if m != null:
			var trailing := m.get_string(2).strip_edges()
			out[m.get_string(1)] = trailing if trailing != "" else pending
		pending = ""
	return out


static func _snapshot(ts: TuningSet) -> Dictionary[StringName, Variant]:
	var d: Dictionary[StringName, Variant] = {}
	for p: Prop in ts.props:
		d[p.name] = ts.resource.get(p.name)
	return d


static func _apply(ts: TuningSet, values: Dictionary[StringName, Variant]) -> void:
	for p: Prop in ts.props:
		if values.has(p.name):
			ts.resource.set(p.name, values[p.name])


static func _same(a: Variant, b: Variant) -> bool:
	if typeof(a) == TYPE_FLOAT and typeof(b) == TYPE_FLOAT:
		var fa: float = a
		var fb: float = b
		return is_equal_approx(fa, fb)
	return a == b
