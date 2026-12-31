class_name RoadIndex
extends RefCounted
## Tells which road, if any, covers a point of the map.
##
## Segments are filed into small cells, so a lookup touches only a few of them.
## A segment is filed up to MARGIN metres beyond its edge, which is also the
## widest margin a lookup may ask for.

const CELL := 10.0
const MARGIN := 1.0

var _ax := PackedFloat32Array()
var _az := PackedFloat32Array()
var _dx := PackedFloat32Array()
var _dz := PackedFloat32Array()
var _inv := PackedFloat32Array()
var _widths := PackedFloat32Array()
var _kinds := PackedStringArray()
var _cells: Dictionary[Vector2i, PackedInt32Array] = {}


func _init(segments: Array, width: Callable) -> void:
	var n := segments.size()
	_ax.resize(n)
	_az.resize(n)
	_dx.resize(n)
	_dz.resize(n)
	_inv.resize(n)
	_widths.resize(n)
	_kinds.resize(n)
	for index in n:
		var seg: Dictionary = segments[index]
		var a: Vector3 = seg.a
		var b: Vector3 = seg.b
		var dx := b.x - a.x
		var dz := b.z - a.z
		var l2 := dx * dx + dz * dz
		_ax[index] = a.x
		_az[index] = a.z
		_dx[index] = dx
		_dz[index] = dz
		_inv[index] = 1.0 / l2 if l2 >= 0.0001 else 0.0
		_widths[index] = float(width.call(seg.kind))
		_kinds[index] = String(seg.kind)
		_file(index, a.x, a.z, b.x, b.z)


func kind(x: float, z: float, margin := 0.0) -> String:
	assert(margin <= MARGIN, "Road lookup margin is wider than the index")
	var list: Variant = _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)))
	if list == null:
		return ""
	var best := INF
	var found := ""
	for index: int in list as PackedInt32Array:
		var lim := _widths[index] + margin
		var px := x - _ax[index]
		var pz := z - _az[index]
		var inv := _inv[index]
		var d2 := px * px + pz * pz
		if inv > 0.0:
			var t := clampf((px * _dx[index] + pz * _dz[index]) * inv, 0.0, 1.0)
			var ex := px - _dx[index] * t
			var ez := pz - _dz[index] * t
			d2 = ex * ex + ez * ez
		if d2 < best and d2 <= lim * lim:
			best = d2
			found = _kinds[index]
	return found


func has_road(x: float, z: float, margin := 0.0) -> bool:
	assert(margin <= MARGIN, "Road lookup margin is wider than the index")
	var list: Variant = _cells.get(Vector2i(floori(x / CELL), floori(z / CELL)))
	if list == null:
		return false
	for index: int in list as PackedInt32Array:
		var lim := _widths[index] + margin
		var px := x - _ax[index]
		var pz := z - _az[index]
		var inv := _inv[index]
		var d2 := px * px + pz * pz
		if inv > 0.0:
			var t := clampf((px * _dx[index] + pz * _dz[index]) * inv, 0.0, 1.0)
			var ex := px - _dx[index] * t
			var ez := pz - _dz[index] * t
			d2 = ex * ex + ez * ez
		if d2 <= lim * lim:
			return true
	return false


func _file(index: int, ax: float, az: float, bx: float, bz: float) -> void:
	var pad := _widths[index] + MARGIN
	var low := _cell(minf(ax, bx) - pad, minf(az, bz) - pad)
	var high := _cell(maxf(ax, bx) + pad, maxf(az, bz) + pad)
	for column in range(low.x, high.x + 1):
		for row in range(low.y, high.y + 1):
			var key := Vector2i(column, row)
			var arr: PackedInt32Array = _cells.get(key, PackedInt32Array())
			arr.append(index)
			_cells[key] = arr


func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))
