extends Control
## The home screen: a calm panel down the left third with the title, the ways
## to play and a row of round icons; the live 3D board fills the rest of the
## screen, seen from a low cinematic angle (main.gd moves the camera).

signal action(id: String)
signal style_changed(board_id: String, piece_id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")

var _panel := Control.new()
var _title: Label
var _tagline: Label
var _rule := ColorRect.new()
var _column := VBoxContainer.new()
var _buttons := {}
var _icons := HBoxContainer.new()
var _icon_buttons := {}
var _version: Label
var _safe := Rect2()
static var _title_font: Font


static func title_font() -> Font:
	if _title_font == null:
		var bytes := FileAccess.get_file_as_bytes("res://assets/fonts/Cinzel.fontdata")
		if bytes.is_empty():
			_title_font = UiKit.font("Bold")
		else:
			var f := FontFile.new()
			f.data = bytes
			f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			var v := FontVariation.new()
			v.base_font = f
			v.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): 600}
			v.spacing_glyph = 3
			_title_font = v
	return _title_font


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# The panel: a soft dark gradient that fades into the scene on its right.
	_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float fade = 1.0 - smoothstep(0.78, 1.0, UV.x);
	vec3 top = vec3(0.105, 0.105, 0.115);
	vec3 bottom = vec3(0.055, 0.052, 0.058);
	COLOR = vec4(mix(top, bottom, UV.y), 0.94 * fade);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	shade.material = mat
	_panel.add_child(shade)
	add_child(_panel)
	_title = UiKit.label("", 46, Color(0.86, 0.76, 0.55))
	_title.add_theme_font_override("font", title_font())
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_title)
	_rule.color = Color(UiKit.GOLD, 0.45)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_rule)
	_tagline = UiKit.label("", 14, UiKit.INK_MUTED)
	_tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_panel.add_child(_tagline)
	_column.add_theme_constant_override("separation", 14)
	_panel.add_child(_column)
	for spec in [["continue", true], ["ai", false], ["local", false]]:
		var b := UiKit.button("", spec[1], 18)
		b.custom_minimum_size = Vector2(250, 56)
		b.pressed.connect(func() -> void: action.emit(spec[0]))
		_column.add_child(b)
		_buttons[spec[0]] = b
	_icons.add_theme_constant_override("separation", 18)
	_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	for id in ["settings", "themes", "archive", "learn"]:
		var icon: String = {"settings": "gear", "themes": "view", "archive": "moves", "learn": "hint"}[id]
		var ib := UiIconButton.make(icon, "", 50.0)
		ib.pressed.connect(func() -> void: action.emit(id))
		_icons.add_child(ib)
		_icon_buttons[id] = ib
	_panel.add_child(_icons)
	_version = UiKit.label("", 12, UiKit.INK_FAINT)
	add_child(_version)
	resized.connect(_layout)


## Kept for callers from the carousel era; the home screen no longer shows
## style choices (they live behind the style icon).
func set_styles(_board_ids: Array, _piece_ids: Array, _board_now: String, _piece_now: String) -> void:
	pass


func set_version(text: String) -> void:
	_version.text = text


func set_continue_available(on: bool) -> void:
	_buttons.continue.visible = on
	_buttons.ai.add_theme_stylebox_override("normal", UiKit.pill(Color(1, 1, 1, 0.07) if on else UiKit.GOLD, UiKit.GLASS_EDGE if on else Color(0, 0, 0, 0)))
	var ink := UiKit.INK if on else Color(0.13, 0.09, 0.04)
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_buttons.ai.add_theme_color_override(key, ink)
	_layout()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func apply_language() -> void:
	_title.text = Strings.t("app_title").to_upper() if not Strings.rtl() else Strings.t("app_title")
	_title.add_theme_font_override("font", UiKit.font("Bold") if Strings.rtl() else title_font())
	_tagline.text = Strings.t("tagline")
	_buttons.continue.text = Strings.t("card_continue")
	_buttons.ai.text = Strings.t("card_ai")
	_buttons.local.text = Strings.t("card_local")
	_layout()


func _layout() -> void:
	var w := size.x
	var h := size.y
	var panel_w := clampf(w * 0.36, 320.0, 520.0) + _safe.position.x
	_panel.position = Vector2.ZERO
	_panel.size = Vector2(panel_w, h)
	var inner_x := _safe.position.x
	var inner_w := panel_w * 0.82 - _safe.position.x
	_column.reset_size()
	_icons.reset_size()
	var block_h := 64.0 + 14.0 + 22.0 + 30.0 + _column.size.y + 26.0 + _icons.size.y
	var y := maxf(_safe.position.y + 20.0, (h - block_h) * 0.5)
	_title.position = Vector2(inner_x, y)
	_title.size = Vector2(inner_w, 64)
	_rule.size = Vector2(56, 1.5)
	_rule.position = Vector2(inner_x + (inner_w - 56) * 0.5, y + 70)
	_tagline.position = Vector2(inner_x, y + 80)
	_tagline.size = Vector2(inner_w, 22)
	var col_w := minf(inner_w - 40.0, 300.0)
	_column.size.x = col_w
	_column.position = Vector2(inner_x + (inner_w - col_w) * 0.5, y + 132)
	_icons.position = Vector2(inner_x + (inner_w - _icons.size.x) * 0.5, _column.position.y + _column.size.y + 26.0)
	_version.position = Vector2(w - 26 - _safe.size.x - _version.get_minimum_size().x, h - 26 - _safe.size.y)
