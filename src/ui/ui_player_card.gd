extends Control
## One player's plate: a round avatar in the colour they play, their name, the
## material they are up and their clock. The side to move glows gold.

const UiKit = preload("res://src/ui/ui_kit.gd")

var player_name := "Player"
var plays_white := true
var clock_text := "10:00"
var show_clock := true
var advantage := 0
var active := false
var thinking := false
var low_time := false
var mirrored := false
var _pulse := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(270, 74)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS


func set_state(name_text: String, white: bool, clock: String, clock_on: bool, material_lead: int, to_move: bool, is_thinking: bool, time_low: bool) -> void:
	var changed := name_text != player_name or white != plays_white or clock != clock_text or clock_on != show_clock \
		or material_lead != advantage or to_move != active or is_thinking != thinking or time_low != low_time
	player_name = name_text
	plays_white = white
	clock_text = clock
	show_clock = clock_on
	advantage = material_lead
	active = to_move
	thinking = is_thinking
	low_time = time_low
	if changed:
		queue_redraw()


func _process(delta: float) -> void:
	if active or thinking:
		_pulse = fmod(_pulse + delta * 1.6, TAU)
		queue_redraw()


func _draw() -> void:
	var rect := Rect2(Vector2.ZERO, size)
	var style := UiKit.panel(20, UiKit.GLASS, UiKit.GLASS_EDGE, 14)
	if active:
		var glow := 0.55 + 0.25 * sin(_pulse)
		style.border_color = Color(UiKit.GOLD, glow)
		style.set_border_width_all(2)
	draw_style_box(style, rect)
	var avatar_x := size.x - 40.0 if mirrored else 40.0
	var avatar := Vector2(avatar_x, size.y * 0.5)
	draw_circle(avatar, 25, Color(0.94, 0.90, 0.82) if plays_white else Color(0.16, 0.14, 0.13))
	draw_arc(avatar, 25, 0, TAU, 40, UiKit.GOLD if active else Color(1, 1, 1, 0.25), 2.0, true)
	UiKit.draw_icon(self, "crown", Rect2(avatar - Vector2(13, 14), Vector2(26, 26)), Color(0.20, 0.16, 0.12) if plays_white else Color(0.92, 0.86, 0.76), 2.0)
	var f_bold := UiKit.font("Bold")
	var f_med := UiKit.font("Medium")
	var text_x := 78.0
	var align := HORIZONTAL_ALIGNMENT_LEFT
	var text_w := size.x - 92.0
	if mirrored:
		text_x = 14.0
		align = HORIZONTAL_ALIGNMENT_RIGHT
	draw_string(f_bold, Vector2(text_x, 30), player_name, align, text_w, 18, UiKit.INK)
	var sub := ""
	if thinking:
		var dots := int(_pulse / TAU * 4.0) % 4
		sub = "•".repeat(dots + 1)
	elif advantage > 0:
		sub = "+%d" % advantage
	if sub != "":
		draw_string(f_med, Vector2(text_x, 56), sub, align, text_w * 0.5 if not mirrored else text_w, 16, UiKit.GOLD if thinking else UiKit.INK_MUTED)
	if show_clock:
		var clock_col := UiKit.DANGER if low_time else (UiKit.INK if active else UiKit.INK_MUTED)
		var cw := f_bold.get_string_size(clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		var cx := (text_x if mirrored else size.x - 16.0 - cw)
		draw_string(f_bold, Vector2(cx, 58), clock_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, clock_col)
