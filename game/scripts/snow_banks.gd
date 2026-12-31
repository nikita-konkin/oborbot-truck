extends Node3D
## Ploughed snow along the asphalt. One noisy bank mesh is repeated by the
## roadside in chunks, and breaks at crossings, yards and fuel stations.
##
## A bank is a heap, not a solid thing: nothing collides with it, and the wheels
## ask for its height to climb over. The plough leaves an opening every
## GAP_EVERY pieces for a driver who would rather not.

const MOUTH_M := 9.0
const DOOR_M := 8.0
const CELL_M := 20.0
const REACH_M := 11.0
const TIGHT_M := 3.5
const HALF_M := 6.0
const GAP_EVERY := 30
const GAP_PIECES := 3
const PIECE_M := 9.0
const CHUNK_M := 300.0
const SEEN_M := 380.0
const OFFSET_M := 2.0
const THREADS := 8
const ROADS := ["highway", "secondary"]
const PROFILE := [[-1.15, 0.0], [-0.72, 0.34], [-0.2, 0.52], [0.35, 0.44], [0.95, 0.16], [1.35, -0.04]]

var _world: WorldBuilder
var _roads: Array = []
var _found: Array[Array] = []
var _doors: Dictionary[Vector2i, bool] = {}
var _cells: Dictionary[Vector2i, Array] = {}


func _init(world: WorldBuilder, ways: PackedVector2Array) -> void:
	name = "SnowBanks"
	_world = world
	for i in range(0, ways.size(), 2):
		_open(ways[i], ways[i + 1])
	_roads = world.get_map_roads().filter(func(road: Dictionary) -> bool: return road.kind in ROADS)
	_found.resize(_roads.size())
	if _roads.is_empty():
		return
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(_plough, _roads.size(), THREADS, true, "Snow banks"))
	var chunks := {}
	for poses in _found:
		for pose: Transform3D in poses:
			chunks.get_or_add(Vector2i(floori(pose.origin.x / CHUNK_M), floori(pose.origin.z / CHUNK_M)), []).append(pose)
			_cells.get_or_add(Vector2i(floori(pose.origin.x / CELL_M), floori(pose.origin.z / CELL_M)), []).append(pose)
	var mesh := _bank()
	for key: Vector2i in chunks:
		_lay(mesh, chunks[key], Vector3((key.x + 0.5) * CHUNK_M, 0.0, (key.y + 0.5) * CHUNK_M))


# Where a vehicle can really be set down: clear of the snow and, between two
# banks, facing along the road.
func berth(spot: Vector3, yaw: float) -> Transform3D:
	var near := Transform3D.IDENTITY
	var gap := REACH_M
	var cell := Vector2i(floori(spot.x / CELL_M), floori(spot.z / CELL_M))
	for column in range(cell.x - 1, cell.x + 2):
		for row in range(cell.y - 1, cell.y + 2):
			for pose: Transform3D in _cells.get(Vector2i(column, row), []):
				var far := Vector2(pose.origin.x - spot.x, pose.origin.z - spot.z).length()
				if far < gap:
					gap = far
					near = pose
	if gap == REACH_M:
		return Transform3D(Basis(Vector3.UP, yaw), spot)
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var way := near.basis.z * signf(near.basis.z.dot(ahead) + 0.0001)
	var clear := spot
	if absf((spot - near.origin).dot(near.basis.x.normalized())) < TIGHT_M:
		clear = _world.nearest_road_point(spot)
		clear.y = _world.sample_height(clear.x, clear.z) + 0.4
	return Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), clear)


