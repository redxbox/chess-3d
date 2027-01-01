extends Control
## New game against the computer, on one clean screen over the live board:
## difficulty as four cards, which side to play as three round tokens, and the
## look as three theme thumbnails that restyle the board behind as you tap,
## and the time control (off by default) as one pill of five choices.

signal start_requested(level: String, color: String, time_control: String)
signal theme_picked(theme_id: String)
signal closed

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const UiIconButton = preload("res://src/ui/ui_icon_button.gd")
const ROUNDED = preload("res://src/ui/rounded_image.gdshader")

const LEVELS := ["easy", "medium", "hard", "professional"]
const COLORS := ["white", "random", "black"]
## Minutes per side + seconds added per move; "off" plays without a clock.
const TIME_CONTROLS := ["off", "3+2", "5+0", "10+0", "15+10"]
const UiSegmented = preload("res://src/ui/ui_segmented.gd")

var level := "medium"
var color := "white"
var theme_id := ""
var time_control := "off"
var _time_pill := UiSegmented.new()
var _time_hint: Label
var start_button: Button
var _back := UiIconButton.make("back", "", 52.0)
var _title: Label
var _sections := {}
var _level_row := HBoxContainer.new()
var _level_cards := {}
var _level_hint: Label
var _color_row := HBoxContainer.new()
var _color_tokens := {}
var _theme_row := HBoxContainer.new()
var _theme_cards := {}
var _theme_names := {}
var _safe := Rect2()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
void fragment() {
	float v = smoothstep(0.0, 1.0, UV.y);
	COLOR = vec4(mix(vec3(0.07, 0.066, 0.07), vec3(0.035, 0.032, 0.036), v), 0.86);
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	shade.material = mat
	add_child(shade)
	_back.pressed.connect(close)
	add_child(_back)
	_title = UiKit.label("", 28, UiKit.INK, "Bold")
	add_child(_title)
	for key in ["difficulty", "play_as", "theme", "time"]:
		var l := UiKit.label("", 13, UiKit.GOLD, "Bold")
		add_child(l)
		_sections[key] = l
	_level_row.add_theme_constant_override("separation", 10)
	add_child(_level_row)
	for id in LEVELS:
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.toggle_mode = false
		card.custom_minimum_size = Vector2(120, 78)
		card.pressed.connect(_set_level.bind(id))
		var name := UiKit.label("", 19, UiKit.INK, "Bold")
		name.name = "Name"
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		name.offset_top = 22
		name.offset_bottom = -36
		card.add_child(name)
		var dots := Control.new()
		dots.name = "Dots"
		dots.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dots.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var strength := LEVELS.find(id) + 1
		dots.draw.connect(func() -> void:
			var n := 4
			var w := 10.0
			var gap := 5.0
			var total := n * w + (n - 1) * gap
			var x0 := (dots.size.x - total) * 0.5
			var y := dots.size.y - 28.0
			for i in n:
				var on := i < strength
				dots.draw_rect(Rect2(x0 + i * (w + gap), y, w, 5), Color(UiKit.GOLD, 0.95) if on else Color(1, 1, 1, 0.16))
		)
		card.add_child(dots)
		_level_row.add_child(card)
		_level_cards[id] = card
	_level_hint = UiKit.label("", 14, UiKit.INK_MUTED)
	add_child(_level_hint)
	_color_row.add_theme_constant_override("separation", 22)
	add_child(_color_row)
	for id in COLORS:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		var token := Button.new()
		token.focus_mode = Control.FOCUS_NONE
		token.custom_minimum_size = Vector2(70, 70)
		var empty := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "focus"]:
			token.add_theme_stylebox_override(s, empty)
		token.pressed.connect(_set_color.bind(id))
		token.draw.connect(_draw_token.bind(token, id))
		box.add_child(token)
		var l := UiKit.label("", 13, UiKit.INK_MUTED, "Medium")
		l.name = "Label"
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		_color_row.add_child(box)
		_color_tokens[id] = token
	_theme_row.add_theme_constant_override("separation", 12)
	add_child(_theme_row)
	add_child(_time_pill)
	_time_pill.selected.connect(_set_time)
	_time_hint = UiKit.label("", 14, UiKit.INK_MUTED)
	add_child(_time_hint)
	start_button = UiKit.button("", true, 21)
	start_button.custom_minimum_size = Vector2(250, 60)
	start_button.pressed.connect(func() -> void:
		var c := color
		if c == "random":
			c = "white" if randi() % 2 == 0 else "black"
		start_requested.emit(level, c, time_control)
		close()
	)
	add_child(start_button)
	resized.connect(_layout)
	hide()


