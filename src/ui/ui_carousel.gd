extends Control
## A fanned card carousel: the focused card sits large in the middle and its
## neighbours tilt away behind it. Swipe left or right to move through the
## cards, tap a side card to bring it forward, tap the middle card to choose it.

signal changed(index: int, id: String)
signal activated(id: String)

const UiKit = preload("res://src/ui/ui_kit.gd")
const ROUNDED := preload("res://src/ui/rounded_image.gdshader")

var card_size := Vector2(380, 264)
var spacing := 250.0
## How strongly side cards tilt and shrink (1 = full fan).
var fan := 1.0
var items: Array = []
var index := 0
var _current := 0.0
var _cards: Array[Control] = []
var _press_pos := Vector2.ZERO
var _press_current := 0.0
var _press_time := 0
var _pressing := false
var _dragged := false
var _last_x := 0.0
var _velocity := 0.0
var _last_t := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	resized.connect(_layout)


## items: Array of {id, title, subtitle, texture, badge}
func set_items(new_items: Array, focus := 0) -> void:
	items = new_items
	for c in _cards:
		c.queue_free()
	_cards.clear()
	for item in items:
		_cards.append(_make_card(item))
	index = clampi(focus, 0, maxi(0, items.size() - 1))
	_current = float(index)
	_layout()
	changed.emit(index, current_id())


func current_id() -> String:
	return String(items[index].id) if index < items.size() else ""


func focus_id(id: String, animate := true) -> void:
	for i in items.size():
		if String(items[i].id) == id:
			go_to(i, animate)
			return


func go_to(i: int, animate := true) -> void:
	i = clampi(i, 0, items.size() - 1)
	var was := index
	index = i
	if not animate:
		_current = float(i)
	if was != i:
		changed.emit(index, current_id())


## Resizes every card to card_size and lays the fan out again.
func refit() -> void:
	for c in _cards:
		c.size = card_size
		c.pivot_offset = card_size * 0.5
		var badge: Control = c.get_node("Badge")
		badge.position = Vector2(card_size.x - 52, 14)
	_layout()


func set_badge(id: String, on: bool) -> void:
	for i in items.size():
		var card := _cards[i]
		var badge: Control = card.get_node("Badge")
		badge.visible = on and String(items[i].id) == id


func _make_card(item: Dictionary) -> Control:
	var card := Control.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.size = card_size
	card.pivot_offset = card_size * 0.5
	var shadow := Panel.new()
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow_style := StyleBoxFlat.new()
	shadow_style.bg_color = Color(0.08, 0.07, 0.06)
	shadow_style.set_corner_radius_all(24)
	shadow_style.shadow_color = Color(0, 0, 0, 0.5)
	shadow_style.shadow_size = 26
	shadow_style.shadow_offset = Vector2(0, 12)
	shadow.add_theme_stylebox_override("panel", shadow_style)
	shadow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(shadow)
	var image := TextureRect.new()
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.texture = item.get("texture")
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_SCALE
	image.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = ROUNDED
	mat.set_shader_parameter("aspect", card_size.x / card_size.y)
	mat.set_shader_parameter("radius", 24.0 / card_size.y)
	image.material = mat
	card.add_child(image)
	var edge := Panel.new()
	edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var edge_style := StyleBoxFlat.new()
	edge_style.draw_center = false
	edge_style.border_color = Color(1, 0.94, 0.82, 0.22)
	edge_style.set_border_width_all(1)
	edge_style.set_corner_radius_all(24)
	edge_style.corner_detail = 10
	edge.add_theme_stylebox_override("panel", edge_style)
	edge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	card.add_child(edge)
	var badge := Control.new()
	badge.name = "Badge"
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.position = Vector2(card_size.x - 52, 14)
	badge.size = Vector2(38, 38)
	badge.draw.connect(func() -> void:
		badge.draw_circle(Vector2(19, 19), 18, UiKit.GOLD)
		badge.draw_polyline(PackedVector2Array([Vector2(11, 19.5), Vector2(17, 25.5), Vector2(28, 13)]), Color(0.14, 0.10, 0.05), 3.2, true)
	)
	badge.visible = bool(item.get("badge", false))
	card.add_child(badge)
	add_child(card)
	return card


