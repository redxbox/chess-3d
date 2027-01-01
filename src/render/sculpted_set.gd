extends RefCounted
## The sculpted piece set: Poly Haven's CC0 "Chess Set" by Rico Cilliers
## (https://polyhaven.com/a/chess_set), converted by tools/import_polyhaven_set.gd
## into one mesh per kind (one square = 1.0 unit, base on y = 0). Every theme
## re-colours the same sculpt with the scanned paint kept as a detail layer.

const TitanSet = preload("res://src/render/titan_set.gd")
const PIECE_SHADER := preload("res://src/render/piece.gdshader")
const DIR := "res://assets/pieces/"
## The sculpt is a tournament set, taller than a board square is wide; this
## brings the king to about 1.45 squares, which reads well from the camera.
const SCALE := 0.90
## Where the gilded crown starts on each kind, in sculpt units (before SCALE).
## Gold collars for the pawn (under the head) and the knight (atop the base).
const ACCENT_BAND := {"pawn": Vector2(0.535, 0.615), "knight": Vector2(0.205, 0.255)}
const ACCENT_HEIGHT := {"king": 1.335, "queen": 1.33, "bishop": 1.36, "rook": 0.955, "knight": 99.0, "pawn": 99.0}

static var _meshes := {}
static var _textures := {}
static var _means := {}
static var _materials := {}


static func piece_mesh(kind: String) -> Mesh:
	if not _meshes.has(kind):
		_meshes[kind] = load(DIR + kind + ".res")
	return _meshes[kind]


## Decodes one of the shipped JPEGs once. The detail map is grey (the shader
## only reads its brightness) and the AO map is the occlusion channel alone.
static func _texture(name: String) -> Texture2D:
	if _textures.has(name):
		return _textures[name]
	var bytes := FileAccess.get_file_as_bytes(DIR + name + ".jpgdata")
	var image := Image.new()
	if bytes.is_empty() or image.load_jpg_from_buffer(bytes) != OK:
		push_warning("SculptedSet: missing texture " + name)
		return null
	if image.get_format() != Image.FORMAT_RGB8:
		image.convert(Image.FORMAT_RGB8)
	var small := image.duplicate() as Image
	small.resize(1, 1, Image.INTERPOLATE_BILINEAR)
	var c := small.get_pixel(0, 0)
	_means[name] = maxf(0.05, (c.r + c.g + c.b) / 3.0)
	image.generate_mipmaps()
	var texture := ImageTexture.create_from_image(image)
	_textures[name] = texture
	return texture


static func piece_material(theme: String, white: bool, kind: String, high_detail := true) -> ShaderMaterial:
	var key := "%s/%s/%s/%s" % [theme, white, kind, high_detail]
	if _materials.has(key):
		return _materials[key]
	var set_look: Dictionary = TitanSet.PIECE_LOOKS.get(theme, TitanSet.PIECE_LOOKS["boxwood"])
	var look: Dictionary = set_look["light" if white else "dark"]
	var material := ShaderMaterial.new()
	material.shader = PIECE_SHADER
	material.set_shader_parameter("body_color", look.body)
	material.set_shader_parameter("deep_color", look.deep)
	material.set_shader_parameter("roughness_value", look.rough)
	material.set_shader_parameter("reflection_strength", look.refl)
	material.set_shader_parameter("translucency", look.trans)
	material.set_shader_parameter("glow_color", look.glow)
	material.set_shader_parameter("grain_amount", look.grain)
	material.set_shader_parameter("metal", look.metal)
	material.set_shader_parameter("edge_darken", look.edge)
	material.set_shader_parameter("rim_amount", look.get("rim", 0.0))
	material.set_shader_parameter("rim_color", look.get("rim_color", Color(1.0, 0.92, 0.80)))
	var side := "white" if white else "black"
	var diffuse := side + "_detail"
	var detail := _texture(diffuse)
	if detail:
		material.set_shader_parameter("use_maps", true)
		material.set_shader_parameter("detail_map", detail)
		material.set_shader_parameter("detail_mean", _means.get(diffuse, 0.8))
		material.set_shader_parameter("normal_tex", _texture(side + "_normal"))
		material.set_shader_parameter("arm_tex", _texture(side + "_ao"))
		# Glass and polished stone keep less of the painted wear.
		material.set_shader_parameter("detail_strength", look.get("detail", 0.25 if look.trans > 0.5 else 0.55))
	if look.has("pattern"):
		material.set_shader_parameter("use_pattern", true)
		material.set_shader_parameter("pattern_tex", TitanSet.wood_texture(look.pattern))
		material.set_shader_parameter("pattern_mix", look.pattern_mix)
		material.set_shader_parameter("pattern_gain", look.pattern_gain)
	material.set_shader_parameter("accent_height", 99.0 if set_look.get("no_accent", false) else ACCENT_HEIGHT.get(kind, 99.0))
	material.set_shader_parameter("accent_color", set_look.accent.body)
	var band: Vector2 = Vector2(99.0, 99.0) if set_look.get("no_accent", false) else ACCENT_BAND.get(kind, Vector2(99.0, 99.0))
	material.set_shader_parameter("band_low", band.x)
	material.set_shader_parameter("band_high", band.y)
	_materials[key] = material
	return material


static func clear_cache() -> void:
	_materials.clear()
