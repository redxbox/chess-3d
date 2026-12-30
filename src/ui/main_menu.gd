extends Control
## The home screen. The live board stays visible behind a soft vignette; the
## choices are a swipeable fan of picture cards, with the focused card's title,
## a line about it and one big button underneath.

signal action(id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiCarousel = preload("res://src/ui/ui_carousel.gd")

var carousel := UiCarousel.new()
var _title: Label
var _tagline: Label
var _card_title: Label
var _card_sub: Label
var _primary: Button
var _dots := Control.new()
var _version: Label
var _ids: Array = []
var _continue_available := false
var _safe := Rect2()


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
	vec2 p = UV - vec2(0.5, 0.45);
	float v = smoothstep(0.25, 0.95, length(p * vec2(1.0, 1.3)));
	float bottom = smoothstep(0.45, 1.0, UV.y);
	COLOR = vec4(0.03, 0.025, 0.02, clamp(0.42 + v * 0.45 + bottom * 0.35, 0.0, 0.93));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	vignette.material = mat
	add_child(vignette)
	_title = UiKit.label("", 40, UiKit.INK, "Bold")
	add_child(_title)
	_tagline = UiKit.label("", 16, UiKit.INK_MUTED)
	add_child(_tagline)
	carousel.card_size = Vector2(420, 280)
	carousel.spacing = 290.0
	carousel.changed.connect(_on_changed)
	carousel.activated.connect(func(id: String) -> void: action.emit(id))
	add_child(carousel)
	_card_title = UiKit.label("", 28, UiKit.INK, "Bold")
	_card_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_card_title)
	_card_sub = UiKit.label("", 16, UiKit.INK_MUTED)
	_card_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_card_sub)
	_dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots.draw.connect(_draw_dots)
	add_child(_dots)
	_primary = UiKit.button("", true, 20)
	_primary.custom_minimum_size = Vector2(260, 60)
	_primary.pressed.connect(func() -> void: action.emit(carousel.current_id()))
	add_child(_primary)
	_version = UiKit.label("", 12, UiKit.INK_FAINT)
	add_child(_version)
	resized.connect(_layout)
	rebuild()


func set_version(text: String) -> void:
	_version.text = text


func set_continue_available(on: bool) -> void:
	if on == _continue_available and not _ids.is_empty():
		return
	_continue_available = on
	rebuild()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func rebuild() -> void:
	var cards := []
	if _continue_available:
		cards.append(["continue", "card_continue", "mode_continue"])
	cards.append_array([["ai", "card_ai", "mode_ai"], ["local", "card_local", "mode_local"],
		["themes", "card_themes", "mode_themes"], ["archive", "card_archive", "mode_archive"],
		["settings", "card_settings", "mode_settings"], ["learn", "card_learn", "mode_learn"]])
	var items := []
	_ids.clear()
	for c in cards:
		_ids.append(c[0])
		items.append({"id": c[0], "title": Strings.t(c[1]), "subtitle": Strings.t(c[1] + "_sub"), "texture": UiKit.art(c[2])})
	var focus := 0
	carousel.set_items(items, focus)
	apply_language()


func apply_language() -> void:
	_title.text = Strings.t("app_title")
	_tagline.text = Strings.t("tagline")
	for i in carousel.items.size():
		var key := "card_" + String(carousel.items[i].id)
		carousel.items[i].title = Strings.t(key)
		carousel.items[i].subtitle = Strings.t(key + "_sub")
	_on_changed(carousel.index, carousel.current_id())


func _on_changed(index: int, id: String) -> void:
	if index >= carousel.items.size():
		return
	_card_title.text = String(carousel.items[index].title)
	_card_sub.text = String(carousel.items[index].subtitle)
	_primary.text = Strings.t("play") if id in ["continue", "ai", "local"] else Strings.t("open")
	_dots.queue_redraw()
	_layout()


func _draw_dots() -> void:
	var n := carousel.items.size()
	var gap := 16.0
	var start := (_dots.size.x - (n - 1) * gap) * 0.5
	for i in n:
		var on := i == carousel.index
		var c := Vector2(start + i * gap, _dots.size.y * 0.5)
		if on:
			_dots.draw_rect(Rect2(c - Vector2(9, 3.5), Vector2(18, 7)), UiKit.GOLD)
		else:
			_dots.draw_circle(c, 3.5, Color(1, 1, 1, 0.3))


func _layout() -> void:
	var l := 34.0 + _safe.position.x
	var t := 24.0 + _safe.position.y
	if Strings.rtl():
		var r := size.x - 34.0 - _safe.size.x
		_title.position = Vector2(r - _title.get_minimum_size().x, t)
		_tagline.position = Vector2(r - _tagline.get_minimum_size().x, t + 52)
	else:
		_title.position = Vector2(l, t)
		_tagline.position = Vector2(l + 2, t + 52)
	var h := size.y
	var card_h := clampf(h * 0.44, 180.0, 320.0)
	var scale_k := card_h / 280.0
	carousel.card_size = Vector2(420, 280) * scale_k
	carousel.spacing = 290.0 * scale_k
	carousel.position = Vector2(0, h * 0.17)
	carousel.size = Vector2(size.x, card_h + 40)
	for c in carousel.get_children():
		c.size = carousel.card_size
		c.pivot_offset = carousel.card_size * 0.5
	carousel._layout()
	var y := carousel.position.y + carousel.size.y + 6
	_card_title.position = Vector2(0, y)
	_card_title.size = Vector2(size.x, 40)
	_card_sub.position = Vector2(0, y + 40)
	_card_sub.size = Vector2(size.x, 24)
	_dots.position = Vector2(0, y + 70)
	_dots.size = Vector2(size.x, 14)
	_primary.reset_size()
	_primary.position = Vector2((size.x - _primary.size.x) * 0.5, minf(y + 94, h - _primary.size.y - 18 - _safe.size.y))
	_version.position = Vector2(size.x - 26 - _safe.size.x - _version.get_minimum_size().x, h - 26 - _safe.size.y)
