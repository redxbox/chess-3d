extends Control
## An iOS-style switch. The knob slides; the track fills gold when on.

signal toggled(on: bool)

const UiKit = preload("res://src/ui/ui_kit.gd")

var on := false
var _t := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(62, 36)
	mouse_filter = Control.MOUSE_FILTER_STOP
	process_mode = Node.PROCESS_MODE_ALWAYS
	_t = 1.0 if on else 0.0


func set_on(value: bool, animate := false) -> void:
	on = value
	if not animate:
		_t = 1.0 if on else 0.0
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	var released: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	if released:
		on = not on
		accept_event()
		toggled.emit(on)


func _process(delta: float) -> void:
	var target := 1.0 if on else 0.0
	if absf(_t - target) > 0.001:
		_t = move_toward(_t, target, delta * 7.0)
		queue_redraw()


func _draw() -> void:
	var h := 32.0
	var w := 58.0
	var y := (size.y - h) * 0.5
	var x := size.x - w
	var track := StyleBoxFlat.new()
	track.bg_color = Color(1, 1, 1, 0.14).lerp(UiKit.GOLD, _t)
	track.set_corner_radius_all(16)
	track.corner_detail = 10
	track.anti_aliasing = true
	draw_style_box(track, Rect2(x, y, w, h))
	var knob := Vector2(x + 16.0 + (w - 32.0) * _t, y + h * 0.5)
	draw_circle(knob + Vector2(0, 1.5), 13.0, Color(0, 0, 0, 0.25))
	draw_circle(knob, 13.0, Color(0.98, 0.97, 0.95))
