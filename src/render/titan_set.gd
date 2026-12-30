extends RefCounted
## Procedural Chess Titans style set: turned pieces, a carved knight, a polished
## board and a lacquered frame. Everything is generated at runtime from a few
## hand-tuned profiles, so the APK carries no model files and every mesh shares
## one material per colour.
##
## Units: one board square is 1.0. Every piece stands on y = 0 and faces +Z.

const PIECE_SHADER := preload("res://src/render/piece.gdshader")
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

static func _arc(cy: float, r: float, a0: float, a1: float, steps: int, cx := 0.0) -> Array:
	var points := []
	for i in steps + 1:
		var a := deg_to_rad(lerpf(a0, a1, float(i) / steps))
		points.append(Vector2(maxf(0.0, cx + r * cos(a)), cy + r * sin(a)))
	return points


static func _catmull(points: Array, subdivisions: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	if points.size() < 3:
		for p in points:
			out.append(p)
		return out
	for i in points.size() - 1:
		var p0: Vector2 = points[maxi(i - 1, 0)]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[i + 1]
		var p3: Vector2 = points[mini(i + 2, points.size() - 1)]
		for s in subdivisions:
			var t := float(s) / subdivisions
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	out.append(points[points.size() - 1])
	return out


## Common turned foot: a rounded plinth and a bead. Returns the runs plus the
## radius and height the stem starts from.
static func _foot(rb: float) -> Array:
	var k := rb / 0.32
	return [
		[Vector2(0, 0), Vector2(rb, 0)],
		[Vector2(rb, 0), Vector2(rb + 0.004, 0.030 * k), Vector2(rb - 0.008, 0.058 * k), Vector2(rb - 0.035, 0.074 * k)],
		[Vector2(rb - 0.035, 0.074 * k), Vector2(rb - 0.075, 0.084 * k), Vector2(rb - 0.085, 0.100 * k), Vector2(rb - 0.068, 0.122 * k), Vector2(rb - 0.085, 0.145 * k), Vector2(rb - 0.115, 0.156 * k)],
	]


static func _profile(kind: String) -> Array:
	match kind:
		"pawn":
			var runs := _foot(0.27)
			runs.append([Vector2(0.155, 0.132), Vector2(0.125, 0.17), Vector2(0.100, 0.25), Vector2(0.085, 0.33), Vector2(0.080, 0.365)])
			runs.append([Vector2(0.080, 0.365), Vector2(0.145, 0.378), Vector2(0.158, 0.395), Vector2(0.145, 0.410), Vector2(0.078, 0.420)])
			var head := [Vector2(0.078, 0.420)]
			head.append_array(_arc(0.530, 0.128, -58.0, 90.0, 10))
			runs.append(head)
			return runs
		"rook":
			var runs := _foot(0.31)
			runs.append([Vector2(0.195, 0.151), Vector2(0.180, 0.22), Vector2(0.168, 0.35), Vector2(0.172, 0.47), Vector2(0.192, 0.53)])
			runs.append([Vector2(0.192, 0.53), Vector2(0.228, 0.542), Vector2(0.236, 0.562), Vector2(0.222, 0.578)])
			runs.append([Vector2(0.222, 0.578), Vector2(0.228, 0.62), Vector2(0.245, 0.665)])
			runs.append([Vector2(0.245, 0.665), Vector2(0.245, 0.70)])
			runs.append([Vector2(0.245, 0.70), Vector2(0.185, 0.70)])
			runs.append([Vector2(0.185, 0.70), Vector2(0.185, 0.67)])
			runs.append([Vector2(0.185, 0.67), Vector2(0.0, 0.67)])
			return runs
		"bishop":
			var runs := _foot(0.29)
			runs.append([Vector2(0.175, 0.141), Vector2(0.140, 0.20), Vector2(0.105, 0.33), Vector2(0.090, 0.46), Vector2(0.088, 0.52)])
			runs.append([Vector2(0.088, 0.52), Vector2(0.160, 0.535), Vector2(0.172, 0.555), Vector2(0.158, 0.570), Vector2(0.105, 0.580), Vector2(0.132, 0.595), Vector2(0.136, 0.610), Vector2(0.100, 0.625), Vector2(0.086, 0.632)])
			var mitre := [Vector2(0.086, 0.632), Vector2(0.110, 0.665), Vector2(0.128, 0.725), Vector2(0.131, 0.785), Vector2(0.117, 0.845), Vector2(0.088, 0.895), Vector2(0.048, 0.928), Vector2(0.030, 0.936)]
			runs.append(mitre)
			var finial := [Vector2(0.030, 0.936)]
			finial.append_array(_arc(0.972, 0.044, -42.0, 90.0, 8))
			runs.append(finial)
			return runs
		"queen":
			var runs := _foot(0.32)
			runs.append([Vector2(0.205, 0.156), Vector2(0.155, 0.22), Vector2(0.115, 0.36), Vector2(0.095, 0.52), Vector2(0.090, 0.62)])
			runs.append([Vector2(0.090, 0.62), Vector2(0.170, 0.635), Vector2(0.185, 0.655), Vector2(0.170, 0.675), Vector2(0.110, 0.685), Vector2(0.140, 0.700), Vector2(0.145, 0.715), Vector2(0.105, 0.730), Vector2(0.095, 0.735)])
			runs.append([Vector2(0.095, 0.735), Vector2(0.110, 0.80), Vector2(0.150, 0.88), Vector2(0.192, 0.945), Vector2(0.200, 0.962)])
			runs.append([Vector2(0.200, 0.962), Vector2(0.172, 0.958), Vector2(0.122, 0.972), Vector2(0.075, 0.998), Vector2(0.040, 1.030)])
			var top := [Vector2(0.040, 1.030)]
			top.append_array(_arc(1.072, 0.050, -55.0, 90.0, 8))
			runs.append(top)
			return runs
		"king":
			var runs := _foot(0.34)
			runs.append([Vector2(0.225, 0.166), Vector2(0.168, 0.23), Vector2(0.127, 0.38), Vector2(0.106, 0.55), Vector2(0.100, 0.66)])
			runs.append([Vector2(0.100, 0.66), Vector2(0.180, 0.675), Vector2(0.196, 0.695), Vector2(0.180, 0.715), Vector2(0.120, 0.725), Vector2(0.150, 0.740), Vector2(0.155, 0.755), Vector2(0.115, 0.770), Vector2(0.105, 0.775)])
			runs.append([Vector2(0.105, 0.775), Vector2(0.120, 0.84), Vector2(0.158, 0.92), Vector2(0.190, 0.98), Vector2(0.196, 0.995)])
			runs.append([Vector2(0.196, 0.995), Vector2(0.170, 1.000), Vector2(0.140, 1.030), Vector2(0.100, 1.060), Vector2(0.072, 1.075)])
			runs.append([Vector2(0.072, 1.075), Vector2(0.078, 1.090), Vector2(0.062, 1.112), Vector2(0.0, 1.122)])
			return runs
		"knight":
			var runs := _foot(0.31)
			runs.append([Vector2(0.195, 0.151), Vector2(0.192, 0.19), Vector2(0.205, 0.215)])
			runs.append([Vector2(0.205, 0.215), Vector2(0.0, 0.215)])
			return runs
	return []


# ---------------------------------------------------------------------------
# Lathe
# ---------------------------------------------------------------------------

## Turns a profile into a closed solid. Each run is smooth on its own; the joins
## between runs are hard edges, which is what keeps the foot and the crown rims
## crisp. `deform` may move vertices (the bishop's slit) before normals are
## taken from the final surface.
static func _lathe(builder: Builder, runs: Array, segments: int, deform := Callable(), xform := Transform3D.IDENTITY, surface := 0, start = null) -> void:
	var previous_end = start
	for source_run in runs:
		var run: Array = source_run.duplicate()
		if previous_end != null:
			run[0] = previous_end
		previous_end = run[run.size() - 1]
		var points: PackedVector2Array = _catmull(run, 6)
		var rows := points.size()
		var grid := PackedVector3Array()
		var analytic := PackedVector3Array()
		for j in rows:
			var p := points[j]
			var prev := points[maxi(j - 1, 0)]
			var next := points[mini(j + 1, rows - 1)]
			var d := next - prev
			var n2 := Vector2(d.y, -d.x).normalized()
			for i in segments + 1:
				var a := TAU * float(i % segments) / segments
				var c := cos(a)
				var s := sin(a)
				var v := Vector3(p.x * c, p.y, p.x * s)
				if deform.is_valid():
					v = deform.call(v)
				grid.append(v)
				analytic.append(Vector3(n2.x * c, n2.y, n2.x * s))
		var normals := PackedVector3Array()
		normals.resize(grid.size())
		for j in rows:
			for i in segments + 1:
				var idx := j * (segments + 1) + i
				var ip := j * (segments + 1) + ((i + 1) % segments)
				var im := j * (segments + 1) + ((i - 1 + segments) % segments)
				var jp := mini(j + 1, rows - 1) * (segments + 1) + i
				var jm := maxi(j - 1, 0) * (segments + 1) + i
				var around := grid[ip] - grid[im]
				var along := grid[jp] - grid[jm]
				var n := around.cross(along)
				if n.length_squared() < 1e-12 or not deform.is_valid():
					normals[idx] = analytic[idx]
				else:
					n = n.normalized()
					normals[idx] = n if n.dot(analytic[idx]) >= 0.0 else -n
		var tris := PackedInt32Array()
		for j in rows - 1:
			for i in segments:
				var a := j * (segments + 1) + i
				var b := a + 1
				var c := a + segments + 1
				var e := c + 1
				tris.append_array([a, c, b, b, c, e])
		builder.add_part(grid, normals, tris, xform, surface)


# ---------------------------------------------------------------------------
# Rounded extrusion (knight head, king's cross)
# ---------------------------------------------------------------------------

## Extrudes a 2D outline (u, v) along X with rounded edges, so the result reads
## as carved rather than cut. `width` returns the half thickness for a given
## outline point; `bevel` is how far the rounding reaches into the outline.
static func _pillow(builder: Builder, outline: PackedVector2Array, width: Callable, bevel: float, steps: int, xform := Transform3D.IDENTITY, surface := 0) -> void:
	var poly := outline
	if Geometry2D.is_polygon_clockwise(poly):
		poly.reverse()
	var count := poly.size()
	# Inward miter directions for every outline point.
	var inward := PackedVector2Array()
	inward.resize(count)
	for i in count:
		var prev := poly[(i - 1 + count) % count]
		var cur := poly[i]
		var next := poly[(i + 1) % count]
		var e1 := (cur - prev).normalized()
		var e2 := (next - cur).normalized()
		var n1 := Vector2(-e1.y, e1.x)
		var n2 := Vector2(-e2.y, e2.x)
		var m := (n1 + n2)
		if m.length_squared() < 1e-6:
			m = n1
		m = m.normalized()
		var scale := 1.0 / maxf(0.35, m.dot(n1))
		inward[i] = m * minf(scale, 2.2)
	# Shrink the rounding until the inset outline is still a simple polygon:
	# thin features (ears, the cross arms) cannot take the full bevel.
	var inner := PackedVector2Array()
	var cap := PackedInt32Array()
	for attempt in [1.0, 0.7, 0.5, 0.3, 0.15]:
		var b: float = bevel * attempt
		inner = PackedVector2Array()
		for i in count:
			inner.append(poly[i] + inward[i] * b)
		cap = Geometry2D.triangulate_polygon(inner)
		if not cap.is_empty():
			bevel = b
			break
	if cap.is_empty():
		push_warning("titan_set: could not triangulate an extrusion cap")
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	# Rings sweep an elliptical edge from the back face (t = -90 degrees) round the
	# outline (t = 0) to the front face (t = 90): x = hw * sin(t) across the
	# thickness and an inset of bevel * (1 - cos(t)) into the outline.
	var ring_count := steps * 2 + 1
	for k in ring_count:
		var t := lerpf(-PI * 0.5, PI * 0.5, float(k) / (ring_count - 1))
		var inset := bevel * (1.0 - cos(t))
		for i in count:
			var p := poly[i] + inward[i] * inset
			var hw: float = width.call(poly[i])
			vertices.append(Vector3(hw * sin(t), p.y, p.x))
			var o := -inward[i].normalized()
			var n := Vector3(sin(t) / hw, 0, 0) + Vector3(0, o.y, o.x) * (cos(t) / bevel)
			normals.append(n.normalized())
	var tris := PackedInt32Array()
	for k in ring_count - 1:
		for i in count:
			var a := k * count + i
			var b := k * count + (i + 1) % count
			var c := (k + 1) * count + i
			var d := (k + 1) * count + (i + 1) % count
			tris.append_array([a, b, c, b, d, c])
	var last := (ring_count - 1) * count
	for t in range(0, cap.size(), 3):
		tris.append_array([cap[t], cap[t + 2], cap[t + 1]])
		tris.append_array([last + cap[t], last + cap[t + 1], last + cap[t + 2]])
	builder.add_part(vertices, normals, tris, xform, surface)


static func _closed_catmull(points: Array, subdivisions: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := points.size()
	for i in n:
		var p0: Vector2 = points[(i - 1 + n) % n]
		var p1: Vector2 = points[i]
		var p2: Vector2 = points[(i + 1) % n]
		var p3: Vector2 = points[(i + 2) % n]
		for s in subdivisions:
			var t := float(s) / subdivisions
			var t2 := t * t
			var t3 := t2 * t
			out.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	return out


static func _sphere(builder: Builder, center: Vector3, radius: float, segments: int, surface := 0, scale := Vector3.ONE) -> void:
	var rings := maxi(6, segments / 2)
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for j in rings + 1:
		var phi := PI * float(j) / rings - PI * 0.5
		for i in segments + 1:
			var th := TAU * float(i) / segments
			var n := Vector3(cos(phi) * cos(th), sin(phi), cos(phi) * sin(th))
			vertices.append(center + n * radius * scale)
			normals.append((n / scale).normalized())
	var tris := PackedInt32Array()
	for j in rings:
		for i in segments:
			var a := j * (segments + 1) + i
			var c := a + segments + 1
			tris.append_array([a, c, a + 1, a + 1, c, c + 1])
	builder.add_part(vertices, normals, tris, Transform3D.IDENTITY, surface)


static func _quad(builder: Builder, corners: Array, n: Variant, surface := 1) -> void:
	var vertices := PackedVector3Array(corners)
	var normals := PackedVector3Array(n if n is Array else [n, n, n, n])
	builder.add_part(vertices, normals, PackedInt32Array([0, 1, 2, 0, 2, 3]), Transform3D.IDENTITY, surface)


## One merlon of the rook: an annular sector with flat faces.
static func _merlon(builder: Builder, a0: float, a1: float, r_in: float, r_out: float, y0: float, y1: float, steps: int) -> void:
	var lo := Vector3(0, y0, 0)
	var hi := Vector3(0, y1, 0)
	for s in steps:
		var ta := lerpf(a0, a1, float(s) / steps)
		var tb := lerpf(a0, a1, float(s + 1) / steps)
		var da := Vector3(cos(ta), 0, sin(ta))
		var db := Vector3(cos(tb), 0, sin(tb))
		var mid := (da + db).normalized()
		_quad(builder, [da * r_out + lo, db * r_out + lo, db * r_out + hi, da * r_out + hi], [da, db, db, da])
		_quad(builder, [da * r_in + lo, db * r_in + lo, db * r_in + hi, da * r_in + hi], [-da, -db, -db, -da])
		_quad(builder, [da * r_in + hi, db * r_in + hi, db * r_out + hi, da * r_out + hi], Vector3.UP)
	for edge in [[a0, -1.0], [a1, 1.0]]:
		var d := Vector3(cos(edge[0]), 0, sin(edge[0]))
		var side := Vector3(-sin(edge[0]), 0, cos(edge[0])) * float(edge[1])
		_quad(builder, [d * r_in + lo, d * r_out + lo, d * r_out + hi, d * r_in + hi], side)


# ---------------------------------------------------------------------------
# Pieces
# ---------------------------------------------------------------------------

static func piece_mesh(kind: String, segments := 48) -> ArrayMesh:
	var key := "%s:%d" % [kind, segments]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var builder := Builder.new()
	match kind:
		"bishop":
			# The mitre slit: a slanted groove cut into the front of the mitre.
			var plane_normal := Vector3(0.0, 0.62, 0.78).normalized()
			var plane_point := Vector3(0, 0.875, 0)
			var slit := func(v: Vector3) -> Vector3:
				if v.y < 0.66 or v.y > 0.94:
					return v
				var r := Vector2(v.x, v.z).length()
				if r < 0.02:
					return v
				var d := absf((v - plane_point).dot(plane_normal))
				var groove := 1.0 - smoothstep(0.0, 0.024, d)
				groove *= smoothstep(0.0, 0.07, v.z) * smoothstep(0.66, 0.72, v.y) * (1.0 - smoothstep(0.88, 0.93, v.y))
				var cut := 1.0 - 0.32 * groove * groove
				return Vector3(v.x * cut, v.y, v.z * cut)
			var runs := _profile("bishop")
			# Only the mitre run is deformed; the rest is turned plainly.
			var mitre_index := runs.size() - 2
			for i in runs.size():
				var run: Array = runs[i].duplicate()
				if i > 0:
					run[0] = runs[i - 1][runs[i - 1].size() - 1]
				_lathe(builder, [run], segments * 2, slit if i == mitre_index else Callable(), Transform3D.IDENTITY, 1 if i == runs.size() - 1 else 0)
		"rook":
			_lathe(builder, _profile("rook"), segments)
			var merlons := 6
			for m in merlons:
				var a0 := TAU * float(m) / merlons + 0.10
				var a1 := TAU * float(m + 1) / merlons - 0.22
				_merlon(builder, a0, a1, 0.185, 0.245, 0.699, 0.79, 8)
		"queen":
			var queen_runs := _profile("queen")
			var crown_ball: Array = queen_runs.pop_back()
			_lathe(builder, queen_runs, segments)
			var last_run: Array = queen_runs[queen_runs.size() - 1]
			_lathe(builder, [crown_ball], segments, Callable(), Transform3D.IDENTITY, 1, last_run[last_run.size() - 1])
			var balls := 10
			for b in balls:
				var a := TAU * float(b) / balls
				_sphere(builder, Vector3(cos(a) * 0.192, 0.978, sin(a) * 0.192), 0.026, 12, 1)
		"king":
			_lathe(builder, _profile("king"), segments)
			var cross := PackedVector2Array([
				Vector2(-0.030, 1.10), Vector2(0.030, 1.10), Vector2(0.030, 1.215), Vector2(0.090, 1.215),
				Vector2(0.090, 1.272), Vector2(0.030, 1.272), Vector2(0.030, 1.34), Vector2(-0.030, 1.34),
				Vector2(-0.030, 1.272), Vector2(-0.090, 1.272), Vector2(-0.090, 1.215), Vector2(-0.030, 1.215)])
			# Outline is in (z, y); turn it a quarter so the cross faces the enemy.
			_pillow(builder, cross, func(_p: Vector2) -> float: return 0.030, 0.012, 3,
				Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), 1)
		"knight":
			_lathe(builder, _profile("knight"), segments)
			_knight_head(builder)
		_:
			_lathe(builder, _profile(kind), segments)
	var mesh := builder.commit()
	_mesh_cache[key] = mesh
	return mesh


## The horse head is lofted from horizontal slices. Each key row gives a height,
## the back (mane) and front (face) of the silhouette and the half thickness,
## so the head comes out as one smooth, rounded, carved-looking surface.
const KNIGHT_ROWS := [
	# y,     back,   front,  half width
	[0.200, -0.190, 0.170, 0.125],
	[0.270, -0.225, 0.190, 0.118],
	[0.350, -0.240, 0.160, 0.108],
	[0.430, -0.238, 0.110, 0.098],
	[0.495, -0.228, 0.100, 0.096],
	[0.530, -0.218, 0.160, 0.096],
	[0.560, -0.205, 0.315, 0.090],
	[0.600, -0.192, 0.378, 0.086],
	[0.645, -0.178, 0.392, 0.084],
	[0.690, -0.162, 0.372, 0.084],
	[0.735, -0.142, 0.305, 0.086],
	[0.795, -0.115, 0.235, 0.086],
	[0.850, -0.085, 0.178, 0.080],
	[0.895, -0.052, 0.130, 0.066],
	[0.925, -0.020, 0.085, 0.045],
]


static func _knight_head(builder: Builder) -> void:
	var rows: Array = []
	for column in 4:
		var points := []
		for r in KNIGHT_ROWS:
			points.append(Vector2(r[0], r[column]))
		rows.append(_catmull(points, 4))
	var ring_count: int = rows[0].size()
	var around := 40
	var vertices := PackedVector3Array()
	var centers := PackedVector3Array()
	for j in ring_count:
		var y: float = rows[0][j].y
		var back: float = rows[1][j].y
		var front: float = rows[2][j].y
		var hw: float = rows[3][j].y
		var zc := (back + front) * 0.5
		var hz := (front - back) * 0.5
		centers.append(Vector3(0, y, zc))
		for i in around:
			var a := TAU * float(i) / around
			var c := cos(a)
			var sn := sin(a)
			# Superellipse: fuller than an ellipse, so the cheeks read as flat planes
			# with rounded edges, the way a carved knight does.
			var e := 2.0 / 3.8
			var x := signf(c) * pow(absf(c), e) * hw
			var z := zc + signf(sn) * pow(absf(sn), e) * hz
			# The muzzle tapers, and the back of the neck rises into a mane crest.
			x *= 1.0 - 0.25 * smoothstep(0.10, 0.36, z) * smoothstep(0.52, 0.60, y)
			x *= 1.0 - 0.55 * smoothstep(0.45, 1.0, -sn) * smoothstep(0.30, 0.70, y)
			vertices.append(Vector3(x, y, z))
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	for j in ring_count:
		for i in around:
			var idx := j * around + i
			var t_around := vertices[j * around + (i + 1) % around] - vertices[j * around + (i - 1 + around) % around]
			var t_up := vertices[mini(j + 1, ring_count - 1) * around + i] - vertices[maxi(j - 1, 0) * around + i]
			var n := t_around.cross(t_up).normalized()
			var outward := vertices[idx] - centers[j]
			normals[idx] = n if n.dot(outward) >= 0.0 else -n
	var tris := PackedInt32Array()
	for j in ring_count - 1:
		for i in around:
			var a := j * around + i
			var b := j * around + (i + 1) % around
			tris.append_array([a, a + around, b, b, a + around, b + around])
	# Caps: the bottom one is hidden in the pedestal, the top one is a small dome.
	var bottom := vertices.size()
	vertices.append(centers[0])
	normals.append(Vector3.DOWN)
	var top := vertices.size()
	vertices.append(centers[ring_count - 1] + Vector3(0, 0.012, 0))
	normals.append(Vector3.UP)
	var last := (ring_count - 1) * around
	for i in around:
		tris.append_array([bottom, (i + 1) % around, i])
		tris.append_array([top, last + i, last + (i + 1) % around])
	builder.add_part(vertices, normals, tris)
	# Ears: two small turned cones, pricked forward.
	var ear := [[Vector2(0, 0), Vector2(0.030, 0.0), Vector2(0.032, 0.030), Vector2(0.020, 0.075), Vector2(0.0, 0.105)]]
	for side in [-1.0, 1.0]:
		var basis := Basis(Vector3.RIGHT, -0.30) * Basis(Vector3.FORWARD, side * 0.18)
		_lathe(builder, ear, 16, Callable(), Transform3D(basis, Vector3(side * 0.040, 0.872, 0.020)))
	# Eyes: two small polished beads on the cheeks.
	for side in [-1.0, 1.0]:
		_sphere(builder, Vector3(side * 0.074, 0.775, 0.120), 0.020, 12, 1)
	# The mane: a row of flattened metal tufts along the crest of the neck.
	var tufts := 16
	for t in tufts:
		var f := float(t) / (tufts - 1)
		var y := lerpf(0.36, 0.90, f)
		var back := _knight_back(y)
		var size := lerpf(0.046, 0.030, f)
		_sphere(builder, Vector3(0.0, y, back + size * 0.25), size, 10, 1, Vector3(0.45, 1.25, 0.9))


static func _knight_back(y: float) -> float:
	for i in KNIGHT_ROWS.size() - 1:
		var a: Array = KNIGHT_ROWS[i]
		var b: Array = KNIGHT_ROWS[i + 1]
		if y >= a[0] and y <= b[0]:
			return lerpf(a[1], b[1], (y - a[0]) / (b[0] - a[0]))
	return KNIGHT_ROWS[KNIGHT_ROWS.size() - 1][1]


# ---------------------------------------------------------------------------
# Materials
# ---------------------------------------------------------------------------

## Piece theme presets. light/dark are the two bodies; accent is the metal of
## the crowns, the cross and the knight's mane.
const GOLD := {"body": Color(0.92, 0.70, 0.30), "deep": Color(0.55, 0.34, 0.08), "rough": 0.22, "refl": 1.1, "trans": 0.0, "glow": Color(1.0, 0.8, 0.4), "grain": 0.0, "metal": 1.0, "edge": 0.0}
const SILVER := {"body": Color(0.82, 0.84, 0.88), "deep": Color(0.42, 0.44, 0.50), "rough": 0.20, "refl": 1.0, "trans": 0.0, "glow": Color(0.9, 0.95, 1.0), "grain": 0.0, "metal": 1.0, "edge": 0.0}
const PIECE_LOOKS := {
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


static func _look_material(look: Dictionary) -> ShaderMaterial:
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
	return material


static func piece_material(theme: String, white: bool) -> ShaderMaterial:
	var set_look: Dictionary = PIECE_LOOKS.get(theme, PIECE_LOOKS["wood"])
	return _look_material(set_look["light" if white else "dark"])


static func accent_material(theme: String) -> ShaderMaterial:
	var set_look: Dictionary = PIECE_LOOKS.get(theme, PIECE_LOOKS["wood"])
	return _look_material(set_look.accent)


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


static func frame_material(base: Color, grain: Color, grain_amount: float) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = FRAME_SHADER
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
