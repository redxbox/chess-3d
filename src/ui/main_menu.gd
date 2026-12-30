extends Control
## The home screen. The live board stays visible behind a soft vignette. In the
## middle: the title and the ways to play. On the left a small swipeable fan of
## boards, on the right one of piece sets; a swipe restyles the live board
## behind the menu straight away.

signal action(id: String)
signal style_changed(board_id: String, piece_id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiCarousel = preload("res://src/ui/ui_carousel.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")
const NAMES := preload("res://src/ui/theme_picker.gd").NAMES

var boards := UiCarousel.new()
var pieces := UiCarousel.new()
var _title: Label
var _tagline: Label
var _board_caption: Label
var _piece_caption: Label
var _board_name: Label
var _piece_name: Label
var _column := VBoxContainer.new()
var _buttons := {}
var _icons := HBoxContainer.new()
var _icon_buttons := {}
var _version: Label
var _continue_available := false
var _safe := Rect2()
var _debounce := Timer.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var vignette := ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float centre = 1.0 - smoothstep(0.0, 0.32, abs(UV.x - 0.5));
	float edge = smoothstep(0.30, 0.5, abs(UV.x - 0.5));
	COLOR = vec4(0.035, 0.028, 0.022, clamp(0.38 + centre * 0.34 + edge * 0.18, 0.0, 0.9));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	vignette.material = mat
	add_child(vignette)
	_title = UiKit.label("", 40, UiKit.INK, "Bold")
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_tagline = UiKit.label("", 15, UiKit.INK_MUTED)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_tagline)
	_column.add_theme_constant_override("separation", 12)
	add_child(_column)
	for spec in [["continue", true], ["ai", false], ["local", false]]:
		var b := UiKit.button("", spec[1], 19)
		b.custom_minimum_size = Vector2(300, 58)
		b.pressed.connect(func() -> void: action.emit(spec[0]))
		_column.add_child(b)
		_buttons[spec[0]] = b
	_icons.add_theme_constant_override("separation", 26)
	_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in ["archive", "settings", "learn"]:
		var icon: String = {"archive": "moves", "settings": "gear", "learn": "hint"}[id]
		var ib := UiIconButton.make(icon, "", 52.0)
		ib.pressed.connect(func() -> void: action.emit(id))
		_icons.add_child(ib)
		_icon_buttons[id] = ib
	_column.add_child(_icons)
	for c in [boards, pieces]:
		c.card_size = Vector2(300, 200)
		c.spacing = 120.0
		c.fan = 0.55
		add_child(c)
	boards.changed.connect(func(_i: int, _id: String) -> void: _on_style_swiped())
	pieces.changed.connect(func(_i: int, _id: String) -> void: _on_style_swiped())
	_board_caption = UiKit.label("", 13, UiKit.GOLD, "Bold")
	_piece_caption = UiKit.label("", 13, UiKit.GOLD, "Bold")
	_board_name = UiKit.label("", 18, UiKit.INK, "Bold")
	_piece_name = UiKit.label("", 18, UiKit.INK, "Bold")
	for l in [_board_caption, _piece_caption, _board_name, _piece_name]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(l)
	_version = UiKit.label("", 12, UiKit.INK_FAINT)
	add_child(_version)
	_debounce.one_shot = true
	_debounce.wait_time = 0.45
	_debounce.process_callback = Timer.TIMER_PROCESS_IDLE
	_debounce.timeout.connect(func() -> void: style_changed.emit(boards.current_id(), pieces.current_id()))
	add_child(_debounce)
	resized.connect(_layout)


func set_styles(board_ids: Array, piece_ids: Array, board_now: String, piece_now: String) -> void:
	var b_items := []
	for id in board_ids:
		b_items.append({"id": id, "title": _name_of(id), "texture": UiKit.art("board_" + id)})
	var p_items := []
	for id in piece_ids:
		p_items.append({"id": id, "title": _name_of(id), "texture": UiKit.art("piece_" + id)})
	boards.set_items(b_items, maxi(0, board_ids.find(board_now)))
	pieces.set_items(p_items, maxi(0, piece_ids.find(piece_now)))
	_debounce.stop()
	_refresh_names()
	_layout()


func _name_of(id: String) -> String:
	var pair: Array = NAMES.get(id, [id.capitalize(), id])
	return String(pair[1] if Strings.rtl() else pair[0])


func _on_style_swiped() -> void:
	_refresh_names()
	_debounce.start()


func _refresh_names() -> void:
	_board_name.text = _name_of(boards.current_id())
	_piece_name.text = _name_of(pieces.current_id())


func set_version(text: String) -> void:
	_version.text = text


func set_continue_available(on: bool) -> void:
	_continue_available = on
	_buttons.continue.visible = on
	_buttons.ai.add_theme_stylebox_override("normal", UiKit.pill(Color(1, 1, 1, 0.08) if on else UiKit.GOLD, UiKit.GLASS_EDGE if on else Color(0, 0, 0, 0)))
	var ink := UiKit.INK if on else Color(0.13, 0.09, 0.04)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_buttons.ai.add_theme_color_override(key, ink)
	_layout()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func apply_language() -> void:
	_title.text = Strings.t("app_title")
	_tagline.text = Strings.t("tagline")
	_buttons.continue.text = Strings.t("card_continue")
	_buttons.ai.text = Strings.t("card_ai")
	_buttons.local.text = Strings.t("card_local")
	_board_caption.text = Strings.t("boards")
	_piece_caption.text = Strings.t("pieces")
	for key in _icon_buttons:
		_icon_buttons[key].set_caption({"archive": Strings.t("card_archive"), "settings": Strings.t("settings"), "learn": Strings.t("help")}[key])
	_refresh_names()
	_layout()


func _layout() -> void:
	var w := size.x
	var h := size.y
	var side_w := clampf(w * 0.24, 220.0, 380.0)
	var card := Vector2(side_w * 0.86, side_w * 0.86 / 1.5)
	var mid := h * 0.5
	var left_x := 34.0 + _safe.position.x
	var right_x := w - 34.0 - _safe.size.x - side_w
	var cards: Array = [[boards, left_x, _board_caption, _board_name], [pieces, right_x, _piece_caption, _piece_name]]
	for spec in cards:
		var c: Control = spec[0]
		var x: float = spec[1]
		c.card_size = card
		c.spacing = card.x * 0.16
		c.position = Vector2(x, mid - card.y * 0.5 - 20)
		c.size = Vector2(side_w, card.y + 40)
		c.refit()
		var cap: Label = spec[2]
		cap.position = Vector2(x, c.position.y - 26)
		cap.size = Vector2(side_w, 20)
		var nm: Label = spec[3]
		nm.position = Vector2(x, c.position.y + c.size.y + 2)
		nm.size = Vector2(side_w, 26)
	var t := 26.0 + _safe.position.y
	_title.position = Vector2(0, t)
	_title.size = Vector2(w, 52)
	_tagline.position = Vector2(0, t + 52)
	_tagline.size = Vector2(w, 22)
	_column.reset_size()
	var col_w := maxf(_column.size.x, 300.0)
	_column.size.x = col_w
	_column.position = Vector2((w - col_w) * 0.5, maxf(t + 92, mid - _column.size.y * 0.5 + 30))
	_version.position = Vector2(w - 26 - _safe.size.x - _version.get_minimum_size().x, h - 26 - _safe.size.y)
