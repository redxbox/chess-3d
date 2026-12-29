extends Node
## Mirror of the pieces in the polished board. A second camera, mirrored through
## the board's top plane, renders only the pieces into a small viewport; the
## board shader projects each fragment into that image. The camera follows the
## main camera every frame, so orbiting and zooming stay in step.

var source_camera: Camera3D
var board_material: ShaderMaterial
var plane_height := 0.07
var resolution_scale := 0.5

var _viewport: SubViewport
var _mirror: Camera3D


func setup(camera: Camera3D, material: ShaderMaterial, height: float, scale := 0.5) -> void:
	source_camera = camera
	board_material = material
	plane_height = height
	resolution_scale = scale
	_viewport = SubViewport.new()
	_viewport.name = "ReflectionViewport"
	_viewport.transparent_bg = true
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	add_child(_viewport)
	_mirror = Camera3D.new()
	_mirror.name = "MirrorCamera"
	# Layer 1 only: the pieces. The board, frame, highlights and contact shadows
	# live on layer 2 and would otherwise block the view from under the board.
	_mirror.cull_mask = 1
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.36, 0.40)
	environment.ambient_light_energy = 0.6
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_mirror.environment = environment
	_viewport.add_child(_mirror)
	_mirror.current = true
	board_material.set_shader_parameter("reflection_tex", _viewport.get_texture())
	board_material.set_shader_parameter("reflection_enabled", 1.0)
	board_material.set_shader_parameter("board_top", plane_height)
	_resize()
	get_viewport().size_changed.connect(_resize)


func set_enabled(enabled: bool) -> void:
	if not is_instance_valid(_viewport):
		return
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if enabled else SubViewport.UPDATE_DISABLED
	board_material.set_shader_parameter("reflection_enabled", 1.0 if enabled else 0.0)


func _resize() -> void:
	var size := get_viewport().get_visible_rect().size * resolution_scale
	_viewport.size = Vector2i(maxi(64, int(size.x)), maxi(64, int(size.y)))


func _process(_delta: float) -> void:
	if not is_instance_valid(source_camera) or not is_instance_valid(_mirror):
		return
	var t := source_camera.global_transform
	var pos := t.origin
	var mirrored := Vector3(pos.x, 2.0 * plane_height - pos.y, pos.z)
	var forward := -t.basis.z
	var up := t.basis.y
	var m_forward := Vector3(forward.x, -forward.y, forward.z)
	var m_up := Vector3(up.x, -up.y, up.z)
	_mirror.fov = source_camera.fov
	_mirror.near = 0.05
	_mirror.far = source_camera.far
	_mirror.keep_aspect = source_camera.keep_aspect
	_mirror.global_transform = Transform3D(Basis.IDENTITY, mirrored).looking_at(mirrored + m_forward, m_up)
	var projection := _mirror.get_camera_projection()
	var view := Projection(_mirror.global_transform.affine_inverse())
	board_material.set_shader_parameter("reflection_matrix", projection * view)
