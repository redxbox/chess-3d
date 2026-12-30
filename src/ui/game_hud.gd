extends Control
## The in-game overlay: a player plate in each top corner, a status pill
## between them, round controls in the bottom corners and a slide-out move list.
## The board stays clear in the middle.

signal undo_pressed
signal hint_pressed
signal view_pressed
signal menu_pressed

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")
const UiPlayerCard = preload("res://src/ui/ui_player_card.gd")

var white_card := UiPlayerCard.new()
var black_card := UiPlayerCard.new()
var status_pill := PanelContainer.new()
var status_label: Label
var fps_label: Label
var moves_panel := PanelContainer.new()
var moves_text := RichTextLabel.new()
var _left := HBoxContainer.new()
var _right := HBoxContainer.new()
var _buttons := {}
var _moves_open := false
var _safe := Rect2(0, 0, 0, 0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(white_card)
	black_card.mirrored = true
	add_child(black_card)
	var pill_style := UiKit.pill(UiKit.GLASS, UiKit.GLASS_EDGE)
	pill_style.content_margin_top = 8
	pill_style.content_margin_bottom = 8
	status_pill.add_theme_stylebox_override("panel", pill_style)
	status_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	status_label = UiKit.label("", 18, UiKit.INK, "Bold")
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_pill.add_child(status_label)
	add_child(status_pill)
	for spec in [["undo", _left], ["hint", _left], ["view", _right], ["moves", _right], ["menu", _right]]:
		var b := UiIconButton.make(spec[0], Strings.t(spec[0]), 60.0)
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		(spec[1] as HBoxContainer).add_child(b)
		_buttons[spec[0]] = b
	_buttons.undo.pressed.connect(func() -> void: undo_pressed.emit())
	_buttons.hint.pressed.connect(func() -> void: hint_pressed.emit())
	_buttons.view.pressed.connect(func() -> void: view_pressed.emit())
	_buttons.menu.pressed.connect(func() -> void: menu_pressed.emit())
	_buttons.moves.pressed.connect(toggle_moves)
	for row in [_left, _right]:
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
	var moves_style := UiKit.panel(24, UiKit.GLASS, UiKit.GLASS_EDGE, 16)
	moves_style.set_content_margin_all(18)
	moves_panel.add_theme_stylebox_override("panel", moves_style)
	moves_panel.custom_minimum_size = Vector2(250, 0)
	moves_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	moves_text.bbcode_enabled = true
	moves_text.scroll_following = true
	moves_text.add_theme_font_override("normal_font", UiKit.font("Medium"))
	moves_text.add_theme_font_override("bold_font", UiKit.font("Bold"))
	moves_text.add_theme_font_size_override("normal_font_size", 17)
	moves_text.add_theme_font_size_override("bold_font_size", 17)
	moves_text.add_theme_color_override("default_color", UiKit.INK)
	moves_panel.add_child(moves_text)
	moves_panel.visible = false
	add_child(moves_panel)
	fps_label = UiKit.label("", 13, UiKit.INK_FAINT)
	fps_label.visible = false
	add_child(fps_label)
	resized.connect(_layout)
	_layout()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func _layout() -> void:
	var pad := 18.0
	var l := pad + _safe.position.x
	var t := pad * 0.7 + _safe.position.y
	var r := pad + _safe.size.x
	var b := pad * 0.8 + _safe.size.y
	var card_w := clampf(size.x * 0.24, 230.0, 300.0)
	white_card.size = Vector2(card_w, 74)
	black_card.size = Vector2(card_w, 74)
	var rtl := Strings.rtl()
	var left_card := black_card if rtl else white_card
	var right_card := white_card if rtl else black_card
	left_card.mirrored = false
	right_card.mirrored = true
	left_card.position = Vector2(l, t)
	right_card.position = Vector2(size.x - r - card_w, t)
	status_pill.reset_size()
	status_pill.position = Vector2((size.x - status_pill.size.x) * 0.5, t + 14)
	_left.reset_size()
	_right.reset_size()
	_left.position = Vector2(l, size.y - b - _left.size.y)
	_right.position = Vector2(size.x - r - _right.size.x, size.y - b - _right.size.y)
	var top := t + 90.0
	var bottom := size.y - b - _right.size.y - 12.0
	moves_panel.size = Vector2(250, maxf(120.0, bottom - top))
	moves_panel.position = Vector2(size.x - r - 250.0 if _moves_open else size.x + 20.0, top)
	fps_label.position = Vector2(size.x * 0.5 - 50, size.y - b - 16)


func toggle_moves() -> void:
	_moves_open = not _moves_open
	moves_panel.visible = true
	var r := 18.0 + _safe.size.x
	var target := size.x - r - 250.0 if _moves_open else size.x + 20.0
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(moves_panel, "position:x", target, 0.24)
	if not _moves_open:
		tween.tween_callback(func() -> void: moves_panel.visible = false)
	_buttons.moves.set_badge(false)


func set_status(text: String, alert := false) -> void:
	status_label.text = text
	status_label.add_theme_color_override("font_color", UiKit.DANGER if alert else UiKit.INK)
	status_pill.reset_size()
	status_pill.position.x = (size.x - status_pill.size.x) * 0.5


func set_moves(notation: Array) -> void:
	if notation.is_empty():
		moves_text.text = "[color=#9a9184]%s[/color]" % Strings.t("no_moves")
		return
	var text := "[table=3]"
	for i in range(0, notation.size(), 2):
		text += "[cell][color=#9a9184]%d.[/color]  [/cell][cell]%s    [/cell][cell]%s[/cell]" % [i / 2 + 1, notation[i], notation[i + 1] if i + 1 < notation.size() else ""]
	text += "[/table]"
	moves_text.text = text
	if not _moves_open:
		_buttons.moves.set_badge(true)


func set_hint_enabled(on: bool) -> void:
	_buttons.hint.modulate.a = 1.0 if on else 0.45


func apply_language() -> void:
	for key in _buttons:
		_buttons[key].set_caption(Strings.t(key))
	layout_direction = Control.LAYOUT_DIRECTION_LTR
	_layout()


## True when a screen point (viewport coordinates) lands on one of the HUD's
## own controls, so the game can ignore that touch for the board underneath.
func hit(point: Vector2) -> bool:
	if not visible:
		return false
	var targets: Array = [_left, _right]
	if moves_panel.visible:
		targets.append(moves_panel)
	for c in targets:
		var xf: Transform2D = c.get_global_transform_with_canvas()
		var r := Rect2(xf.origin, c.size * xf.get_scale())
		if r.grow(6.0).has_point(point):
			return true
	return false
