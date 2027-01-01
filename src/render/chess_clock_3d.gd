extends Node3D
## A tournament chess clock that stands on the table beside the board: a dark
## walnut case with a slanted black face, two digital displays and a brass
## button above each. The side to move has its display lit and its button up;
## when a move is made the mover's button is pressed down and the other one
## rises, the way the lever of a real clock works.
##
## Built from a handful of meshes (about a dozen draw calls, no lights) so it
## costs next to nothing on a phone. Local axes: the faces look along +Z, the
## case is long along X. Units match the board (one square is 1.0).

const UiKit = preload("res://src/ui/ui_kit.gd")
const TitanSet = preload("res://src/render/titan_set.gd")

const WIDTH := 2.5
const HEIGHT := 0.86
const DEPTH := 0.74
## How far the face leans back from upright, in degrees.
const FACE_LEAN := 16.0
const BUTTON_UP := 0.13
const BUTTON_DOWN := 0.045

var _labels: Array[Label3D] = []
var _windows: Array[MeshInstance3D] = []
var _window_materials: Array[StandardMaterial3D] = []
var _buttons: Array[Node3D] = []
var _dots: Array[MeshInstance3D] = []
var _texts := ["", ""]
## Which display (0 = left, 1 = right, as seen from the front) is White's.
var _white_index := 0
## The side whose clock is running: 0 White, 1 Black, -1 stopped.
var _running := -2
var _low := [false, false]
var _button_tweens: Array[Tween] = []

const TEXT_ON := Color(1.0, 0.86, 0.58)
const TEXT_OFF := Color(0.62, 0.58, 0.52)
const TEXT_LOW := Color(1.0, 0.36, 0.28)


func _ready() -> void:
	_build()


func _build() -> void:
	var wood := StandardMaterial3D.new()
	var tex := TitanSet.wood_texture("walnut")
	if tex:
		wood.albedo_texture = tex
		wood.uv1_scale = Vector3(1.6, 1.0, 1.0)
	wood.albedo_color = Color(0.34, 0.22, 0.15)
	wood.roughness = 0.55
	wood.metallic_specular = 0.3
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.045, 0.043, 0.045)
	black.roughness = 0.30
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.74, 0.55, 0.27)
	brass.metallic = 0.9
	brass.roughness = 0.42

	# The case: a box whose front is cut back by the leaning face plate.
	var body := MeshInstance3D.new()
	body.name = "Case"
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(WIDTH, HEIGHT, DEPTH)
	body.mesh = body_mesh
	body.material_override = wood
	body.position = Vector3(0, HEIGHT * 0.5, 0)
	_own(body)

	# The face plate leans back; displays and dots sit on it.
	var face := Node3D.new()
	face.name = "Face"
	face.position = Vector3(0, HEIGHT * 0.47, DEPTH * 0.5 + 0.012)
	face.rotation_degrees.x = -FACE_LEAN
	add_child(face)
	var plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(WIDTH - 0.12, HEIGHT - 0.14, 0.05)
	plate.mesh = plate_mesh
	plate.material_override = black
	_own(plate, face)

	# Brass edging along the front and back of the top, where the buttons stand.
	for z in [DEPTH * 0.5, -DEPTH * 0.5]:
		var trim := MeshInstance3D.new()
		var trim_mesh := BoxMesh.new()
		trim_mesh.size = Vector3(WIDTH + 0.02, 0.03, 0.03)
		trim.mesh = trim_mesh
		trim.material_override = brass
		trim.position = Vector3(0, HEIGHT + 0.005, z)
		trim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_own(trim)

	var font := UiKit.font("Bold")
	for i in 2:
		var x := (-1.0 if i == 0 else 1.0) * WIDTH * 0.245
		var window := MeshInstance3D.new()
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(WIDTH * 0.44, 0.40, 0.02)
		window.mesh = window_mesh
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.03, 0.035, 0.035)
		glass.roughness = 0.12
		glass.metallic_specular = 0.8
		glass.emission_enabled = true
		glass.emission = Color(0.30, 0.19, 0.06)
		glass.emission_energy_multiplier = 0.0
		window.material_override = glass
		window.position = Vector3(x, 0.07, 0.03)
		_own(window, face)
		_windows.append(window)
		_window_materials.append(glass)

		var label := Label3D.new()
		label.font = font
		label.font_size = 112
		label.pixel_size = 0.0027
		label.text = "00:00"
		label.shaded = false
		label.double_sided = false
		label.outline_size = 0
		label.modulate = TEXT_OFF
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.position = Vector3(x, 0.075, 0.045)
		label.layers = TitanSet.LAYER_BOARD
		label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.add_child(label)
		_labels.append(label)

		# A small disc under each display says whose time it is.
		var dot := MeshInstance3D.new()
		var dot_mesh := CylinderMesh.new()
		dot_mesh.top_radius = 0.055
		dot_mesh.bottom_radius = 0.055
		dot_mesh.height = 0.02
		dot_mesh.radial_segments = 20
		dot_mesh.rings = 1
		dot.mesh = dot_mesh
		dot.rotation_degrees.x = 90.0
		dot.position = Vector3(x, -0.235, 0.03)
		_own(dot, face)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_dots.append(dot)

		# The button: a black stem with a brass cap, above its own display.
		var button := Node3D.new()
		button.position = Vector3(x, HEIGHT + 0.035, -0.02)
		add_child(button)
		var stem := MeshInstance3D.new()
		var stem_mesh := CylinderMesh.new()
		stem_mesh.top_radius = 0.17
		stem_mesh.bottom_radius = 0.19
		stem_mesh.height = 0.2
		stem_mesh.radial_segments = 24
		stem_mesh.rings = 1
		stem.mesh = stem_mesh
		stem.material_override = black
		stem.position.y = 0.0
		_own(stem, button)
		var cap := MeshInstance3D.new()
		var cap_mesh := CylinderMesh.new()
		cap_mesh.top_radius = 0.19
		cap_mesh.bottom_radius = 0.19
		cap_mesh.height = 0.04
		cap_mesh.radial_segments = 24
		cap_mesh.rings = 1
		cap.mesh = cap_mesh
		cap.material_override = brass
		cap.position.y = 0.11
		_own(cap, button)
		_buttons.append(button)
	_apply_sides()
	_set_running(-1, false)


