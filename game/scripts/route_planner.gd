class_name RoutePlanner
extends RefCounted

const CELL := 24.0
const STEP := 120.0
const GAP := 85.0
const COST := {"highway": 1.0, "dam": 1.0, "zsd": 1.0, "secondary": 1.15, "forest_trail": 1.55, "connector": 1.8}


class Edge:
	var cost: float
	var is_zsd: bool
	var is_link: bool

	func _init(length: float, kind: String) -> void:
		cost = length * float(COST.get(kind, 1.15))
		is_zsd = kind == "zsd"
		is_link = kind == "connector"


class RoadGraph extends AStar2D:
	var costs: Dictionary[int, float] = {}
	var zsd: Dictionary[int, bool] = {}
	var connectors: Dictionary[int, Vector2i] = {}

	func link(a: int, b: int, kind: String) -> void:
		if a == b:
			return
		var lo := mini(a, b)
		var hi := maxi(a, b)
		var key := (lo << 20) | hi
		var cost := get_point_position(a).distance_to(get_point_position(b)) * float(COST.get(kind, 1.15))
		if costs.has(key):
			if costs[key] <= cost:
				return
		else:
			connect_points(a, b)
		costs[key] = cost
		if kind == "zsd":
			zsd[key] = true
		else:
			zsd.erase(key)
		if kind == "connector":
			connectors[key] = Vector2i(lo, hi)
		else:
			connectors.erase(key)

	func links() -> PackedVector2Array:
		var ends := PackedVector2Array()
		for pair: Vector2i in connectors.values():
			if has_point(pair.x) and has_point(pair.y):
				ends.append(get_point_position(pair.x))
				ends.append(get_point_position(pair.y))
		return ends

	func _compute_cost(a: int, b: int) -> float:
		var key := (a << 20) | b if a < b else (b << 20) | a
		return costs[key]

	func _filter_neighbor(a: int, b: int) -> bool:
		var key := (a << 20) | b if a < b else (b << 20) | a
		return zsd.has(key)


var _graph := RoadGraph.new()
var _zsd_interior := PackedInt64Array()
var _yards := PackedInt64Array()
var _seams: Array[PackedVector2Array] = []
var _next_id := 0
var _cell: float
var _step: float
var _kinds: Array
var _interior := Rect2()


func _init(cell := CELL, step := STEP, kinds := []) -> void:
	_cell = cell
	_step = step
	_kinds = kinds


func build_graph(world: WorldBuilder) -> void:
	_interior = world.interior
	_graph = RoadGraph.new()
	_next_id = 0
	_zsd_interior.clear()
	_yards.clear()
	_seams.clear()
	var cells := {}
	var toll_roads: Array[Array] = []
	for road: Dictionary in world.get_map_roads():
		var pts: Array = road.pts
		if pts.size() < 2 or not (_kinds.is_empty() or road.kind in _kinds):
			continue
		if road.kind == "zsd":
			toll_roads.append(pts)
		else:
			_add_road(pts, road.kind, cells, world.city.covers)
	if node_count() == 0:
		return
	_seams = _seams.filter(func(seam: PackedVector2Array) -> bool: return world._road_kind_at((seam[0].x + seam[1].x) * 0.5, (seam[0].y + seam[1].y) * 0.5).is_empty())
	_bridge_gaps()
	# Ignore isolated road fragments that would strand nearest-point searches.
	var components := _components()
	var sizes := {}
	for id in components:
		sizes[id] = sizes.get(id, 0) + 1
	var largest: int = sizes.values().max()
	for id in _graph.get_point_ids():
		if sizes[components[id]] < largest:
			_graph.remove_point(id)

	var roads := _graph.get_point_ids()
	var hubs := {}
	for pid in world.pois:
		if pid == "zsd_span":
			continue
		var pos := world.poi_position(pid)
		var point := Vector2(pos.x, pos.z)
		if not _interior.has_point(point):
			continue
		var hub := _add_point(point)
		hubs[point] = hub
		_yards.append(hub)
		var nearest := -1
		var second := -1
		var best := INF
		var runner_up := INF
		for id in roads:
			var d := point.distance_squared_to(_graph.get_point_position(id))
			if d < best:
				second = nearest
				runner_up = best
				nearest = id
				best = d
			elif d < runner_up:
				second = id
				runner_up = d
		_graph.link(hub, nearest, "connector")
		if second >= 0:
			_graph.link(hub, second, "connector")

	# The elevated toll road meets the local network only at its gates.
	for pts in toll_roads:
		var gates := {}
		for raw in [pts.front(), pts.back()]:
			var point := Vector2(raw[0], raw[2])
			gates[Vector2i((point / _cell).floor())] = hubs.get(point, _graph.get_closest_point(point))
		_add_road(pts, "zsd", gates)