func _process(delta: float) -> void:
	if not _pressing:
		var target := float(index)
		if absf(_current - target) > 0.0005:
			_current = lerpf(_current, target, 1.0 - exp(-delta * 11.0))
			_layout()
		elif _current != target:
			_current = target
			_layout()


func _layout() -> void:
	var center := Vector2(size.x * 0.5, size.y * 0.5)
	for i in _cards.size():
		var card := _cards[i]
		var off := float(i) - _current
		var a := absf(off)
		var reach := a if a < 1.0 else 1.0 + (a - 1.0) * 0.45
		var x := center.x + signf(off) * reach * spacing
		var s := lerpf(1.0, 1.0 - 0.20 * fan, minf(a, 1.0)) - 0.08 * fan * maxf(a - 1.0, 0.0)
		card.scale = Vector2.ONE * maxf(s, 0.5)
		card.rotation = clampf(off, -1.6, 1.6) * deg_to_rad(6.5) * fan
		card.position = Vector2(x, center.y + a * 14.0) - card_size * 0.5
		card.z_index = 100 - int(a * 10.0)
		card.modulate = Color(1, 1, 1, clampf(2.7 - a, 0.0, 1.0)) * Color(1, 1, 1, 1).lerp(Color(0.62, 0.60, 0.58, 1), minf(a, 1.0))
		card.visible = a < 2.8


func _gui_input(event: InputEvent) -> void:
	var down: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed)
	var up: bool = (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed)
	var motion: bool = event is InputEventMouseMotion
	if down:
		_pressing = true
		_dragged = false
		_press_pos = event.position
		_press_current = _current
		_press_time = Time.get_ticks_msec()
		_last_x = event.position.x
		_last_t = _press_time
		_velocity = 0.0
		accept_event()
	elif motion and _pressing:
		var dx: float = event.position.x - _press_pos.x
		if absf(dx) > 8.0:
			_dragged = true
		var now := Time.get_ticks_msec()
		var dt := maxf(1.0, float(now - _last_t))
		_velocity = lerpf(_velocity, (event.position.x - _last_x) / dt, 0.5)
		_last_x = event.position.x
		_last_t = now
		_current = clampf(_press_current - dx / spacing, -0.35, items.size() - 0.65)
		_layout()
		accept_event()
	elif up and _pressing:
		_pressing = false
		accept_event()
		if not _dragged:
			_on_tap(event.position)
			return
		# One swipe moves one card: past a quarter of a card, or a quick flick,
		# goes to the neighbour; anything less springs back.
		var start := int(round(_press_current))
		var moved := _current - _press_current
		var step := 0
		if absf(moved) > 0.25:
			step = int(signf(moved))
		elif absf(_velocity) > 0.45:
			step = -int(signf(_velocity))
		go_to(start + step)
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_DOWN or event.button_index == MOUSE_BUTTON_WHEEL_RIGHT:
			go_to(index + 1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_LEFT:
			go_to(index - 1)


func _on_tap(pos: Vector2) -> void:
	# The front-most card under the finger wins.
	var best := -1
	var best_z := -9999
	for i in _cards.size():
		var card := _cards[i]
		if not card.visible:
			continue
		var local := card.get_transform().affine_inverse() * pos
		if Rect2(Vector2.ZERO, card_size).has_point(local) and card.z_index > best_z:
			best = i
			best_z = card.z_index
	if best == -1:
		return
	if best == index:
		var card := _cards[best]
		var tween := create_tween()
		tween.tween_property(card, "scale", card.scale * 0.95, 0.07)
		tween.tween_property(card, "scale", card.scale, 0.10)
		activated.emit(current_id())
	else:
		go_to(best)


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event.pressed:
		return
	if event.is_action("ui_left"):
		go_to(index - 1)
	elif event.is_action("ui_right"):
		go_to(index + 1)
	elif event.is_action("ui_accept"):
		activated.emit(current_id())