func _own(mesh: MeshInstance3D, parent: Node = self) -> void:
	mesh.layers = TitanSet.LAYER_BOARD
	parent.add_child(mesh)


## Which display belongs to White: 0 puts White's time on the left.
func set_white_index(index: int) -> void:
	if index == _white_index:
		return
	_white_index = index
	_apply_sides()
	var run := _running
	_running = -2
	_set_running(run, false)


func _apply_sides() -> void:
	for i in _dots.size():
		var white := i == _white_index
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.92, 0.89, 0.82) if white else Color(0.10, 0.10, 0.11)
		m.roughness = 0.35
		if not white:
			m.metallic_specular = 0.8
		_dots[i].material_override = m


## Updates both displays. `turn` is 0 when White is to move, 1 for Black, and
## -1 when no clock runs (game over). Cheap to call every frame: text is only
## touched when a display actually changes.
func show_times(white_text: String, black_text: String, turn: int, white_low: bool, black_low: bool) -> void:
	var texts := [white_text, black_text]
	var lows := [white_low, black_low]
	var restyle := false
	for side in 2:
		var index := _white_index if side == 0 else 1 - _white_index
		if _texts[index] != texts[side]:
			_texts[index] = texts[side]
			_labels[index].text = texts[side]
		if _low[side] != lows[side]:
			_low[side] = lows[side]
			restyle = true
	if turn != _running:
		_set_running(turn, _running >= -1 and is_inside_tree() and visible)
	elif restyle:
		_style_displays()


func _set_running(turn: int, animate: bool) -> void:
	_running = turn
	_style_displays()
	# The side to move has its button up; the other side's is pressed down.
	var targets := [BUTTON_DOWN, BUTTON_DOWN]
	if turn >= 0:
		var index := _white_index if turn == 0 else 1 - _white_index
		targets[index] = BUTTON_UP
	else:
		targets = [(BUTTON_UP + BUTTON_DOWN) * 0.5, (BUTTON_UP + BUTTON_DOWN) * 0.5]
	for t in _button_tweens:
		if t and t.is_valid():
			t.kill()
	_button_tweens.clear()
	if not animate:
		for i in 2:
			_buttons[i].position.y = HEIGHT + targets[i]
		return
	# The pressed button goes down with a small overshoot, the other pops up.
	for i in 2:
		var y: float = HEIGHT + targets[i]
		var t := create_tween()
		if y < _buttons[i].position.y:
			t.tween_property(_buttons[i], "position:y", y - 0.02, 0.07).set_ease(Tween.EASE_IN)
			t.tween_property(_buttons[i], "position:y", y, 0.09).set_ease(Tween.EASE_OUT)
		else:
			t.tween_interval(0.05)
			t.tween_property(_buttons[i], "position:y", y, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_button_tweens.append(t)


func _style_displays() -> void:
	for index in 2:
		var side := 0 if index == _white_index else 1
		var active := _running == side
		var color := TEXT_ON if active else TEXT_OFF
		if _low[side]:
			color = TEXT_LOW
		_labels[index].modulate = color
		_window_materials[index].emission_energy_multiplier = 0.55 if active else 0.0
