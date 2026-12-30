extends Control
## A modal glass sheet over a dimmed board: a title, a close button and a
## scrolling column of content. It fades and rises in, and sinks away on close.

signal closed

const UiKit = preload("res://src/ui/ui_kit.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")

var content := VBoxContainer.new()
var title_label: Label
var panel := PanelContainer.new()
var sheet_width := 640.0
var _scrim := ColorRect.new()


static func make(title: String, width := 640.0) -> Control:
	var s = load("res://src/ui/ui_sheet.gd").new()
	s.sheet_width = width
	s._build(title)
	return s


func _build(title: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.color = UiKit.SCRIM
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	_scrim.gui_input.connect(func(e: InputEvent) -> void:
		if (e is InputEventMouseButton and e.pressed):
			close()
	)
	add_child(_scrim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var style := UiKit.panel(30, Color(0.105, 0.095, 0.086, 0.96), UiKit.GLASS_EDGE, 34)
	style.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", style)
	panel.custom_minimum_size = Vector2(sheet_width, 0)
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var header := HBoxContainer.new()
	column.add_child(header)
	title_label = UiKit.label(title, 26, UiKit.INK, "Bold")
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_button := UiIconButton.make("close", "", 46.0)
	close_button.pressed.connect(close)
	header.add_child(close_button)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, 80)
	column.add_child(scroll)
	content.add_theme_constant_override("separation", 12)
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(content)
	scroll.set_meta("sheet_scroll", true)
	hide()


func set_title(text: String) -> void:
	title_label.text = text


## Fits the scroll area to its content up to 78% of the screen height.
func _fit() -> void:
	var scroll: ScrollContainer = content.get_parent()
	var wanted := content.get_combined_minimum_size().y
	scroll.custom_minimum_size.y = minf(wanted, size.y * 0.62)


func open() -> void:
	panel.layout_direction = Control.LAYOUT_DIRECTION_RTL if load("res://src/ui/strings.gd").rtl() else Control.LAYOUT_DIRECTION_LTR
	show()
	await get_tree().process_frame
	_fit()
	panel.pivot_offset = panel.size * 0.5
	modulate.a = 0.0
	panel.scale = Vector2.ONE * 0.96
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "modulate:a", 1.0, 0.18)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.22)


func close() -> void:
	if not visible:
		return
	var tween := create_tween().set_parallel(true)
	tween.tween_property(self, "modulate:a", 0.0, 0.14)
	tween.tween_property(panel, "scale", Vector2.ONE * 0.97, 0.14)
	tween.chain().tween_callback(func() -> void:
		hide()
		closed.emit()
	)


## A settings row: an optional icon, a title with an optional hint under it,
## and a control on the far side.
static func row(title: String, hint: String, control: Control) -> PanelContainer:
	var box := PanelContainer.new()
	var style := UiKit.panel(18, Color(1, 1, 1, 0.045), Color(1, 1, 1, 0.06), 0)
	style.content_margin_left = 18
	style.content_margin_right = 14
	style.content_margin_top = 10
	style.content_margin_bottom = 10
	box.add_theme_stylebox_override("panel", style)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	box.add_child(h)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(texts)
	var t := UiKit.label(title, 18, UiKit.INK, "Medium")
	t.name = "Title"
	texts.add_child(t)
	if hint != "":
		var s := UiKit.label(hint, 14, UiKit.INK_FAINT)
		s.name = "Hint"
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(s)
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(control)
	return box


static func section(text: String) -> Label:
	var l := UiKit.label(text, 14, UiKit.GOLD, "Bold")
	l.uppercase = true
	return l
