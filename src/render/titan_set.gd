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
		"light": {"body": Color(0.84, 0.62, 0.34), "deep": Color(0.55, 0.35, 0.15), "rough": 0.28, "refl": 0.36, "trans": 0.0, "glow": Color(1.0, 0.85, 0.6), "grain": 0.28, "metal": 0.0, "edge": 0.22},
		"dark": {"body": Color(0.105, 0.09, 0.08), "deep": Color(0.03, 0.025, 0.022), "rough": 0.17, "refl": 0.95, "trans": 0.25, "glow": Color(0.75, 0.62, 0.50), "grain": 0.0, "metal": 0.0, "edge": 0.0},
		"accent": GOLD,
		"no_accent": true,
	},
	"wood": {
		"light": {"body": Color(0.84, 0.74, 0.60), "deep": Color(0.56, 0.44, 0.31), "rough": 0.38, "refl": 0.22, "trans": 0.0, "glow": Color(1.0, 0.9, 0.75), "grain": 0.5, "metal": 0.0, "edge": 0.38},
		"dark": {"body": Color(0.27, 0.235, 0.21), "deep": Color(0.12, 0.10, 0.09), "rough": 0.34, "refl": 0.35, "trans": 0.0, "glow": Color(0.8, 0.7, 0.6), "grain": 0.5, "metal": 0.0, "edge": 0.30},
		"accent": GOLD,
	},
	"classic": {
		"light": {"body": Color(0.76, 0.74, 0.70), "deep": Color(0.48, 0.45, 0.41), "rough": 0.20, "refl": 0.28, "trans": 0.0, "glow": Color(1.0, 0.94, 0.84), "grain": 0.0, "metal": 0.0, "edge": 0.50},
		"dark": {"body": Color(0.07, 0.075, 0.09), "deep": Color(0.02, 0.022, 0.03), "rough": 0.10, "refl": 0.95, "trans": 0.4, "glow": Color(0.45, 0.55, 0.75), "grain": 0.0, "metal": 0.0, "edge": 0.0},
		"accent": SILVER,
	},
	"royal_wood": {
		"light": {"body": Color(0.86, 0.72, 0.50), "deep": Color(0.62, 0.45, 0.26), "rough": 0.30, "refl": 0.30, "trans": 0.0, "glow": Color(1.0, 0.85, 0.6), "grain": 0.6, "metal": 0.0, "edge": 0.35},
		"dark": {"body": Color(0.30, 0.13, 0.07), "deep": Color(0.14, 0.05, 0.025), "rough": 0.26, "refl": 0.45, "trans": 0.0, "glow": Color(0.9, 0.5, 0.3), "grain": 0.6, "metal": 0.0, "edge": 0.25},
		"accent": GOLD,
	},
	"marble": {
		"light": {"body": Color(0.78, 0.78, 0.79), "deep": Color(0.52, 0.53, 0.57), "rough": 0.16, "refl": 0.35, "trans": 0.0, "glow": Color(0.95, 0.97, 1.0), "grain": 0.0, "metal": 0.0, "edge": 0.50},
		"dark": {"body": Color(0.16, 0.17, 0.19), "deep": Color(0.05, 0.05, 0.06), "rough": 0.12, "refl": 0.8, "trans": 0.3, "glow": Color(0.6, 0.65, 0.75), "grain": 0.0, "metal": 0.0, "edge": 0.0},
		"accent": SILVER,
	},
	"baroque": {
		"light": {"body": Color(0.86, 0.66, 0.34), "deep": Color(0.50, 0.32, 0.12), "rough": 0.22, "refl": 0.9, "trans": 0.0, "glow": Color(1.0, 0.8, 0.45), "grain": 0.0, "metal": 0.8, "edge": 0.2},
		"dark": {"body": Color(0.48, 0.50, 0.54), "deep": Color(0.20, 0.21, 0.24), "rough": 0.22, "refl": 0.9, "trans": 0.0, "glow": Color(0.8, 0.85, 0.95), "grain": 0.0, "metal": 0.8, "edge": 0.2},
		"accent": GOLD,
	},
	"glass": {
		"light": {"body": Color(0.74, 0.84, 0.90), "deep": Color(0.36, 0.50, 0.60), "rough": 0.06, "refl": 0.8, "trans": 0.9, "glow": Color(0.85, 0.95, 1.0), "grain": 0.0, "metal": 0.0, "edge": 0.0},
		"dark": {"body": Color(0.12, 0.06, 0.12), "deep": Color(0.03, 0.01, 0.04), "rough": 0.06, "refl": 1.0, "trans": 0.8, "glow": Color(0.7, 0.45, 0.75), "grain": 0.0, "metal": 0.0, "edge": 0.0},
		"accent": SILVER,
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


static func board_material(light: Color, dark: Color, figure := 0.35, grain := 0.0, roughness := 0.12, mirror := 0.42, wood := false) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = BOARD_SHADER
	if wood:
		material.set_shader_parameter("use_wood", true)
		material.set_shader_parameter("light_tex", wood_texture("maple"))
		material.set_shader_parameter("dark_tex", wood_texture("walnut"))
	material.set_shader_parameter("light_square", light)
	material.set_shader_parameter("dark_square", dark)
	material.set_shader_parameter("figure_amount", figure)
	material.set_shader_parameter("grain_amount", grain)
	material.set_shader_parameter("roughness_value", roughness)
	material.set_shader_parameter("reflection_strength", mirror)
	return material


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