func set_safe_area(margins: Rect2) -> void:
	_safe = margins
	_layout()


func open(level_now: String, color_now: String, themes: Array, theme_now: String, theme_names: Dictionary, time_now := "off") -> void:
	_title.text = Strings.t("match_setup")
	_sections.difficulty.text = Strings.t("difficulty").to_upper()
	_sections.play_as.text = Strings.t("play_as").to_upper()
	_sections.theme.text = Strings.t("theme_title").to_upper()
	_sections.time.text = Strings.t("time").to_upper()
	var options := []
	for id in TIME_CONTROLS:
		# Persian digits need a little air around the plus (۵ + ۰ reads better than ۵+۰).
		var label := String(id) if not Strings.rtl() else Strings.digits(String(id)).replace("+", " + ")
		options.append([id, Strings.t("time_off") if id == "off" else label])
	_time_pill.set_options(options, time_now)
	start_button.text = Strings.t("start")
	for id in LEVELS:
		(_level_cards[id].get_node("Name") as Label).text = Strings.t(id)
	for id in COLORS:
		(_color_tokens[id].get_parent().get_node("Label") as Label).text = Strings.t(id)
	_build_themes(themes, theme_names)
	_set_level(level_now)
	_set_color(color_now)
	_mark_theme(theme_now)
	_set_time(time_now)
	show()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.18)
	_layout()


func close() -> void:
	if not visible:
		return
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, 0.14)
	tween.tween_callback(func() -> void:
		hide()
		closed.emit()
	)


func _build_themes(themes: Array, names: Dictionary) -> void:
	for child in _theme_row.get_children():
		child.queue_free()
	_theme_cards.clear()
	_theme_names.clear()
	for id in themes:
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 6)
		var card := Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.custom_minimum_size = Vector2(150, 100)
		card.pressed.connect(func() -> void:
			_mark_theme(id)
			theme_picked.emit(id)
		)
		var pic := TextureRect.new()
		pic.texture = UiKit.art("theme_" + String(id))
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		pic.offset_left = 3
		pic.offset_top = 3
		pic.offset_right = -3
		pic.offset_bottom = -3
		var m := ShaderMaterial.new()
		m.shader = ROUNDED
		m.set_shader_parameter("aspect", 1.5)
		m.set_shader_parameter("radius", 0.09)
		pic.material = m
		card.add_child(pic)
		box.add_child(card)
		var l := UiKit.label(String(names.get(id, id)), 13, UiKit.INK_MUTED, "Medium")
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
		_theme_row.add_child(box)
		_theme_cards[id] = card
		_theme_names[id] = l


func _set_level(id: String) -> void:
	level = id if id in LEVELS else "medium"
	for key in _level_cards:
		var on: bool = key == level
		var card: Button = _level_cards[key]
		var fill := Color(UiKit.GOLD, 0.16) if on else Color(1, 1, 1, 0.05)
		var edge := UiKit.GOLD if on else UiKit.GLASS_EDGE
		for s in ["normal", "hover", "pressed"]:
			var st := UiKit.panel(16, fill, edge, 0)
			st.set_border_width_all(2 if on else 1)
			card.add_theme_stylebox_override(s, st)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		(card.get_node("Name") as Label).add_theme_color_override("font_color", UiKit.INK if on else UiKit.INK_MUTED)
	_level_hint.text = Strings.t(level + "_hint")


func _set_time(id: String) -> void:
	time_control = id if id in TIME_CONTROLS else "off"
	_time_pill.set_value(time_control)
	if time_control == "off":
		_time_hint.text = Strings.t("time_off_hint")
	else:
		var parts := time_control.split("+")
		var minutes := int(parts[0])
		var inc := int(parts[1])
		var text := Strings.t("time_hint_inc") % [minutes, inc] if inc > 0 else Strings.t("time_hint") % minutes
		_time_hint.text = Strings.digits(text)


func _set_color(id: String) -> void:
	color = id if id in COLORS else "white"
	for key in _color_tokens:
		_color_tokens[key].queue_redraw()
		var l: Label = _color_tokens[key].get_parent().get_node("Label")
		l.add_theme_color_override("font_color", UiKit.INK if key == color else UiKit.INK_FAINT)


