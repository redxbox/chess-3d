extends SceneTree
## Converts Poly Haven's CC0 "Chess Set" (https://polyhaven.com/a/chess_set)
## into engine-native resources: one mesh per piece kind, normalised so one
## board square is 1.0 unit and the base sits on y = 0, plus the wood textures
## as portable compressed textures. Run once with the glTF unpacked at SRC:
##   godot --headless --path . --script res://tools/import_polyhaven_set.gd
const SRC := "/workspace/work/ph/chess_set.gltf"
const TEX := "/workspace/work/ph/textures/"
const OUT := "res://assets/pieces/"

func _initialize() -> void:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(SRC, state) != OK:
		push_error("could not read glTF"); quit(1); return
	var scene: Node = doc.generate_scene(state)
	var nodes := {}
	_collect(scene, nodes)
	# Square size from the spacing of the white pawns.
	var xs: Array[float] = []
	for i in range(1, 9):
		var n: MeshInstance3D = nodes["piece_pawn_white_0%d" % i]
		xs.append(_world_aabb(n).get_center().x)
	xs.sort()
	var square := (xs[7] - xs[0]) / 7.0
	print("square size: ", square)
	var picks := {"pawn": "piece_pawn_white_01", "rook": "piece_rook_white_01", "knight": "piece_knight_white_01",
		"bishop": "piece_bishop_white_01", "queen": "piece_queen_white", "king": "piece_king_white"}
	var board_center := _world_aabb(nodes["board"]).get_center()
	for kind in picks:
		var n: MeshInstance3D = nodes[picks[kind]]
		var box := _world_aabb(n)
		var offset := Vector3(box.get_center().x, box.position.y, box.get_center().z)
		var xform := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE / square), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -offset) * _global(n)
		var mesh := _bake(n.mesh, xform)
		print(kind, " height ", _mesh_aabb(mesh).size.y, " width ", _mesh_aabb(mesh).size.x, " facing z of centre ", sign(box.get_center().z - board_center.z))
		ResourceSaver.save(mesh, OUT + kind + ".res", ResourceSaver.FLAG_COMPRESS)
	# Textures are shipped as the original JPEGs (assets/pieces/*.jpgdata) and
	# decoded at runtime by src/render/sculpted_set.gd.
	quit()

func _collect(node: Node, out: Dictionary) -> void:
	if node is MeshInstance3D:
		out[node.name] = node
	for c in node.get_children():
		_collect(c, out)

func _world_aabb(n: MeshInstance3D) -> AABB:
	return _global(n) * n.mesh.get_aabb()

func _mesh_aabb(m: Mesh) -> AABB:
	return m.get_aabb()

func _bake(src: Mesh, xform: Transform3D) -> ArrayMesh:
	var out := ArrayMesh.new()
	var nb := xform.basis.inverse().transposed()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var nrm: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in v.size():
			v[i] = xform * v[i]
			nrm[i] = (nb * nrm[i]).normalized()
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = nrm
		if arrays[Mesh.ARRAY_TANGENT] != null:
			var t: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
			for i in range(0, t.size(), 4):
				var tv := (xform.basis * Vector3(t[i], t[i + 1], t[i + 2])).normalized()
				t[i] = tv.x; t[i + 1] = tv.y; t[i + 2] = tv.z
			arrays[Mesh.ARRAY_TANGENT] = t
		arrays[Mesh.ARRAY_TANGENT] = null
		var tmp := ArrayMesh.new()
		tmp.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var st := SurfaceTool.new()
		st.create_from(tmp, 0)
		st.generate_tangents()
		st.commit(out)
	return out

func _global(n: Node) -> Transform3D:
	var t: Transform3D = n.transform
	var p := n.get_parent()
	while p is Node3D:
		t = p.transform * t
		p = p.get_parent()
	return t
