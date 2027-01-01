extends RefCounted
## Board, frame and contact shadow, generated at runtime, plus the colour looks
## that every theme applies to the sculpted pieces (see sculpted_set.gd).
##
## Units: one board square is 1.0.

const BOARD_SHADER := preload("res://src/render/board.gdshader")
const FRAME_SHADER := preload("res://src/render/frame.gdshader")
const CONTACT_SHADER := preload("res://src/render/contact_shadow.gdshader")

## Render layer used for everything that must not appear in the board mirror.
const LAYER_BOARD := 2

static var _mesh_cache: Dictionary = {}


# ---------------------------------------------------------------------------
# Mesh builder
# ---------------------------------------------------------------------------

class Builder:
	## Surface 0 is the body, surface 1 the metal accents (crowns, cross, mane).
	var vertices := [PackedVector3Array(), PackedVector3Array()]
	var normals := [PackedVector3Array(), PackedVector3Array()]
	var indices := [PackedInt32Array(), PackedInt32Array()]

	## Appends a closed part. Triangles are re-wound so that every one faces the
	## way its vertex normals point, then flipped to Godot's clockwise front face.
	func add_part(part_vertices: PackedVector3Array, part_normals: PackedVector3Array, part_indices: PackedInt32Array, xform := Transform3D.IDENTITY, surface := 0) -> void:
		var verts: PackedVector3Array = vertices[surface]
		var norms: PackedVector3Array = normals[surface]
		var idx: PackedInt32Array = indices[surface]
		var base := verts.size()
		var normal_basis := xform.basis.inverse().transposed()
		for i in part_vertices.size():
			verts.append(xform * part_vertices[i])
			norms.append((normal_basis * part_normals[i]).normalized())
		for t in range(0, part_indices.size(), 3):
			var a := part_indices[t] + base
			var b := part_indices[t + 1] + base
			var c := part_indices[t + 2] + base
			var face := (verts[b] - verts[a]).cross(verts[c] - verts[a])
			var avg := norms[a] + norms[b] + norms[c]
			# Godot's front faces are clockwise, i.e. their right-hand normal points
			# into the surface.
			if face.dot(avg) > 0.0:
				idx.append_array([a, c, b])
			else:
				idx.append_array([a, b, c])
		vertices[surface] = verts
		normals[surface] = norms
		indices[surface] = idx

	func commit() -> ArrayMesh:
		var mesh := ArrayMesh.new()
		for surface in 2:
			var verts: PackedVector3Array = vertices[surface]
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = normals[surface]
			var uvs := PackedVector2Array()
			uvs.resize(verts.size())
			for i in verts.size():
				uvs[i] = Vector2(atan2(verts[i].z, verts[i].x) / TAU + 0.5, verts[i].y)
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_INDEX] = indices[surface]
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


# ---------------------------------------------------------------------------
# Profiles
# ---------------------------------------------------------------------------

# ---------------------------------------------------------------------------
# Piece looks (applied to the sculpted set in sculpted_set.gd)
# ---------------------------------------------------------------------------

## Piece theme presets. light/dark are the two bodies; accent is the metal of
## the crowns, the cross and the knight's mane.
const GOLD := {"body": Color(0.92, 0.70, 0.30), "deep": Color(0.55, 0.34, 0.08), "rough": 0.22, "refl": 1.1, "trans": 0.0, "glow": Color(1.0, 0.8, 0.4), "grain": 0.0, "metal": 1.0, "edge": 0.0}
const SILVER := {"body": Color(0.82, 0.84, 0.88), "deep": Color(0.42, 0.44, 0.50), "rough": 0.20, "refl": 1.0, "trans": 0.0, "glow": Color(0.9, 0.95, 1.0), "grain": 0.0, "metal": 1.0, "edge": 0.0}
const PIECE_LOOKS := {
	# Tournament boxwood and ebony: warm satin boxwood, deep polished ebony
	# with a crisp rim, and no gilding - a club set is all wood.
	"boxwood": {
		"light": {"body": Color(0.80, 0.55, 0.26), "deep": Color(0.48, 0.28, 0.10), "rough": 0.28, "refl": 0.36, "trans": 0.0, "glow": Color(1.0, 0.82, 0.55), "grain": 0.34, "metal": 0.0, "edge": 0.22},
		"dark": {"body": Color(0.15, 0.115, 0.09), "deep": Color(0.045, 0.034, 0.028), "rough": 0.20, "refl": 0.95, "trans": 0.25, "glow": Color(0.80, 0.64, 0.50), "grain": 0.22, "metal": 0.0, "edge": 0.0, "detail": 0.45, "rim": 1.0, "rim_color": Color(1.0, 0.86, 0.66)},
		"accent": GOLD,
		"no_accent": true,
	},
	# Ivory and black marble with gold crowns, for the marble board: warm
	# polished ivory, and black stone whose white veins keep its form readable.
	"ivory": {
		"light": {"body": Color(0.84, 0.81, 0.74), "deep": Color(0.60, 0.56, 0.48), "rough": 0.18, "refl": 0.45, "trans": 0.12, "glow": Color(1.0, 0.95, 0.86), "grain": 0.0, "metal": 0.0, "edge": 0.30,
			"pattern": "marble_white", "pattern_mix": 0.35, "pattern_gain": 0.95, "detail": 0.25},
		"dark": {"body": Color(0.13, 0.125, 0.12), "deep": Color(0.04, 0.038, 0.035), "rough": 0.13, "refl": 0.95, "trans": 0.1, "glow": Color(0.8, 0.78, 0.72), "grain": 0.0, "metal": 0.0, "edge": 0.0,
			"pattern": "marble_black", "pattern_mix": 0.85, "pattern_gain": 1.35, "detail": 0.35, "rim": 1.2, "rim_color": Color(1.0, 0.88, 0.62)},
		"accent": GOLD,
	},
	# Travertine and lapis lazuli, gold on the crowns.
	"lapis": {
		"light": {"body": Color(0.80, 0.74, 0.62), "deep": Color(0.58, 0.52, 0.42), "rough": 0.30, "refl": 0.25, "trans": 0.0, "glow": Color(1.0, 0.92, 0.8), "grain": 0.0, "metal": 0.0, "edge": 0.30,
			"pattern": "travertine", "pattern_mix": 0.8, "pattern_gain": 0.88, "detail": 0.25},
		"dark": {"body": Color(0.045, 0.055, 0.11), "deep": Color(0.012, 0.016, 0.04), "rough": 0.13, "refl": 0.9, "trans": 0.1, "glow": Color(0.6, 0.7, 1.0), "grain": 0.0, "metal": 0.0, "edge": 0.0,
			"pattern": "lapis", "pattern_mix": 0.55, "pattern_gain": 0.30, "detail": 0.35, "rim": 0.9, "rim_color": Color(1.0, 0.86, 0.60)},
		"accent": GOLD,
	},
}