func _mark_theme(id: String) -> void:
	theme_id = id
	for key in _theme_cards:
		var on: bool = key == id
		var card: Button = _theme_cards[key]
		for s in ["normal", "hover", "pressed"]:
			var st := UiKit.panel(14, Color(0, 0, 0, 0.3), UiKit.GOLD if on else Color(1, 1, 1, 0.10), 0)
			st.set_border_width_all(3 if on else 1)
			card.add_theme_stylebox_override(s, st)
		card.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
		_theme_names[key].add_theme_color_override("font_color", UiKit.INK if on else UiKit.INK_FAINT)


func _draw_token(token: Button, id: String) -> void:
	var c := token.size * 0.5
	var r := minf(token.size.x, token.size.y) * 0.5 - 4.0
	var on := id == color
	if on:
		token.draw_circle(c, r + 4.0, UiKit.GOLD)
	token.draw_circle(c, r, Color(0.10, 0.09, 0.08))
	match id:
		"white":
			token.draw_circle(c, r - 2.0, Color(0.93, 0.90, 0.84))
		"black":
			token.draw_circle(c, r - 2.0, Color(0.13, 0.12, 0.11))
		"random":
			token.draw_circle(c, r - 2.0, Color(0.13, 0.12, 0.11))
			var pts := PackedVector2Array()
			for i in 33:
				var a := -PI * 0.5 + PI * float(i) / 32.0
				pts.append(c + Vector2(cos(a), sin(a)) * (r - 2.0))
			token.draw_colored_polygon(pts, Color(0.93, 0.90, 0.84))
	var ink := Color(0.22, 0.18, 0.13) if id == "white" else Color(0.92, 0.86, 0.76)
	if id == "random":
		ink = UiKit.GOLD
	UiKit.draw_icon(token, "crown", Rect2(c - Vector2(13, 13), Vector2(26, 26)), ink, 2.0)


func _layout() -> void:
	if size.x <= 0:
		return
	var l := 28.0 + _safe.position.x
	var t := 18.0 + _safe.position.y
	var r := size.x - 28.0 - _safe.size.x
	_back.position = Vector2(l, t)
	_title.position = Vector2(l + 66, t + 8)
	var w := r - l
	var left_w := w * 0.56
	var gap := 34.0
	var right_x := l + left_w + gap
	var right_w := r - right_x
	var y := maxf(t + 92.0, (size.y - 330.0) * 0.42)
	_sections.difficulty.position = Vector2(l, y)
	var card_w := (left_w - 3 * 10.0) / 4.0
	for id in _level_cards:
		_level_cards[id].custom_minimum_size = Vector2(card_w, 100)
	_level_row.position = Vector2(l, y + 24)
	_level_row.reset_size()
	_level_hint.position = Vector2(l, y + 24 + 100 + 10)
	_level_hint.size = Vector2(left_w, 22)
	var y2 := y + 24 + 100 + 64
	_sections.play_as.position = Vector2(l, y2)
	_color_row.position = Vector2(l, y2 + 24)
	_color_row.reset_size()
	_sections.theme.position = Vector2(right_x, y)
	var thumb_w := minf((right_w - 2 * 12.0) / 3.0, 170.0)
	for id in _theme_cards:
		_theme_cards[id].custom_minimum_size = Vector2(thumb_w, thumb_w / 1.5)
	_theme_row.position = Vector2(right_x, y + 24)
	_theme_row.reset_size()
	# Time sits under the themes, level with "Play as", as wide as the thumbnails.
	var y3 := y2
	var pill_w := clampf(_theme_row.get_combined_minimum_size().x, minf(right_w, 380.0), right_w)
	_sections.time.position = Vector2(right_x, y3)
	_time_pill.position = Vector2(right_x, y3 + 24)
	_time_pill.reset_size()
	_time_pill.size.x = pill_w
	_time_hint.position = Vector2(right_x, y3 + 24 + _time_pill.size.y + 10)
	_time_hint.size = Vector2(pill_w, 22)
	start_button.reset_size()
	start_button.size.x = maxf(start_button.size.x, minf(right_w, 300.0))
	start_button.position = Vector2(r - start_button.size.x, size.y - start_button.size.y - 22.0 - _safe.size.y)
