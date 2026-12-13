class_name DebugPanel
extends PanelContainer
## Panel de desarrollo (F1): una pestaña por conjunto de tunables registrado en `Tuning` + "Laboratorio".
## Va acoplado a la derecha y deja libre la franja de instrumentos de abajo.

const LAB := &"lab"

var tools: DebugTools
var _bar: HBoxContainer
var _stack: MarginContainer
var _keys: Array[StringName] = []
var _buttons: Array[Button] = []
var _pages: Array[Control] = []


func _ready() -> void:
	theme = DebugTheme.make()
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_bottom = 1.0
	offset_left = -490.0
	offset_right = -10.0
	offset_top = 10.0
	offset_bottom = -320.0
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	add_child(box)
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override(&"separation", 4)
	box.add_child(_bar)
	_stack = MarginContainer.new()
	_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(_stack)

	var lab := DebugLabTab.new()
	lab.tools = tools
	_add_page(LAB, "Laboratorio", lab)
	for key: StringName in Tuning.keys():
		_add_tuning(key)
	Tuning.set_added.connect(_add_tuning)
	show_tab(_keys[1] if _keys.size() > 1 else LAB)


func _add_tuning(key: StringName) -> void:
	if _keys.has(key):
		return
	var tab := DebugTuningTab.new()
	tab.key = key
	_add_page(key, Tuning.title(key), tab)


func _add_page(key: StringName, title: String, page: Control) -> void:
	var b := DebugTheme.button(title)
	b.toggle_mode = true
	b.pressed.connect(func() -> void: show_tab(key))
	# "Laboratorio" queda siempre al final de la barra.
	_bar.add_child(b)
	if key != LAB and _keys.has(LAB):
		_bar.move_child(b, _bar.get_child_count() - 2)
	page.visible = false
	_stack.add_child(page)
	_keys.append(key)
	_buttons.append(b)
	_pages.append(page)


func show_tab(key: StringName) -> void:
	if not _keys.has(key):
		return
	for i: int in range(_keys.size()):
		var on := _keys[i] == key
		_pages[i].visible = on
		_buttons[i].set_pressed_no_signal(on)