# The height of the snow over the ground at a spot (y) and the way it rises (x, z).
func heap(spot: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var flat := Vector2(spot.x, spot.z)
	var from := Vector2i(((flat - Vector2.ONE * HALF_M) / CELL_M).floor())
	var to := Vector2i(((flat + Vector2.ONE * HALF_M) / CELL_M).floor())
	for column in range(from.x, to.x + 1):
		for row in range(from.y, to.y + 1):
			for pose: Transform3D in _cells.get(Vector2i(column, row), []):
				var aside := Vector2(spot.x - pose.origin.x, spot.z - pose.origin.z)
				var out := Vector2(pose.basis.x.x, pose.basis.x.z)
				var run := Vector2(pose.basis.z.x, pose.basis.z.z)
				var across := aside.dot(out)
				var along := aside.dot(run) / run.length_squared()
				if across <= PROFILE[0][0] or across >= PROFILE[-1][0] or absf(along) > PIECE_M * 0.5:
					continue
				var k := 1
				while across > PROFILE[k][0]:
					k += 1
				var tall := pose.basis.y.length() * _taper(along)
				var rise: float = (PROFILE[k][1] - PROFILE[k - 1][1]) / (PROFILE[k][0] - PROFILE[k - 1][0])
				var height: float = (PROFILE[k - 1][1] + rise * (across - PROFILE[k - 1][0])) * tall
				if height > best.y:
					best = Vector3(out.x * rise * tall, height, out.y * rise * tall)
	return best


func trodden(x: float, z: float) -> bool:
	return _doors.has(Vector2i(floori(x / DOOR_M), floori(z / DOOR_M)))


func count() -> int:
	return _found.reduce(func(sum: int, poses: Array) -> int: return sum + poses.size(), 0)


func _plough(index: int) -> void:
	var poses := []
	var road: Dictionary = _roads[index]
	var strip: PackedVector3Array = _world._subdivide_strip(road.pts, PIECE_M)
	var gap: float = _world._road_half_width(road.kind) + OFFSET_M
	for i in range(1, strip.size()):
		var way := Vector3(strip[i].x - strip[i - 1].x, 0.0, strip[i].z - strip[i - 1].z)
		var length := way.length()
		if length < 2.0 or i % GAP_EVERY >= GAP_EVERY - GAP_PIECES:
			continue
		way /= length
		for side: float in [-1.0, 1.0]:
			var out := Vector3(-way.z, 0.0, way.x) * side
			var a := strip[i - 1] + out * gap
			var b := strip[i] + out * gap
			if _blocked(a) or _blocked(b) or _blocked((a + b) * 0.5) or _joined((a + b) * 0.5, out, way, gap):
				continue
			a.y = _world.sample_height(a.x, a.z)
			b.y = _world.sample_height(b.x, b.z)
			var along := b - a
			var tall := 0.75 + 0.5 * absf(sin(a.x * 0.37 + a.z * 0.21))
			var right := out
			var up := along.normalized().cross(right).normalized() * -side
			var forward := along * -side * 1.12 / PIECE_M
			poses.append(Transform3D(Basis(right, up * tall, forward), (a + b) * 0.5))
	_found[index] = poses


# A long truck needs room to swing, so the bank ends well before a side road
# and also opens across from it.
func _joined(spot: Vector3, out: Vector3, way: Vector3, gap: float) -> bool:
	var idx := _world._road_index
	for aside: float in [2.5, 6.0, -2.0 * gap - 2.5]:
		for along: float in [-MOUTH_M, -MOUTH_M / 3.0, MOUTH_M / 3.0, MOUTH_M]:
			var probe := spot + out * aside + way * along
			if idx.has_road(probe.x, probe.z, 1.0):
				return true
	return false


func _open(from: Vector2, to: Vector2) -> void:
	for step in ceili(from.distance_to(to) / DOOR_M) + 1:
		var cell := Vector2i((from.move_toward(to, step * DOOR_M) / DOOR_M).floor())
		for column in range(-1, 2):
			for row in range(-1, 2):
				_doors[cell + Vector2i(column, row)] = true


func _blocked(spot: Vector3) -> bool:
	return (trodden(spot.x, spot.z) or _world.sample_height(spot.x, spot.z) < 0.4 or _world.is_city(spot)
		or _world._near_any_poi(spot.x, spot.z, 24.0) or _world._road_index.has_road(spot.x, spot.z, 1.0))


func _lay(mesh: ArrayMesh, poses: Array, center: Vector3) -> void:
	var instance := PropBatch.batch(mesh, poses, center, SEEN_M)
	instance.visibility_range_end = SEEN_M
	instance.material_override = Surfaces.pack()
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _taper(along: float) -> float:
	return 1.0 - 0.45 * pow(absf(along) / (PIECE_M * 0.5), 4.0)


func _bank() -> ArrayMesh:
	var lumps := FastNoiseLite.new()
	lumps.seed = 41
	lumps.frequency = 0.35
	var steps := 9
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for row in steps + 1:
		var along := (float(row) / steps - 0.5) * PIECE_M
		var end := _taper(along)
		for point: Array in PROFILE:
			var bump := 1.0 + 0.55 * lumps.get_noise_2d(along * 2.0, point[0] * 3.0)
			st.set_uv(Vector2(point[0], along) * 0.3)
			st.add_vertex(Vector3(point[0] + 0.25 * lumps.get_noise_2d(along * 1.3, 9.0), point[1] * bump * end, along))
	var width := PROFILE.size()
	for row in steps:
		for k in width - 1:
			var i := row * width + k
			for corner: int in [i, i + 1, i + width, i + 1, i + width + 1, i + width]:
				st.add_index(corner)
	st.generate_normals()
	return st.commit()
