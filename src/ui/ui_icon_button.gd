extends Control
## A round glass button with a vector icon and an optional caption under it.
## Presses scale the button down a touch, the way a physical key gives.

signal pressed

const UiKit = preload("res://src/ui/ui_kit.gd")

var icon := "menu"
var caption := ""
var accent := false
var diameter := 58.0
var _down := false
var _press_scale := 1.0
var _badge := false


static func make(icon_name: String, caption_text := "", size := 58.0, gold := false) -> Control:
	var b = load("res://src/ui/ui_icon_button.gd").new()
	b.icon = icon_name
	b.caption = caption_text
	b.diameter = size
	b.accent = gold
	return b


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(maxf(diameter, 72.0 if caption != "" else diameter), diameter + (24.0 if caption != "" else 0.0))
	pivot_offset = custom_minimum_size * 0.5


func set_badge(on: bool) -> void:
	_badge = on
	queue_redraw()


func set_caption(text: String) -> void:
	caption = text
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var touch_down: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	var touch_up: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	if touch_down:
		_down = true
		_animate(0.90)
		accept_event()
	elif touch_up and _down:
		_down = false
		_animate(1.0)
		accept_event()
		if Rect2(Vector2.ZERO, size).has_point(event.position):
			pressed.emit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _down:
		_down = false
		_animate(1.0)


func _animate(target: float) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "scale", Vector2.ONE * target, 0.14)


func _draw() -> void:
	var center := Vector2(size.x * 0.5, diameter * 0.5)
	var r := diameter * 0.5
	draw_circle(center + Vector2(0, 3), r, Color(0, 0, 0, 0.30))
	var fill := UiKit.GOLD if accent else UiKit.GLASS
	draw_circle(center, r, fill)
	draw_arc(center, r - 0.5, 0, TAU, 48, Color(1, 0.93, 0.8, 0.22) if not accent else Color(1, 1, 1, 0.35), 1.2, true)
	# A soft highlight across the top half reads as a glass dome.
	draw_arc(center, r - 4.0, PI * 1.15, PI * 1.85, 24, Color(1, 1, 1, 0.10), 3.0, true)
	var ink := Color(0.14, 0.10, 0.05) if accent else UiKit.INK
	var icon_size := diameter * 0.46
	UiKit.draw_icon(self, icon, Rect2(center - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), ink, 2.1)
	if _badge:
		draw_circle(center + Vector2(r * 0.68, -r * 0.68), 6.0, UiKit.GOOD)
	if caption != "":
		var f := UiKit.font("Medium")
		var fs := 14
		var w := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2((size.x - w) * 0.5, diameter + 19), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.INK_MUTED)
