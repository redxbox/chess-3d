extends Control
## The end-of-game card: a soft vignette over the board, a small line saying
## how the game ended, the result in the title face, a gold rule that draws
## itself, and three ways on. Tapping outside the card hides it so the final
## position can be studied; the game menu still has every action.

signal chosen(id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")
const Strings = preload("res://src/ui/strings.gd")
const MainMenu = preload("res://src/ui/main_menu.gd")

var _shade := ColorRect.new()
var _card := VBoxContainer.new()
var _kicker: Label
var _title: Label
var _rule := ColorRect.new()
var _meta: Label
var _row := HBoxContainer.new()
var _buttons := {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shader := Shader.new()
	shader.code = """shader_type canvas_item;
uniform float strength = 0.0;
uniform vec3 tint = vec3(0.0);
void fragment() {
	vec2 d = (UV - 0.5) * vec2(1.6, 1.0);
	float v = smoothstep(0.15, 0.85, length(d));
	COLOR = vec4(tint, strength * (0.55 + 0.4 * v));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_shade.material = mat
	add_child(_shade)
	_card.alignment = BoxContainer.ALIGNMENT_CENTER
	_card.add_theme_constant_override("separation", 10)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_card)
	_kicker = UiKit.label("", 15, Color(0.86, 0.76, 0.55), "Medium")
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_kicker)
	_title = UiKit.label("", 64, Color(0.97, 0.93, 0.85))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_title.add_theme_constant_override("shadow_offset_y", 3)
	_title.add_theme_constant_override("shadow_outline_size", 8)
	_card.add_child(_title)
	var rule_box := CenterContainer.new()
	rule_box.custom_minimum_size = Vector2(0, 6)
	rule_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rule.color = UiKit.GOLD
	_rule.custom_minimum_size = Vector2(0, 1.5)
	_rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_box.add_child(_rule)
	_card.add_child(rule_box)
	_meta = UiKit.label("", 14, UiKit.INK_MUTED)
	_meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card.add_child(_meta)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 14)
	_card.add_child(gap)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_row.add_theme_constant_override("separation", 12)
	_card.add_child(_row)
	for spec in [["new_game", true], ["review", false], ["main_menu", false]]:
		var b := UiKit.button("", spec[1], 17)
		b.custom_minimum_size = Vector2(170, 52)
		b.pressed.connect(func() -> void:
			hide_card()
			chosen.emit(spec[0]))
		_row.add_child(b)
		_buttons[spec[0]] = b
	visible = false
	resized.connect(_layout)


func _gui_input(event: InputEvent) -> void:
	var tap: bool = (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed)
	if tap and visible:
		var r := Rect2(_card.position, _card.size).grow(20)
		if not r.has_point(event.position):
			hide_card()
			accept_event()


func show_card(outcome: String, title: String, how: String, plies: int) -> void:
	var rtl := Strings.rtl()
	_title.text = title if rtl else title.to_upper()
	_title.add_theme_font_override("font", UiKit.font("Bold") if rtl else MainMenu.title_font())
	_kicker.text = how
	_meta.text = Strings.t("res_moves") % int(ceil(plies / 2.0))
	_buttons.new_game.text = Strings.t("new_game")
	_buttons.review.text = Strings.t("res_review")
	_buttons.main_menu.text = Strings.t("main_menu")
	var tint := Color(0.03, 0.025, 0.02) if outcome == "win" else (Color(0.015, 0.02, 0.03) if outcome == "loss" else Color(0.02, 0.02, 0.02))
	(_shade.material as ShaderMaterial).set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	_title.add_theme_color_override("font_color", Color(0.98, 0.88, 0.62) if outcome == "win" else Color(0.92, 0.90, 0.86))
	visible = true
	_layout()
	_card.modulate.a = 0.0
	_card.scale = Vector2.ONE * 0.96
	_card.pivot_offset = _card.size * 0.5
	_rule.custom_minimum_size.x = 0.0
	var t := create_tween().set_parallel(true)
	t.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	t.tween_method(func(v: float) -> void: (_shade.material as ShaderMaterial).set_shader_parameter("strength", v), 0.0, 1.0, 0.6)
	t.tween_property(_card, "modulate:a", 1.0, 0.55).set_delay(0.1)
	t.tween_property(_card, "scale", Vector2.ONE, 0.7).set_delay(0.1)
	t.tween_property(_rule, "custom_minimum_size:x", 140.0, 0.8).set_delay(0.35)


func hide_card() -> void:
	if not visible:
		return
	var t := create_tween()
	t.tween_property(self, "modulate:a", 0.0, 0.2)
	t.tween_callback(func() -> void:
		visible = false
		modulate.a = 1.0)


func _layout() -> void:
	_card.reset_size()
	_card.size.x = minf(size.x - 40.0, 600.0)
	_card.position = (size - _card.size) * 0.5
