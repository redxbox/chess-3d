extends Control
## The in-game overlay, laid out like a broadcast: the opponent's plate in the
## top-left corner and yours in the bottom-left, a slim evaluation bar down the
## left edge between them, three large round controls in the bottom-right
## corner and a slide-out move list. The board stays clear in the middle.

signal undo_pressed
signal hint_pressed
signal view_pressed
signal menu_pressed
signal resign_pressed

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
var _left := HBoxContainer.new()  # small secondary controls
var _right := HBoxContainer.new()
var _buttons := {}
var _moves_open := false
var _safe := Rect2(0, 0, 0, 0)
## True when Black sits at the bottom (you play Black against the computer).
var flipped := false
var eval_bar := Control.new()
var _eval_label: Label
var _eval_fraction := 0.5
var _eval_shown := 0.5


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
	# Big controls in the bottom-right corner; hint, view and the move list
	# stay one tap away on the small row above them.
	for spec in [["hint", _left, 54.0], ["view", _left, 54.0], ["moves", _left, 54.0], ["menu", _right, 70.0], ["undo", _right, 70.0], ["flag", _right, 70.0]]:
		var b := UiIconButton.make("gear" if spec[0] == "menu" else spec[0], "", spec[2])
		b.process_mode = Node.PROCESS_MODE_ALWAYS
		(spec[1] as BoxContainer).add_child(b)
		_buttons[spec[0]] = b
	_buttons.undo.pressed.connect(func() -> void: undo_pressed.emit())
	_buttons.hint.pressed.connect(func() -> void: hint_pressed.emit())
	_buttons.view.pressed.connect(func() -> void: view_pressed.emit())
	_buttons.menu.pressed.connect(func() -> void: menu_pressed.emit())
	_buttons.flag.pressed.connect(func() -> void: resign_pressed.emit())
	_buttons.moves.pressed.connect(toggle_moves)
	for row in [_left, _right]:
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(row)
	eval_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	eval_bar.draw.connect(_draw_eval)
	add_child(eval_bar)
	_eval_label = UiKit.label("0.0", 12, UiKit.INK_MUTED, "Bold")
	_eval_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_eval_label)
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
	var pad := 20.0
	var l := pad + _safe.position.x
	var t := pad * 0.7 + _safe.position.y
	var r := pad + _safe.size.x
	var b := pad * 0.8 + _safe.size.y
	var card_w := clampf(size.x * 0.22, 230.0, 290.0)
	white_card.size = Vector2(card_w, 74)
	black_card.size = Vector2(card_w, 74)
	var top_card := white_card if flipped else black_card
	var bottom_card := black_card if flipped else white_card
	top_card.mirrored = false
	bottom_card.mirrored = false
	top_card.position = Vector2(l, t)
	bottom_card.position = Vector2(l, size.y - b - 74)
	# Evaluation bar: down the left edge, between the two plates.
	var bar_top := t + 74 + 16
	var bar_bottom := size.y - b - 74 - 30
	eval_bar.position = Vector2(l + 4, bar_top)
	eval_bar.size = Vector2(12, maxf(40.0, bar_bottom - bar_top))
	_eval_label.position = Vector2(l - 2, bar_bottom + 4)
	_eval_label.size = Vector2(40, 16)
	status_pill.reset_size()
	status_pill.position = Vector2((size.x - status_pill.size.x) * 0.5, t + 14)
	_left.reset_size()
	_right.reset_size()
	_right.position = Vector2(size.x - r - _right.size.x, size.y - b - _right.size.y)
	_left.position = Vector2(size.x - r - _left.size.x, _right.position.y - _left.size.y - 14)
	var top := t + 20.0
	var bottom := _left.position.y - 14.0
	moves_panel.size = Vector2(250, maxf(120.0, bottom - top))
	moves_panel.position = Vector2(size.x - r - 250.0 if _moves_open else size.x + 20.0, top)
	fps_label.position = Vector2(size.x * 0.5 - 50, size.y - b - 16)
	eval_bar.queue_redraw()


func set_flipped(on: bool) -> void:
	if on != flipped:
		flipped = on
		_layout()


## Engine score in centipawns from White's side; the bar fills from the
## bottom with the colour of the side at the bottom.
func set_eval(centipawns: int) -> void:
	var cp := clampi(centipawns, -2000, 2000)
	_eval_fraction = 0.5 + 0.5 * tanh(float(cp) / 450.0)
	if absi(centipawns) >= 90000:
		_eval_label.text = "M"
	else:
		_eval_label.text = "%+.1f" % (centipawns / 100.0)
	var tween := create_tween()
	tween.tween_method(func(v: float) -> void:
		_eval_shown = v
		eval_bar.queue_redraw(), _eval_shown, _eval_fraction, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _draw_eval() -> void:
	var sz := eval_bar.size
	var rect := Rect2(Vector2.ZERO, sz)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.055, 0.05, 0.85)
	bg.set_corner_radius_all(6)
	bg.border_color = Color(1, 1, 1, 0.10)
	bg.set_border_width_all(1)
	eval_bar.draw_style_box(bg, rect)
	var white_share := _eval_shown
	var bottom_share := 1.0 - white_share if flipped else white_share
	var h := (sz.y - 4) * bottom_share
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.93, 0.89, 0.80) if not flipped else Color(0.16, 0.14, 0.13)
	fill.set_corner_radius_all(5)
	eval_bar.draw_style_box(fill, Rect2(2, sz.y - 2 - h, sz.x - 4, h))
	eval_bar.draw_line(Vector2(0, sz.y * 0.5), Vector2(sz.x, sz.y * 0.5), Color(UiKit.GOLD, 0.7), 1.0)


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
		_buttons[key].set_caption("")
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