static var _wood := {}


## One of the scanned wood or leather textures in assets/wood, decoded once.
static func wood_texture(name: String) -> Texture2D:
	if _wood.has(name):
		return _wood[name]
	var bytes := FileAccess.get_file_as_bytes("res://assets/wood/" + name + ".jpgdata")
	var image := Image.new()
	if bytes.is_empty() or image.load_jpg_from_buffer(bytes) != OK:
		push_warning("TitanSet: missing texture " + name)
		return null
	image.generate_mipmaps()
	_wood[name] = ImageTexture.create_from_image(image)
	return _wood[name]


static func board_material(light: Color, dark: Color, figure := 0.35, grain := 0.0, roughness := 0.12, mirror := 0.42) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BOARD_SHADER
	material.set_shader_parameter("light_square", light)
	material.set_shader_parameter("dark_square", dark)
	material.set_shader_parameter("figure_amount", figure)
	material.set_shader_parameter("grain_amount", grain)
	material.set_shader_parameter("roughness_value", roughness)
	material.set_shader_parameter("reflection_strength", mirror)
	return material


## Gives the board real veneers or stone: each square samples its own window
## of the two textures, tinted by the two multipliers.
static func set_board_textures(material: ShaderMaterial, light_name: String, dark_name: String, light_mul: Color, dark_mul: Color) -> void:
	material.set_shader_parameter("use_wood", true)
	material.set_shader_parameter("light_tex", wood_texture(light_name))
	material.set_shader_parameter("dark_tex", wood_texture(dark_name))
	material.set_shader_parameter("light_mul", Vector3(light_mul.r, light_mul.g, light_mul.b))
	material.set_shader_parameter("dark_mul", Vector3(dark_mul.r, dark_mul.g, dark_mul.b))


static func frame_material(base: Color, grain: Color, grain_amount: float, textured := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FRAME_SHADER
	if textured:
		material.set_shader_parameter("use_tex", true)
		material.set_shader_parameter("frame_tex", wood_texture("frame"))
	material.set_shader_parameter("base_color", base)
	material.set_shader_parameter("grain_color", grain)
	material.set_shader_parameter("grain_amount", grain_amount)
	return material


static func contact_shadow() -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.name = "ContactShadow"
	if not _mesh_cache.has("contact_quad"):
		var quad := QuadMesh.new()
		quad.size = Vector2(0.92, 0.92)
		quad.orientation = PlaneMesh.FACE_Y
		var material := ShaderMaterial.new()
		material.shader = CONTACT_SHADER
		quad.material = material
		_mesh_cache["contact_quad"] = quad
	instance.mesh = _mesh_cache["contact_quad"]
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.layers = LAYER_BOARD
	instance.position.y = 0.003
	return instance


# ---------------------------------------------------------------------------
# Board
# ---------------------------------------------------------------------------

## Sweeps a profile (outward offset from the board edge, height) around the
## square board. Each side is its own strip so the mitred corners stay crisp.
static func frame_mesh(inner_half: float, profile: Array) -> ArrayMesh:
	var builder := Builder.new()
	var points := profile
	for side in 4:
		var rot := Basis(Vector3.UP, -PI * 0.5 * side)
		var vertices := PackedVector3Array()
		var normals := PackedVector3Array()
		var rows := points.size()
		for j in rows:
			var p: Vector2 = points[j]
			var prev: Vector2 = points[maxi(j - 1, 0)]
			var next: Vector2 = points[mini(j + 1, rows - 1)]
			var d := next - prev
			var n2 := Vector2(-d.y, d.x).normalized()
			var h := inner_half + p.x
			# Along +X for side 0, at z = +h (the near side), mitred at the corners.
			for end in [-1.0, 1.0]:
				vertices.append(rot * Vector3(end * h, p.y, h))
				normals.append(rot * Vector3(0, n2.y, n2.x))
		var tris := PackedInt32Array()
		for j in rows - 1:
			var a := j * 2
			tris.append_array([a, a + 2, a + 1, a + 1, a + 2, a + 3])
		builder.add_part(vertices, normals, tris)
	return builder.commit()