func _add_point(point: Vector2) -> int:
	var id := _next_id
	_next_id += 1
	_graph.add_point(id, point)
	return id


func _add_road(pts: Array, kind: String, cells: Dictionary, closed := Callable()) -> void:
	var previous := Vector2(pts[0][0], pts[0][2])
	var first := _next_id
	var last := -1
	for raw in pts:
		var end := Vector2(raw[0], raw[2])
		var steps := maxi(1, ceili(previous.distance_to(end) / _step))
		for i in range(1, steps + 1):
			var point := previous.lerp(end, float(i) / steps)
			if closed.is_valid() and closed.call(Vector3(point.x, 0.0, point.y)):
				last = -1
				continue
			var key := Vector2i((point / _cell).floor())
			if not cells.has(key):
				cells[key] = _add_point(point)
				if kind == "zsd":
					_zsd_interior.append(cells[key])
			elif cells[key] < first and kind != "zsd":
				_seams.append(PackedVector2Array([_graph.get_point_position(cells[key]), point]))
			var id: int = cells[key]
			if last >= 0:
				_graph.link(last, id, kind)
			last = id
		previous = end


# Before pruning, point IDs form a dense range. Label each connected component.
func _components() -> PackedInt32Array:
	var labels := PackedInt32Array()
	labels.resize(_next_id)
	labels.fill(-1)
	var stack: Array[int] = []
	for root in _next_id:
		if labels[root] >= 0:
			continue
		stack.append(root)
		labels[root] = root
		while not stack.is_empty():
			var id: int = stack.pop_back()
			for other in _graph.get_point_connections(id):
				if labels[other] == -1:
					labels[other] = root
					stack.append(other)
	return labels


func _bridge_gaps() -> void:
	var labels := _components()
	var buckets := {}
	var pairs := {}
	var distances := {}
	# Keep only the shortest crossing per component pair, never cut corners
	# between two nearby bends of the same road.
	for a in _next_id:
		var p := _graph.get_point_position(a)
		var cell := Vector2i((p / GAP).floor())
		for x in range(cell.x - 1, cell.x + 2):
			for y in range(cell.y - 1, cell.y + 2):
				for b: int in buckets.get(Vector2i(x, y), []):
					if labels[a] == labels[b]:
						continue
					var d := p.distance_squared_to(_graph.get_point_position(b))
					if d > GAP * GAP:
						continue
					var key := Vector2i(mini(labels[a], labels[b]), maxi(labels[a], labels[b]))
					if d < distances.get(key, INF):
						distances[key] = d
						pairs[key] = Vector2i(a, b)
		buckets.get_or_add(cell, []).append(a)
	for pair: Vector2i in pairs.values():
		_graph.link(pair.x, pair.y, "connector")


# Pairs of ends where a route leaves the drawn roads and needs a free way. Two
# roads that pass close by share a point, so a route may also cross between them.
func links() -> PackedVector2Array:
	var ends := _graph.links()
	for seam in _seams:
		ends.append_array(seam)
	return ends


func node_count() -> int:
	return _graph.get_point_count()


func compute_route(from_pos: Vector3, to_pos: Vector3, allow_zsd: bool = false) -> PackedVector2Array:
	var start := Vector2(from_pos.x, from_pos.z)
	var end := Vector2(to_pos.x, to_pos.z)
	if _interior.has_area() and (not _interior.has_point(start) or not _interior.has_point(end)):
		return PackedVector2Array()
	var result := PackedVector2Array([start])
	if start != end and node_count() > 0:
		var filter := not allow_zsd and not _graph.zsd.is_empty()
		_graph.neighbor_filter_enabled = filter
		for id in _zsd_interior:
			_graph.set_point_disabled(id, not allow_zsd)
		# A yard centre is often a building. Leave by the road, not through it.
		_enable_yards(false)
		var a := _graph.get_closest_point(start)
		_enable_yards(true)
		var b := _graph.get_closest_point(end)
		# AStar2D's default Euclidean estimate is admissible for all weights.
		for point in _graph.get_point_path(a, b):
			if point != result[-1]:
				result.append(point)
	if end != result[-1] or result.size() == 1:
		result.append(end)
	return result


func _enable_yards(open: bool) -> void:
	for id in _yards:
		_graph.set_point_disabled(id, not open)


static func route_length_m(points: PackedVector2Array) -> float:
	var length := 0.0
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
	return length
