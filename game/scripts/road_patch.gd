extends RefCounted
## Part of a road mesh, cut along the same triangles as the heightfield.
##
## Height is affine only between consecutive integer grid X, Z and X+Z lines,
## so every polygon is split at each crossing, including diagonals, before its
## height is sampled. Tight bends can reverse the inner edge, and the winding is
## kept upward for raycasts. A patch touches nothing but its own arrays and may
## be built in a worker thread.

const GRID_EPS := 0.00004

var vertices := PackedVector3Array()
var uvs := PackedVector2Array()
var colors := PackedColorArray()
var indices := PackedInt32Array()
var _terrain: WorldBuilder
var _origin: Vector2
var _cell: Vector2
var _tint: Color


func _init(terrain: WorldBuilder, tint: Color) -> void:
	_terrain = terrain
	_origin = Vector2(terrain.terrain_x_min, terrain.terrain_z_min)
	_cell = (Vector2(terrain.terrain_x_max, terrain.terrain_z_max) - _origin) / (terrain.terrain_grid_size - 1)
	_tint = tint


func project(points: PackedVector3Array, attributes: PackedVector3Array, first_axis := 0) -> void:
	for axis in range(first_axis, 3):
		var low := INF
		var high := -INF
		for p in points:
			var coord := _grid_coord(p, axis)
			low = minf(low, coord)
			high = maxf(high, coord)
		var cut := floorf(low + GRID_EPS) + 1.0
		if cut >= high - GRID_EPS:
			continue
		var left := PackedVector3Array()
		var right := PackedVector3Array()
		var left_attr := PackedVector3Array()
		var right_attr := PackedVector3Array()
		var prev := _grid_coord(points[-1], axis) - cut
		for i in points.size():
			var dist := _grid_coord(points[i], axis) - cut
			if (prev < -GRID_EPS and dist > GRID_EPS) or (prev > GRID_EPS and dist < -GRID_EPS):
				var t := prev / (prev - dist)
				var crossing := points[i - 1].lerp(points[i], t)
				var attr := attributes[i - 1].lerp(attributes[i], t)
				left.append(crossing)
				right.append(crossing)
				left_attr.append(attr)
				right_attr.append(attr)
			if dist <= GRID_EPS:
				left.append(points[i])
				left_attr.append(attributes[i])
			if dist >= -GRID_EPS:
				right.append(points[i])
				right_attr.append(attributes[i])
			prev = dist
		project(left, left_attr, axis + 1)
		project(right, right_attr, axis if high > cut + 1.0 else axis + 1)
		return
	_append(points, attributes)


func _append(points: PackedVector3Array, attributes: PackedVector3Array) -> void:
	var base := vertices.size()
	for i in points.size():
		var p := points[i]
		p.y += _terrain.sample_height(p.x, p.z)
		vertices.append(p)
		uvs.append(Vector2(attributes[i].x, attributes[i].y))
		colors.append(Color(_tint, attributes[i].z))
		if i >= 2:
			var area := (points[i] - points[0]).cross(points[i - 1] - points[0]).y
			if absf(area) > 0.00001:
				indices.append(base)
				indices.append(base + (i - 1 if area > 0.0 else i))
				indices.append(base + (i if area > 0.0 else i - 1))


func _grid_coord(p: Vector3, axis: int) -> float:
	if axis == 0:
		return (p.x - _origin.x) / _cell.x
	if axis == 1:
		return (p.z - _origin.y) / _cell.y
	return (p.x - _origin.x) / _cell.x + (p.z - _origin.y) / _cell.y
