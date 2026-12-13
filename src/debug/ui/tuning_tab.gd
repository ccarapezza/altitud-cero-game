class_name DebugTuningTab
extends VBoxContainer
## Editor de UN conjunto de tunables (una pestaña del panel F1), generado por reflexión: una fila por `@export`,
## agrupadas por `@export_group` / `@export_subgroup`, con el comentario `##` del script como ayuda.
## No sabe qué Resource edita: todo pasa por el autoload `Tuning`.

class Group:
	var title := ""
	var header: Button
	var body: VBoxContainer
	var collapsed := false
	var rows: Array[DebugTuningRow] = []
	var sub_labels: Array[Label] = []

var key: StringName
var _groups: Array[Group] = []
var _only_modified := false
var _save: Button
var _revert: Button
var _compare: Button
var _info: Label


func _ready() -> void:
	add_theme_constant_override(&"separation", 6)
	_build_toolbar()
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.focus_mode = Control.FOCUS_NONE
	add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override(&"separation", 2)
	scroll.add_child(list)

	var group: Group = null
	var sub := ""
	for p: TuningRegistry.Prop in Tuning.properties(key):
		if group == null or group.title != _title_of(p.group):
			group = _add_group(list, _title_of(p.group))
			sub = ""
		if p.subgroup != sub:
			sub = p.subgroup
			if sub != "":
				var sl := DebugTheme.label("  " + sub, DebugTheme.DIM, 12)
				group.body.add_child(sl)
				group.sub_labels.append(sl)
		var row := DebugTuningRow.new()
		row.key = key
		row.prop = p
		group.body.add_child(row)
		group.rows.append(row)
	Tuning.values_changed.connect(_on_values_changed)
	_refresh()


func _title_of(group: String) -> String:
	return group if group != "" else "General"


func _on_values_changed(changed_key: StringName) -> void:
	if changed_key == key:
		_refresh()


func _build_toolbar() -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 6)
	add_child(bar)
	_save = DebugTheme.button("Guardar", "Escribe estos valores al .tres. Pasan a ser el nuevo original.")
	_save.pressed.connect(func() -> void: Tuning.save(key))
	bar.add_child(_save)
	_revert = DebugTheme.button("Revertir todo", "Vuelve todo el conjunto a los valores del archivo.")
	_revert.pressed.connect(func() -> void: Tuning.revert(key))
	bar.add_child(_revert)
	_compare = DebugTheme.button("Ver original · F3", "Alterna entre TUS cambios y el archivo, sin perder nada.\nPara sentir la diferencia mientras volás.")
	_compare.toggle_mode = true
	_compare.toggled.connect(func(on: bool) -> void: Tuning.set_comparing(on))
	bar.add_child(_compare)
	var filter := DebugTheme.toggle("Sólo cambios", "Muestra únicamente lo que tocaste.")
	filter.toggled.connect(func(on: bool) -> void:
		_only_modified = on
		_refresh())
	bar.add_child(filter)
	_info = DebugTheme.label("", DebugTheme.DIM, 12)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_info)


func _add_group(list: VBoxContainer, title: String) -> Group:
	var g := Group.new()
	g.title = title
	g.header = DebugTheme.button("")
	g.header.alignment = HORIZONTAL_ALIGNMENT_LEFT
	g.header.add_theme_color_override(&"font_color", DebugTheme.ACCENT)
	g.header.pressed.connect(func() -> void:
		g.collapsed = not g.collapsed
		_refresh())
	list.add_child(g.header)
	g.body = VBoxContainer.new()
	g.body.add_theme_constant_override(&"separation", 0)
	list.add_child(g.body)
	_groups.append(g)
	return g


## Cada vez que cambia algo del conjunto: las filas se releen solas; acá van conteos, filtros y botones.
func _refresh() -> void:
	var comparing := Tuning.is_comparing()
	var total := 0
	for g: Group in _groups:
		var changed := 0
		var shown := 0
		for row: DebugTuningRow in g.rows:
			row.refresh()
			row.visible = row.is_modified() or not _only_modified
			if row.visible:
				shown += 1
			if row.is_modified():
				changed += 1
		total += changed
		g.header.text = "%s %s%s" % ["▸" if g.collapsed else "▾", g.title, ("    ● %d" % changed) if changed > 0 else ""]
		g.header.visible = shown > 0
		g.body.visible = shown > 0 and not g.collapsed
		for sl: Label in g.sub_labels:
			sl.visible = not _only_modified
	_compare.set_pressed_no_signal(comparing)
	_save.disabled = total == 0 or not Tuning.can_save()
	_revert.disabled = total == 0 or comparing
	if comparing:
		_info.text = "VIENDO EL ORIGINAL — tus %d cambio(s) están guardados aparte. F3 para volver." % total
		_info.add_theme_color_override(&"font_color", DebugTheme.MODIFIED)
	else:
		var disk := "" if Tuning.can_save() else "  (build exportado: no se puede guardar)"
		_info.text = ("%d cambio(s) sin guardar" % total if total > 0 else "Igual que el archivo") + disk
		_info.add_theme_color_override(&"font_color", DebugTheme.MODIFIED if total > 0 else DebugTheme.DIM)
