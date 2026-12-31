extends RefCounted
## Road mesh draped over WorldBuilder's heightfield.
##
## Input Y is a small offset above the ground, attributes are (U, V, opacity).
## Polygons are only collected at first. The mesh is computed in worker
## threads at commit, and patches are joined in the order they were added. More
## than eight threads get in each other's way and take longer.

const RoadPatch := preload("res://scripts/road_patch.gd")
const BATCH := 256
const THREADS := 8

var _terrain: WorldBuilder
var _tint: Color
var _polygons: Array[PackedVector3Array] = []
var _attributes: Array[PackedVector3Array] = []


func _init(terrain: WorldBuilder, tint: Color) -> void:
	_terrain = terrain
	_tint = tint


func strip(a0: Vector3, b0: Vector3, a1: Vector3, b1: Vector3, uv0: Vector2, uv1: Vector2, alpha_a := 1.0, alpha_b := 1.0) -> void:
	project([a0, b0, b1, a1], [
		Vector3(uv0.x, uv0.y, alpha_a), Vector3(uv1.x, uv0.y, alpha_b),
		Vector3(uv1.x, uv1.y, alpha_b), Vector3(uv0.x, uv1.y, alpha_a),
	])


func project(points: PackedVector3Array, attributes: PackedVector3Array) -> void:
	_polygons.append(points)
	_attributes.append(attributes)


func commit() -> ArrayMesh:
	var patches := _build_patches()
	return _joined(patches)


func commit_chunks(chunk_m: float, need_faces := false) -> Dictionary:
	var groups := {}
	var inv := 1.0 / chunk_m
	for i in _polygons.size():
		var pts := _polygons[i]
		var cx := 0.0
		var cz := 0.0
		for p in pts:
			cx += p.x
			cz += p.z
		var k := 1.0 / float(pts.size())
		var key := Vector2i(floori(cx * k * inv), floori(cz * k * inv))
		var list: Variant = groups.get(key)
		if list == null:
			groups[key] = PackedInt32Array([i])
		else:
			var arr: PackedInt32Array = list
			arr.append(i)
			groups[key] = arr
	var keys := groups.keys()
	var lists: Array[PackedInt32Array] = []
	var patches: Array[RoadPatch] = []
	lists.resize(keys.size())
	patches.resize(keys.size())
	for i in keys.size():
		lists[i] = groups[keys[i]]
		patches[i] = RoadPatch.new(_terrain, _tint)
	if not patches.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(
			WorkerThreadPool.add_group_task(_fill_chunks.bind(patches, lists), patches.size(), THREADS, true, "Road chunks"))
	var chunks := {}
	var total := 0
	if need_faces:
		for patch in patches:
			total += patch.indices.size()
	var faces := PackedVector3Array()
	if need_faces:
		faces.resize(total)
	var pos := 0
	for i in keys.size():
		var patch := patches[i]
		if patch.indices.is_empty():
			continue
		chunks[keys[i]] = _make_mesh(patch.vertices, patch.uvs, patch.colors, patch.indices)
		if need_faces:
			var verts := patch.vertices
			for idx in patch.indices:
				faces[pos] = verts[idx]
				pos += 1
	return {"chunks": chunks, "faces": faces}


func _fill_chunks(index: int, patches: Array[RoadPatch], lists: Array[PackedInt32Array]) -> void:
	var patch := patches[index]
	for i in lists[index]:
		patch.project(_polygons[i], _attributes[i])


func _build_patches() -> Array[RoadPatch]:
	var patches: Array[RoadPatch] = []
	for i in ceili(_polygons.size() / float(BATCH)):
		patches.append(RoadPatch.new(_terrain, _tint))
	if not patches.is_empty():
		WorkerThreadPool.wait_for_group_task_completion(
			WorkerThreadPool.add_group_task(_fill.bind(patches), patches.size(), THREADS, true, "Road mesh"))
	return patches


func _fill(index: int, patches: Array[RoadPatch]) -> void:
	for i in range(index * BATCH, mini((index + 1) * BATCH, _polygons.size())):
		patches[index].project(_polygons[i], _attributes[i])


func _joined(patches: Array[RoadPatch]) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	for patch in patches:
		var base := vertices.size()
		vertices.append_array(patch.vertices)
		uvs.append_array(patch.uvs)
		colors.append_array(patch.colors)
		for index in patch.indices:
			indices.append(base + index)
	return _make_mesh(vertices, uvs, colors, indices)


func _make_mesh(vertices: PackedVector3Array, uvs: PackedVector2Array, colors: PackedColorArray, indices: PackedInt32Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	if indices.is_empty():
		return mesh
	var normals := PackedVector3Array()
	normals.resize(vertices.size())
	normals.fill(Vector3.UP)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
