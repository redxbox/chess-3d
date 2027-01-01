extends PanelContainer
## A row of mutually exclusive options in one pill (Easy | Medium | Hard ...).

signal selected(id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")

var _row := HBoxContainer.new()
var _buttons := {}
var value := ""


func _init() -> void:
	var bg := UiKit.pill(Color(1, 1, 1, 0.07), UiKit.GLASS_EDGE)
	bg.set_content_margin_all(4)
	add_theme_stylebox_override("panel", bg)
	_row.add_theme_constant_override("separation", 4)
	add_child(_row)
	process_mode = Node.PROCESS_MODE_ALWAYS


## options: Array of [id, label]
func set_options(options: Array, current: String) -> void:
	for child in _row.get_children():
		child.queue_free()
	_buttons.clear()
	for option in options:
		var b := Button.new()
		b.text = String(option[1])
		b.focus_mode = Control.FOCUS_NONE
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_override("font", UiKit.font("Medium"))
		b.add_theme_font_size_override("font_size", 16)
		b.pressed.connect(_pick.bind(String(option[0])))
		_row.add_child(b)
		_buttons[String(option[0])] = b
	set_value(current)


func set_label(id: String, text: String) -> void:
	if _buttons.has(id):
		_buttons[id].text = text


func set_value(id: String) -> void:
	value = id
	for key in _buttons:
		var b: Button = _buttons[key]
		var on: bool = key == id
		var style := UiKit.pill(UiKit.GOLD if on else Color(0, 0, 0, 0))
		style.content_margin_left = 12
		style.content_margin_right = 12
		for state in ["normal", "hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(state, style)
		var ink := Color(0.14, 0.10, 0.05) if on else UiKit.INK_MUTED
		for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(k, ink)


func _pick(id: String) -> void:
	set_value(id)
	selected.emit(id)
