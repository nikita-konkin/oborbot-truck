class_name WorldBuilder
extends Node3D
## WorldBuilder loads the pre-exported Sector 1 geodata and assembles the
## playable world: real terrain + collider, road ribbons, streetlights, the
## 450 real buildings and ~1200 pines, the 2033 landmarks (garage, AZS №14,
## KPP «Лахта», dam DPS post, open-ice relief, closed Megalopolis), the
## eternal December night and the falling snow, then spawns the rovers.

const EMPTY_SEGMENTS := []
const WORLD_LAYER := 1
const KRONSTADT_GARAGE_NAME := "Кронштадт — гараж .122"
const KRONSTADT_SERVICE_RADIUS := 9.0
const KRONSTADT_SERVICE_OFFSET := Vector3(-32.0, 0.0, -32.0)
const DRIFT_SINK := 0.12
const TRODDEN_M := 0.12
const DEEP_FIELD_M := 0.35
const HUBS := ["sestroretsk_garage", "sestroretsk_azs", "kpp_lakhta", "kpp_strelna", "zelenogorsk", "kronstadt", "bronka", "peterhof", "gsk_u_deda"]
const RUT_TEXELS := 128
const RUT_OFFSET := 0.085
const LAND_DRIFT_TRIES := 700
const SnowBanks := preload("res://scripts/snow_banks.gd")
const SnowLine := preload("res://scripts/snow_line.gd")
const FuelPost := preload("res://scripts/fuel_post.gd")
const RoadSurface := preload("res://scripts/road_surface.gd")
const RouteProps := preload("res://scripts/route_props.gd")
const RoadIndex := preload("res://scripts/road_index.gd")
const Viaduct := preload("res://scripts/viaduct.gd")
const CityZone := preload("res://scripts/city_zone.gd")
const TownLights := preload("res://scripts/town_lights.gd")
const ICE_LEVEL := 0.008
const PLAZA_LANE_M := 3.9

var passage := preload("res://scripts/passage.gd").new()
var spawn_pos: Vector3 = Vector3.ZERO

var terrain_grid_size: int = 129
var terrain_x_min: float = 0.0
var terrain_x_max: float = 0.0
var terrain_z_min: float = 0.0
var terrain_z_max: float = 0.0
var heights: PackedFloat32Array = PackedFloat32Array()
var interior := Rect2()

var snow: GPUParticles3D = null
var follow_target: Node3D = null

var _roads: Array = []
var viaduct: Viaduct
var _junctions: Array = []
var _buildings: Array = []
var _forest_trees: Array = []
var _tree_density_grid: Dictionary = {}
var pois: Dictionary = {}
var _pumps: Dictionary[String, Vector2] = {}
var _winch_anchors: Array[Vector3] = []
var streetlight_positions: Array[Vector3] = []
var couriers: Array[RoverAgent] = []
var _rovers: Array[Node3D] = []
var _agents: Array[RoverAgent] = []

var _road_segments: Array = []
var _road_grid: Dictionary = {}
var _starts := PackedVector2Array()
var _ends := PackedVector2Array()
var _widths := PackedFloat64Array()
var _road_index: RoadIndex
var city := CityZone.new()
var _grid_cell_size := 70.0
var placed_building_centers: Array[Vector4] = []
var tree_spots: Array[Vector3] = []
var _houses: Array[Dictionary] = []
var dps_post_position: Vector3 = Vector3.ZERO

const DRIFT_CELL := 96.0
var _drifts := {}
var snowdrift_centers: Array[Vector3] = []
var snowdrift_radii: Array[float] = []
var snowdrift_depths: Array[float] = []
var banks: SnowBanks = null
var _wind := FastNoiseLite.new()
var thin_ice_centers: Array[Vector3] = []
var thin_ice_radii: Array[float] = []

var _rng := RandomNumberGenerator.new()

var _dps_dish: Node3D = null
var _dps_spot: SpotLight3D = null
var capital: Megalopolis
var towns: TownLights
var _ice: ShaderMaterial
var _day := 0.0
var _spire_beacon: OmniLight3D = null
var sites := BaySites.new()
var plaza: Node3D
var _zsd_barriers: Array[Node3D] = []
var _zsd_lights: Array[MeshInstance3D] = []
var _zsd_is_open: bool = false
var _sky_material: ProceduralSkyMaterial = null
var _env: Environment = null
var _moon: DirectionalLight3D = null
var _time: float = 0.0


func _ready() -> void:
	_rng.seed = 2033
	load_data()
	build_world()


func load_data() -> void:
	var terrain: Dictionary = _load_json("res://data/sector1_terrain.json")
	terrain_grid_size = int(terrain.get("grid_size", 129))
	terrain_x_min = float(terrain.get("x_min", 0.0))
	terrain_x_max = float(terrain.get("x_max", 0.0))
	terrain_z_min = float(terrain.get("z_min", 0.0))
	terrain_z_max = float(terrain.get("z_max", 0.0))
	interior = Rect2(terrain_x_min, terrain_z_min, terrain_x_max - terrain_x_min, terrain_z_max - terrain_z_min).grow(-SnowLine.INSET)
	heights = PackedFloat32Array()
	for value in terrain.get("heights", []):
		heights.append(float(value))

	passage.grade(self)
	var roads_data: Dictionary = _load_json("res://data/sector1_roads.json")
	_roads = roads_data.get("roads", [])
	for road: Dictionary in _roads:
		if road.kind == "zsd":
			viaduct = Viaduct.new(self, road.pts)
	_junctions = roads_data.get("junctions", [])

	var buildings_data: Dictionary = _load_json("res://data/sector1_buildings.json")
	_buildings = buildings_data.get("buildings", [])

	var pois_data: Dictionary = _load_json("res://data/sector1_pois.json")
	_pumps.clear()
	for poi: Dictionary in pois_data.get("pois", []):
		var id := String(poi.get("id", ""))
		pois[id] = poi
		if poi.has("fuel"):
			var pump := poi_position(id)
			_pumps[id] = Vector2(pump.x, pump.z)

	if FileAccess.file_exists("res://data/sector1_forests.json"):
		var forests_data: Dictionary = _load_json("res://data/sector1_forests.json")
		_forest_trees = forests_data.get("trees", [])

	_wind.seed = 2033
	_wind.frequency = 0.0018
	_build_road_index()
	_generate_ice_zones()
	_index_drifts()
	spawn_pos = Vector3(0.0, sample_height(0.0, 14.0) + 0.25, 14.0)


func build_world() -> void:
	_winch_anchors.clear()
	_build_terrain()
	_build_roads()
	_build_streetlights()
	_build_buildings()
	_generate_land_drifts()
	_index_drifts()
	_build_winter_markers()
	_build_trees()
	_build_landmarks()
	var line := SnowLine.new()
	add_child(line)
	line.build(self)
	_build_environment()
	_build_snow()
	_spawn_rovers()


func forest_density_at(pos: Vector3) -> float:
	var cx := floori(pos.x / 120.0)
	var cz := floori(pos.z / 120.0)
	var total := 0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			total += int(_tree_density_grid.get(Vector2i(cx + dx, cz + dz), 0))
	return clampf(float(total) / 28.0, 0.0, 1.0)


func get_winch_anchors(near: Vector3, max_dist: float) -> Array[Vector3]:
	var max_sq := max_dist * max_dist
	var pairs: Array = []
	for pt in _winch_anchors:
		var d2 := near.distance_squared_to(pt)
		if d2 <= max_sq and interior.has_point(Vector2(pt.x, pt.z)):
			pairs.append([d2, pt])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	var out: Array[Vector3] = []
	var limit := mini(pairs.size(), 24)
	for i in limit:
		out.append(pairs[i][1] as Vector3)
	return out


func get_map_roads() -> Array:
	return _roads


func get_map_buildings() -> Array:
	return _buildings


func get_rover_positions() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for r in _rovers:
		if r != null and is_instance_valid(r):
			out.append(r.global_position)
	return out


func get_rover_agents() -> Array[RoverAgent]:
	return _agents.duplicate()


# --------------------------------------------------------------------------
# Heightfield sampling
# --------------------------------------------------------------------------

func _height_at(row: int, col: int) -> float:
	row = clampi(row, 0, terrain_grid_size - 1)
	col = clampi(col, 0, terrain_grid_size - 1)
	return heights[row * terrain_grid_size + col]


func sample_height(x: float, z: float) -> float:
	var dx: float = (terrain_x_max - terrain_x_min) / float(terrain_grid_size - 1)
	var dz: float = (terrain_z_max - terrain_z_min) / float(terrain_grid_size - 1)
	var col_f: float = (x - terrain_x_min) / dx
	var row_f: float = (z - terrain_z_min) / dz
	col_f = clampf(col_f, 0.0, float(terrain_grid_size - 1))
	row_f = clampf(row_f, 0.0, float(terrain_grid_size - 1))
	var col0 := int(floor(col_f))
	var row0 := int(floor(row_f))
	var col1 := mini(col0 + 1, terrain_grid_size - 1)
	var row1 := mini(row0 + 1, terrain_grid_size - 1)
	var tx := col_f - float(col0)
	var tz := row_f - float(row0)
	var top := row0 * terrain_grid_size
	var bottom := row1 * terrain_grid_size
	var h00 := heights[top + col0]
	var h10 := heights[top + col1]
	var h01 := heights[bottom + col0]
	var h11 := heights[bottom + col1]
	# Exact barycentric interpolation matching terrain triangles (a,b,c) and (b,d,c).
	var height: float
	if tx + tz <= 1.0:
		height = h00 + (h10 - h00) * tx + (h01 - h00) * tz
	else:
		height = h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)
	return 0.0 if height < 0 and not passage.below(x, z) else height


func poi_position(id: String) -> Vector3:
	var poi: Dictionary = pois.get(id, {})
	return Vector3(float(poi.get("x", 0.0)), 0.0, float(poi.get("z", 0.0)))


func above_ground(pos: Vector3, lift: float) -> Vector3:
	return Vector3(pos.x, sample_height(pos.x, pos.z) + lift, pos.z)


func fuel_station_near(pos: Vector3) -> String:
	var point := Vector2(pos.x, pos.z)
	for id: String in _pumps:
		if point.distance_squared_to(_pumps[id]) < FuelPost.REACH_M * FuelPost.REACH_M:
			return id
	return ""


func snow_depth(x: float, z: float) -> float:
	return maxf(_drift_depth(x, z), snow_field(x, z))


# Untouched snow lies everywhere on land and grows deeper away from the roads.
# Yards and the ways to them are trodden, and the wind keeps the ice bare.
func snow_field(x: float, z: float) -> float:
	var edge: float = road_clearance_info(x, z).edge_dist
	if edge <= 0.0 or sample_height(x, z) <= 0.05 or _at_hub(x, z):
		return 0.0
	if banks != null and banks.trodden(x, z):
		return TRODDEN_M
	return lerpf(TRODDEN_M, open_field(x, z), smoothstep(3.0, 24.0, edge))


func open_field(x: float, z: float) -> float:
	return lerpf(0.2, 0.8, smoothstep(-0.4, 0.4, _wind.get_noise_2d(x, z)))


func is_yard(pos: Vector3) -> bool:
	return _at_hub(pos.x, pos.z)


func _at_hub(x: float, z: float) -> bool:
	for id: String in HUBS:
		var spot := poi_position(id)
		if Vector2(spot.x - x, spot.z - z).length() < 34.0:
			return true
	return false


func _index_drifts() -> void:
	_drifts.clear()
	for i in snowdrift_centers.size():
		var center := snowdrift_centers[i]
		var radius := snowdrift_radii[i]
		for x in range(floori((center.x - radius) / DRIFT_CELL), floori((center.x + radius) / DRIFT_CELL) + 1):
			for z in range(floori((center.z - radius) / DRIFT_CELL), floori((center.z + radius) / DRIFT_CELL) + 1):
				_drifts.get_or_add(Vector2i(x, z), []).append(i)


func _drift_depth(x: float, z: float) -> float:
	var deepest := 0.0
	for i: int in _drifts.get(Vector2i(floori(x / DRIFT_CELL), floori(z / DRIFT_CELL)), EMPTY_SEGMENTS):
		var c := snowdrift_centers[i]
		var part := Vector2(c.x - x, c.z - z).length_squared() / (snowdrift_radii[i] * snowdrift_radii[i])
		if part < 1.0:
			deepest = maxf(deepest, (snowdrift_depths[i] + DRIFT_SINK) * sqrt(1.0 - part) - DRIFT_SINK)
	return deepest


func kronstadt_service_position() -> Vector3:
	var pos := poi_position("kronstadt") + KRONSTADT_SERVICE_OFFSET
	pos.y = sample_height(pos.x, pos.z)
	return pos


func sample_surface(x: float, z: float, level := 0.0) -> String:
	var road_kind: String = _road_kind_at(x, z, 0.0, level)
	if not road_kind.is_empty():
		return "FOREST_TRAIL" if road_kind == "forest_trail" else "HIGHWAY"
	if _at_hub(x, z):
		return "HIGHWAY"
	if _drift_depth(x, z) > 0.0:
		return "SNOWDRIFT"
	var h := sample_height(x, z)
	if h <= 0.05:
		for i in thin_ice_centers.size():
			var c: Vector3 = thin_ice_centers[i]
			if Vector2(c.x - x, c.z - z).length() < thin_ice_radii[i]:
				return "THIN_ICE"
		return "OPEN_ICE"
	return "SNOWDRIFT" if snow_field(x, z) >= DEEP_FIELD_M else "SNOW"


# --------------------------------------------------------------------------
# Road index
# --------------------------------------------------------------------------

func _subdivide_strip(pts: Array, max_seg_len: float = 20.0, smooth := true) -> PackedVector3Array:
	var raw := PackedVector3Array()
	if pts.size() < 2:
		return raw
	for i in pts.size():
		var p: Array = pts[i]
		var v := Vector3(float(p[0]), float(p[1]), float(p[2]))
		if raw.is_empty() or Vector2(v.x - raw[raw.size() - 1].x, v.z - raw[raw.size() - 1].z).length_squared() > 0.25:
			raw.append(v)
	if raw.size() < 2:
		return raw
	# 2 passes of Chaikin corner-cutting smooth all angular OSM polyline kinks into organic curves while pinning endpoints.
	var smoothed := raw
	if smooth and smoothed.size() >= 3:
		for _pass in 2:
			var next_pts := PackedVector3Array()
			next_pts.append(smoothed[0])
			for i in range(smoothed.size() - 1):
				var a := smoothed[i]
				var b := smoothed[i + 1]
				if i > 0:
					next_pts.append(a.lerp(b, 0.25))
				if i < smoothed.size() - 2:
					next_pts.append(a.lerp(b, 0.75))
			next_pts.append(smoothed[smoothed.size() - 1])
			smoothed = next_pts
	var out := PackedVector3Array()
	for i in range(smoothed.size() - 1):
		var a := smoothed[i]
		var b := smoothed[i + 1]
		var dist := Vector2(b.x - a.x, b.z - a.z).length()
		var steps := maxi(1, int(ceil(dist / max_seg_len)))
		for s in steps:
			out.append(a.lerp(b, float(s) / float(steps)))
	out.append(smoothed[smoothed.size() - 1])
	return out


func _build_road_index() -> void:
	_road_segments = []
	_road_grid = {}
	_starts.clear()
	_ends.clear()
	_widths.clear()
	for road_data: Dictionary in _roads:
		var kind: String = String(road_data.get("kind", "secondary"))
		var pts: Array = road_data.get("pts", [])
		var strip := _subdivide_strip(pts, 24.0, kind != "zsd")
		var pad: float = _road_half_width(kind) + 1.0
		for i in range(strip.size() - 1):
			var a: Vector3 = strip[i]
			var b: Vector3 = strip[i + 1]
			var seg := {
				"a": a,
				"b": b,
				"kind": kind,
				"closed": city.covers(a) or city.covers(b),
			}
			var index: int = _road_segments.size()
			_road_segments.append(seg)
			_starts.append(Vector2(a.x, a.z))
			_ends.append(Vector2(b.x, b.z))
			_widths.append(_road_half_width(kind))
			var cx0 := floori((minf(a.x, b.x) - pad - terrain_x_min) / _grid_cell_size)
			var cx1 := floori((maxf(a.x, b.x) + pad - terrain_x_min) / _grid_cell_size)
			var cz0 := floori((minf(a.z, b.z) - pad - terrain_z_min) / _grid_cell_size)
			var cz1 := floori((maxf(a.z, b.z) + pad - terrain_z_min) / _grid_cell_size)
			for cx in range(cx0, cx1 + 1):
				for cz in range(cz0, cz1 + 1):
					var key := Vector2i(cx, cz)
					if not _road_grid.has(key):
						_road_grid[key] = []
					_road_grid[key].append(index)
	_road_index = RoadIndex.new(_road_segments, _road_half_width)


func nearest_road_point(pos: Vector3, crossing := false) -> Vector3:
	var p := Vector2(pos.x, pos.z)
	var toll := _zsd_is_open and (crossing or not viaduct.below(pos, sample_height(pos.x, pos.z)))
	var cell := Vector2i(((p - Vector2(terrain_x_min, terrain_z_min)) / _grid_cell_size).floor())
	var best := p
	var best_sq := INF
	var max_ring := 20
	for ring in range(0, max_ring + 1):
		if ring > 0:
			var min_ring_d := maxf(0.0, float(ring - 1) * _grid_cell_size)
			if best_sq <= min_ring_d * min_ring_d:
				break
		for dx in range(-ring, ring + 1):
			for dz in range(-ring, ring + 1):
				if ring > 0 and absi(dx) != ring and absi(dz) != ring:
					continue
				var indices: Array = _road_grid.get(cell + Vector2i(dx, dz), EMPTY_SEGMENTS)
				for index: int in indices:
					var seg: Dictionary = _road_segments[index]
					if seg.closed:
						continue
					if seg.kind == "zsd":
						if not toll:
							continue
					elif seg.kind not in ["highway", "dam", "secondary", "forest_trail"]:
						continue
					var a := Vector2(seg.a.x, seg.a.z)
					var b := Vector2(seg.b.x, seg.b.z)
					var point := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
					var dist_sq := p.distance_squared_to(point)
					if dist_sq < best_sq:
						best_sq = dist_sq
						best = point
	if best_sq == INF:
		for seg: Dictionary in _road_segments:
			if seg.closed or seg.kind == "zsd" and not toll:
				continue
			var a := Vector2(seg.a.x, seg.a.z)
			var b := Vector2(seg.b.x, seg.b.z)
			var point := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
			var dist_sq := p.distance_squared_to(point)
			if dist_sq < best_sq:
				best_sq = dist_sq
				best = point
	var level := sample_height(best.x, best.y)
	if toll and _road_index.kind(best.x, best.y) == "zsd":
		level = viaduct.height(best.x, best.y, level)
	return Vector3(best.x, level, best.y)


func distance_to_nearest_road(pos: Vector3) -> float:
	var offset := nearest_road_point(pos) - pos
	return Vector2(offset.x, offset.z).length()


func road_clearance_info(x: float, z: float) -> Dictionary:
	var p := Vector2(x, z)
	var cx := floori((x - terrain_x_min) / _grid_cell_size)
	var cz := floori((z - terrain_z_min) / _grid_cell_size)
	var best_edge := INF
	var best_center := INF
	var best_pt := p
	var best_tan := Vector2(1.0, 0.0)
	var best_hw := 5.0
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var indices: Array = _road_grid.get(Vector2i(cx + dx, cz + dz), EMPTY_SEGMENTS)
			for index: int in indices:
				var a := _starts[index]
				var b := _ends[index]
				var pt := Geometry2D.get_closest_point_to_segment(p, a, b) if a != b else a
				var d := p.distance_to(pt)
				var hw := _widths[index]
				var edge := d - hw
				if edge < best_edge:
					best_edge = edge
					best_center = d
					best_pt = pt
					best_hw = hw
					var ab := b - a
					if ab.length_squared() > 0.001:
						best_tan = ab.normalized()
	return {
		"edge_dist": best_edge,
		"center_dist": best_center,
		"nearest": best_pt,
		"tangent": best_tan,
		"half_w": best_hw,
	}


func find_roadside_spot(origin: Vector3, min_edge_clearance: float, min_origin_dist: float = 0.0) -> Vector3:
	var info := road_clearance_info(origin.x, origin.z)
	var base_pt: Vector2 = info.nearest if float(info.center_dist) < 40.0 else Vector2(origin.x, origin.z)
	var tang: Vector2 = info.tangent
	var normal := Vector2(-tang.y, tang.x)
	var hw: float = float(info.half_w)
	var candidates: Array[Vector2] = []
	for extra in [1.2, 4.5, 9.0, 15.0]:
		var dist := maxf(hw + min_edge_clearance + extra, min_origin_dist)
		candidates.append(base_pt + normal * dist)
		candidates.append(base_pt - normal * dist)
	for r in [maxf(12.0, min_origin_dist), maxf(18.0, min_origin_dist + 4.0), maxf(26.0, min_origin_dist + 10.0)]:
		for k in 16:
			var ang := float(k) * TAU / 16.0
			candidates.append(Vector2(origin.x, origin.z) + Vector2(cos(ang), sin(ang)) * r)
	var best := Vector2(origin.x, origin.z) + normal * (hw + min_edge_clearance + 2.0)
	var best_score := INF
	for c in candidates:
		var c_info := road_clearance_info(c.x, c.y)
		if float(c_info.edge_dist) < min_edge_clearance:
			continue
		if min_origin_dist > 0.0 and c.distance_to(Vector2(origin.x, origin.z)) < min_origin_dist - 0.5:
			continue
		var score := c.distance_to(Vector2(origin.x, origin.z)) + (18.0 if sample_height(c.x, c.y) < 0.15 else 0.0)
		if score < best_score:
			best_score = score
			best = c
	return Vector3(best.x, sample_height(best.x, best.y), best.y)


func _near_any_poi(x: float, z: float, radius: float) -> bool:
	var r2 := radius * radius
	for poi_val in pois.values():
		var poi: Dictionary = poi_val
		var dx := x - float(poi.get("x", 0.0))
		var dz := z - float(poi.get("z", 0.0))
		if dx * dx + dz * dz < r2:
			return true
	return false


func _road_kind_at(x: float, z: float, margin := 0.0, level := 0.0) -> String:
	var kind := _road_index.kind(x, z, margin)
	if kind == "zsd" and viaduct.below(Vector3(x, level, z), sample_height(x, z)):
		return ""
	return kind


func _road_half_width(kind: String) -> float:
	match kind:
		"highway":
			return 5.0
		"zsd":
			return 7.2
		"dam":
			return 6.0
		"forest_trail":
			return 2.6
		_:
			return 4.0


# Traffic has no suspension rays. Match the road's height, pitch and cross slope
# using the same terrain and layer offsets as the player vehicle.
func road_transform(pos: Vector3, forward: Vector3) -> Transform3D:
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	var side := forward.cross(Vector3.UP)
	var front := pos + forward * 1.8
	var back := pos - forward * 1.8
	forward.y = (sample_height(front.x, front.z) - sample_height(back.x, back.z)) / 3.6
	side.y = (sample_height(pos.x + side.x, pos.z + side.z) - sample_height(pos.x - side.x, pos.z - side.z)) * 0.5
	var kind := _road_kind_at(pos.x, pos.z)
	pos.y = sample_height(pos.x, pos.z)
	if not kind.is_empty():
		pos.y += _road_layer_raise(kind)
	if pos.y < ICE_LEVEL and not passage.below(pos.x, pos.z):
		pos.y = ICE_LEVEL
	return Transform3D(Basis.looking_at(forward, side.cross(forward).normalized()), pos)


# --------------------------------------------------------------------------
# Ice zones (deterministic)
# --------------------------------------------------------------------------

func _generate_ice_zones() -> void:
	snowdrift_centers = []
	snowdrift_radii = []
	snowdrift_depths = []
	thin_ice_centers = []
	thin_ice_radii = []
	# Full frozen Neva Bay open-ice relief (keep initial sector1 cluster plus bay-wide zones).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7781
	for i in 85:
		var x := rng.randf_range(-4600.0, 2200.0) if i >= 40 else rng.randf_range(-1400.0, -400.0)
		var z := rng.randf_range(300.0, 6800.0) if i >= 40 else rng.randf_range(300.0, 2200.0)
		if sample_height(x, z) > 0.5:
			continue
		snowdrift_centers.append(Vector3(x, 0.0, z))
		snowdrift_radii.append(rng.randf_range(9.0, 22.0))
		snowdrift_depths.append(0.4 + 0.9 * fposmod(i * 0.618, 1.0))
	for i in 55:
		var x := rng.randf_range(-4600.0, 2200.0) if i >= 26 else rng.randf_range(-1400.0, -400.0)
		var z := rng.randf_range(300.0, 6800.0) if i >= 26 else rng.randf_range(300.0, 2200.0)
		if sample_height(x, z) > 0.5:
			continue
		thin_ice_centers.append(Vector3(x, 0.0, z))
		thin_ice_radii.append(rng.randf_range(8.0, 18.0))


# Wind packs snow in open land beside the roads. A drift never covers a road,
# a yard or a house, so it is always the driver's own shortcut.
func _generate_land_drifts() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	for i in LAND_DRIFT_TRIES:
		var road: Dictionary = _road_segments[rng.randi() % _road_segments.size()]
		var radius := rng.randf_range(7.0, 17.0)
		var spot: Vector3 = road.a + Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(20.0, 60.0)
		if sample_height(spot.x, spot.z) < 0.6 or road.closed or is_city(spot):
			continue
		if float(road_clearance_info(spot.x, spot.z).edge_dist) < radius + 4.5 or _near_any_poi(spot.x, spot.z, radius + 45.0):
			continue
		if placed_building_centers.any(func(b: Vector4) -> bool: return Vector2(b.x - spot.x, b.z - spot.z).length() < b.w + radius):
			continue
		if absf(sample_height(spot.x + radius, spot.z) - sample_height(spot.x - radius, spot.z)) > 1.2 or absf(sample_height(spot.x, spot.z + radius) - sample_height(spot.x, spot.z - radius)) > 1.2:
			continue
		snowdrift_centers.append(Vector3(spot.x, 0.0, spot.z))
		snowdrift_radii.append(radius)
		snowdrift_depths.append(rng.randf_range(0.35, 1.2))


# --------------------------------------------------------------------------
# Terrain
# --------------------------------------------------------------------------

func _build_terrain() -> void:
	var grid := terrain_grid_size
	var dx: float = (terrain_x_max - terrain_x_min) / float(grid - 1)
	var dz: float = (terrain_z_max - terrain_z_min) / float(grid - 1)
	_ice = Surfaces.ice().duplicate()
	_ice.set_shader_parameter("level", ICE_LEVEL)
	var holder := Node3D.new()
	holder.name = "Terrain"
	add_child(holder)
	var step := 32
	var steep_limit := tan(deg_to_rad(18.0))
	var faces := PackedVector3Array()
	faces.resize((grid - 1) * (grid - 1) * 6)
	var face_pos := 0
	for cr in range(0, grid - 1, step):
		var r_end := mini(cr + step, grid - 1)
		var rows := r_end - cr + 1
		for cc in range(0, grid - 1, step):
			var c_end := mini(cc + step, grid - 1)
			var cols := c_end - cc + 1
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var colors := PackedColorArray()
			var uvs := PackedVector2Array()
			verts.resize(rows * cols)
			norms.resize(rows * cols)
			colors.resize(rows * cols)
			uvs.resize(rows * cols)
			var steep := false
			var vi := 0
			for row in range(cr, r_end + 1):
				var z := terrain_z_min + row * dz
				for col in range(cc, c_end + 1):
					var h := _height_at(row, col)
					var x := terrain_x_min + col * dx
					var normal := _normal_at(row, col, dx, dz)
					verts[vi] = Vector3(x, h, z)
					norms[vi] = normal
					colors[vi] = _vertex_color(normal)
					uvs[vi] = Vector2(float(col), float(row))
					vi += 1
			var indices := PackedInt32Array()
			indices.resize((rows - 1) * (cols - 1) * 6)
			var ii := 0
			for r in rows - 1:
				for c in cols - 1:
					var a := r * cols + c
					var b := a + 1
					var lo := a + cols
					var d := lo + 1
					var va := verts[a]
					var vb := verts[b]
					var vc := verts[lo]
					var vd := verts[d]
					if not steep:
						var sx := absf(vb.y - va.y) / dx
						var sz := absf(vc.y - va.y) / dz
						if sx * sx + sz * sz >= steep_limit * steep_limit:
							steep = true
					indices[ii] = a
					indices[ii + 1] = b
					indices[ii + 2] = lo
					indices[ii + 3] = b
					indices[ii + 4] = d
					indices[ii + 5] = lo
					ii += 6
					faces[face_pos] = va
					faces[face_pos + 1] = vb
					faces[face_pos + 2] = vc
					faces[face_pos + 3] = vb
					faces[face_pos + 4] = vd
					faces[face_pos + 5] = vc
					face_pos += 6
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = colors
			arrays[Mesh.ARRAY_TEX_UV] = uvs
			arrays[Mesh.ARRAY_INDEX] = indices
			var chunk_mesh := ArrayMesh.new()
			chunk_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var part := MeshInstance3D.new()
			part.name = "Chunk_%d_%d" % [cr / step, cc / step]
			part.mesh = chunk_mesh
			part.material_override = _ice
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if steep else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(part)
	passage.ice(self, _ice)
	_build_faces_collider(faces, "TerrainCollider")


func _normal_at(row: int, col: int, dx: float, dz: float) -> Vector3:
	var h_l := _height_at(row, col - 1)
	var h_r := _height_at(row, col + 1)
	var h_d := _height_at(row - 1, col)
	var h_u := _height_at(row + 1, col)
	return Vector3(h_l - h_r, 2.0 * dx, h_d - h_u).normalized()


func _vertex_color(normal: Vector3) -> Color:
	var slope := 1.0 - normal.y
	var snow := Color(0.85, 0.88, 0.93)
	var pine := Color(0.14, 0.23, 0.20)
	var t := clampf(slope * 2.6, 0.0, 1.0)
	return snow.lerp(pine, t)


func _build_surface_collider(mesh: Mesh, body_name: String) -> void:
	_build_faces_collider(mesh.get_faces(), body_name)


func _build_faces_collider(faces: PackedVector3Array, body_name: String) -> void:
	var body := StaticBody3D.new()
	body.name = body_name
	body.collision_layer = WORLD_LAYER
	body.collision_mask = WORLD_LAYER
	add_child(body)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	body.add_child(collider)


func _road_layer_raise(kind: String) -> float:
	# Small separations for overlapping surfaces. The mesh follows every terrain edge.
	match kind:
		"zsd":
			return 0.034
		"dam":
			return 0.030
		"highway":
			return 0.026
		"forest_trail":
			return 0.014
		_:
			return 0.022


# Traffic keeps two dark tracks open in every lane and leaves packed snow
# between them. The snow is painted once, so the ruts cost nothing per frame.
func _rutted(source: Texture2D) -> Texture2D:
	if source == null or DisplayServer.get_name() == "headless":
		return source
	var road := source.get_image()
	if road.is_compressed():
		road.decompress()
	road.convert(Image.FORMAT_RGBA8)
	var patches := FastNoiseLite.new()
	patches.seed = 77
	patches.frequency = 0.045
	var noise := patches.get_seamless_image(RUT_TEXELS, RUT_TEXELS)
	var snow := Image.create_empty(RUT_TEXELS, RUT_TEXELS, false, Image.FORMAT_RGBA8)
	for column in RUT_TEXELS:
		var across := absf(absf((column + 0.5) / RUT_TEXELS - 0.5) - 0.25)
		var packed := smoothstep(0.035, 0.0, absf(across - RUT_OFFSET) - 0.02)
		for row in RUT_TEXELS:
			var patch := smoothstep(0.3, 0.75, noise.get_pixel(column, row).r)
			snow.set_pixel(column, row, Color(0.80, 0.85, 0.91, lerpf(lerpf(0.16, 0.6, patch), 0.1, packed)))
	snow.resize(road.get_width(), road.get_height(), Image.INTERPOLATE_CUBIC)
	road.blend_rect(snow, Rect2i(Vector2i.ZERO, road.get_size()), Vector2i.ZERO)
	road.generate_mipmaps()
	return ImageTexture.create_from_image(road)


func _build_roads() -> void:
	var st_asphalt := RoadSurface.new(self, Color(0.96, 0.97, 0.99))
	var st_trail := RoadSurface.new(self, Color(0.92, 0.92, 0.92))
	var st_shoulder := RoadSurface.new(self, Color(0.71, 0.76, 0.83))
	var st_junc := RoadSurface.new(self, Color.WHITE)
	var asphalt_count := 0
	var trail_count := 0
	var trail_links := _trail_connections()
	var ground := _roads.filter(func(road: Dictionary) -> bool: return road.kind != "zsd")
	if viaduct:
		ground.append_array(viaduct.approaches())
	for road_data: Dictionary in ground:
		var kind: String = String(road_data.get("kind", "secondary"))
		var pts: Array = road_data.get("pts", [])
		var half_width: float = _road_half_width(kind)
		var raise: float = _road_layer_raise(kind)
		var strip := _subdivide_strip(pts, 8.0, kind != "zsd")
		if strip.size() < 2:
			continue
		if kind == "forest_trail":
			_append_ribbon(st_trail, st_shoulder, strip, half_width, raise, 1.3, true, trail_links)
			trail_count += 1
		else:
			_append_ribbon(st_asphalt, st_shoulder, strip, half_width, raise, 1.9, false)
			asphalt_count += 1

	# Build soft alpha-feathered, asphalt-textured intersection blends ONLY at true asphalt-to-asphalt crossroads.
	var junc_count := 0
	for junc: Dictionary in _junctions:
		var kind := String(junc.get("kind", "secondary"))
		if kind == "forest_trail":
			continue
		var jx := float(junc.get("x", 0.0))
		var jz := float(junc.get("z", 0.0))
		var rad := clampf(float(junc.get("radius", 5.4)), 4.4, 7.6)
		var raise := _road_layer_raise(kind) + 0.004
		_append_junction_disc(st_junc, jx, jz, rad, raise)
		junc_count += 1

	var tex_a := _load_tex("res://assets/textures/road_asphalt_snow.png")
	tex_a = _rutted(tex_a)
	if asphalt_count > 0:
		var asphalt := st_asphalt.commit_chunks(600.0, true)
		_place_road_chunks("RoadsAsphalt", asphalt.chunks, Surfaces.road(tex_a, "asphalt", false))
		_build_faces_collider(asphalt.faces, "AsphaltCollider")
	if junc_count > 0:
		var mat_j := Surfaces.road(tex_a, "asphalt", true)
		mat_j.render_priority = 2
		_place_road_chunks("JunctionsAsphalt", st_junc.commit_chunks(600.0, false).chunks, mat_j)
	if trail_count > 0:
		var mat_trail := Surfaces.road(_load_tex("res://assets/textures/road_forest_trail.png"), "soil", true)
		mat_trail.render_priority = 1
		var trail := st_trail.commit_chunks(600.0, true)
		_place_road_chunks("RoadsTrail", trail.chunks, mat_trail)
		_build_faces_collider(trail.faces, "TrailCollider")
	if asphalt_count + trail_count > 0:
		var mat_sh := Surfaces.verge()
		mat_sh.render_priority = -1
		_place_road_chunks("RoadsShoulders", st_shoulder.commit_chunks(600.0, false).chunks, mat_sh)


func _place_road_chunks(label: String, chunks: Dictionary, material: Material) -> void:
	var holder := Node3D.new()
	holder.name = label
	add_child(holder)
	for key: Vector2i in chunks:
		var part := MeshInstance3D.new()
		part.name = "%s_%d_%d" % [label, key.x, key.y]
		part.mesh = chunks[key]
		part.material_override = material
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(part)


func _append_junction_disc(st: RoadSurface, cx: float, cz: float, radius: float, raise: float) -> void:
	# Sample only the clean lane of the asphalt texture and feather the rim into the roads.
	var center := Vector3(cx, raise, cz)
	var uv := Vector3(0.28, 0.5, 1.0)
	var steps := 16
	for i in steps:
		var a := Vector2.from_angle(TAU * i / steps)
		var b := Vector2.from_angle(TAU * ((i + 1) % steps) / steps)
		var dir_a := Vector3(a.x, 0, a.y)
		var dir_b := Vector3(b.x, 0, b.y)
		var inner_a := center + dir_a * radius * 0.72
		var inner_b := center + dir_b * radius * 0.72
		var uv_a := uv + Vector3(a.x * 0.08, a.y * 0.35, 0)
		var uv_b := uv + Vector3(b.x * 0.08, b.y * 0.35, 0)
		st.project([center, inner_a, inner_b], [uv, uv_a, uv_b])
		st.project([inner_a, center + dir_a * radius * 1.24, center + dir_b * radius * 1.24, inner_b],
			[uv_a, uv + Vector3(a.x * 0.12, a.y * 0.5, -1), uv + Vector3(b.x * 0.12, b.y * 0.5, -1), uv_b])


# At a fork, carry the two most nearly opposite tracks through the joint.
# Both ends must share a cross section. Other branches fade into the through tracks.
func _trail_connections() -> Dictionary:
	var ends := {}
	for road: Dictionary in _roads:
		if road.kind != "forest_trail" or road.pts.size() < 2:
			continue
		for end: int in [0, -1]:
			var p: Array = road.pts[end]
			var q: Array = road.pts[1 if end == 0 else -2]
			var at := Vector2(p[0], p[2])
			if not ends.has(at):
				ends[at] = []
			ends[at].append(at.direction_to(Vector2(q[0], q[2])))
	var links := {}
	for key: Vector2 in ends:
		var directions: Array = ends[key]
		var best_dot := 0.0
		for i in directions.size():
			var a: Vector2 = directions[i]
			for j in i:
				var b: Vector2 = directions[j]
				if a.dot(b) < best_dot:
					best_dot = a.dot(b)
					links[key] = [a, b, (a - b).normalized()]
	return links


func _append_ribbon(st: RoadSurface, shoulder: RoadSurface, strip: PackedVector3Array, half_width: float, raise: float, shoulder_w: float, trail: bool, links := {}) -> void:
	var left_prev := Vector3.ZERO
	var mid_prev := Vector3.ZERO
	var right_prev := Vector3.ZERO
	var lout_prev := Vector3.ZERO
	var rout_prev := Vector3.ZERO
	var l_sh_ok_prev := false
	var r_sh_ok_prev := false
	var v_prev := 0.0
	var v_dist := 0.0
	var prev_alpha := 1.0
	var opacity := 0.58 if trail else 0.65
	for i in strip.size():
		var p: Vector3 = strip[i]
		var dir2: Vector2
		if i == 0:
			dir2 = Vector2(strip[1].x - strip[0].x, strip[1].z - strip[0].z).normalized()
		elif i == strip.size() - 1:
			dir2 = Vector2(strip[i].x - strip[i - 1].x, strip[i].z - strip[i - 1].z).normalized()
		else:
			var d_prev := Vector2(p.x - strip[i - 1].x, p.z - strip[i - 1].z)
			var d_next := Vector2(strip[i + 1].x - p.x, strip[i + 1].z - p.z)
			d_prev = d_prev.normalized() if d_prev.length_squared() > 1e-6 else Vector2(1.0, 0.0)
			d_next = d_next.normalized() if d_next.length_squared() > 1e-6 else d_prev
			var avg := d_prev + d_next
			dir2 = avg.normalized() if avg.length_squared() > 1e-6 else d_prev
		var alpha := 1.0
		if trail and (i == 0 or i == strip.size() - 1):
			var link: Array = links.get(Vector2(p.x, p.z), [])
			if not link.is_empty():
				var outward := dir2 if i == 0 else -dir2
				if maxf(outward.dot(link[0]), outward.dot(link[1])) > 0.999:
					var axis: Vector2 = link[2]
					dir2 = axis if dir2.dot(axis) > 0 else -axis
				else:
					alpha = 0.0
		var side := Vector3(-dir2.y, 0.0, dir2.x)
		var center := Vector3(p.x, raise, p.z)
		var left := center + side * half_width
		var right := center - side * half_width
		var mid := center + Vector3.UP * 0.002
		var lout := left + side * shoulder_w
		var rout := right - side * shoulder_w
		lout.y = 0.003
		rout.y = 0.003
		var l_sh_ok := not _road_index.has_road(lout.x, lout.z, 0.35) and not _road_index.has_road(left.x + side.x, left.z + side.z)
		var r_sh_ok := not _road_index.has_road(rout.x, rout.z, 0.35) and not _road_index.has_road(right.x - side.x, right.z - side.z)
		if i > 0:
			v_dist += Vector2(p.x - strip[i - 1].x, p.z - strip[i - 1].z).length() / 12.0
			if trail:
				# Opaque asphalt sits above the trail and clips it at the actual road edge.
				st.project([left_prev, right_prev, right, left], [
					Vector3(0, v_prev, prev_alpha), Vector3(1, v_prev, prev_alpha),
					Vector3(1, v_dist, alpha), Vector3(0, v_dist, alpha)])
				prev_alpha = alpha
			else:
				st.strip(left_prev, mid_prev, left, mid, Vector2(0, v_prev), Vector2(0.5, v_dist))
				st.strip(mid_prev, right_prev, mid, right, Vector2(0.5, v_prev), Vector2(1, v_dist))
			if l_sh_ok and l_sh_ok_prev:
				shoulder.strip(lout_prev, left_prev, lout, left, Vector2.ZERO, Vector2.ONE, 0.0, opacity)
			if r_sh_ok and r_sh_ok_prev:
				shoulder.strip(right_prev, rout_prev, right, rout, Vector2.ZERO, Vector2.ONE, opacity, 0.0)
		left_prev = left
		mid_prev = mid
		right_prev = right
		lout_prev = lout
		rout_prev = rout
		l_sh_ok_prev = l_sh_ok
		r_sh_ok_prev = r_sh_ok
		v_prev = v_dist


# --------------------------------------------------------------------------
# Streetlights
# --------------------------------------------------------------------------

func _lamp_boxes(label: String, poses: Array[Transform3D], dimensions: Vector3) -> void:
	var shape := BoxMesh.new()
	shape.size = dimensions
	shape.material = _solid_material(Color("465056"))
	_place_chunks(self, label, shape, poses, [], 380.0, false)


func _place_chunks(parent: Node3D, label: String, mesh: Mesh, poses: Array[Transform3D], colors: Array[Color], seen: float, shadow: bool) -> void:
	var holder := Node3D.new()
	holder.name = label
	parent.add_child(holder)
	var cells := {}
	for i in poses.size():
		var origin := poses[i].origin
		var key := Vector2i(floori(origin.x / 600.0), floori(origin.z / 600.0))
		var bucket: Dictionary = cells.get(key, {})
		if bucket.is_empty():
			bucket = {"p": [] as Array[Transform3D], "c": [] as Array[Color]}
			cells[key] = bucket
		bucket.p.append(poses[i])
		if i < colors.size():
			bucket.c.append(colors[i])
	for key: Vector2i in cells:
		var bucket: Dictionary = cells[key]
		var center := Vector3((key.x + 0.5) * 600.0, 0.0, (key.y + 0.5) * 600.0)
		var group: MultiMeshInstance3D
		if bucket.c.is_empty():
			group = PropBatch.batch(mesh, bucket.p, center, seen)
			group.visibility_range_end = seen + 300.0
		else:
			var copies := MultiMesh.new()
			copies.transform_format = MultiMesh.TRANSFORM_3D
			copies.use_colors = true
			copies.mesh = mesh
			copies.instance_count = bucket.p.size()
			for i in bucket.p.size():
				var pose: Transform3D = bucket.p[i]
				pose.origin -= center
				copies.set_instance_transform(i, pose)
				copies.set_instance_color(i, bucket.c[i])
			group = MultiMeshInstance3D.new()
			group.multimesh = copies
			group.position = center
			group.visibility_range_end = seen + 300.0
		group.name = "%s_%d_%d" % [label, key.x, key.y]
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(group)


func _build_winter_markers() -> void:
	var poses: Array[Transform3D] = []
	for anchor in [Vector2(52,210), Vector2(56,196), Vector2(64,164), Vector2(71,155),
			Vector2(81,149), Vector2(94,147), Vector2(115,144), Vector2(133,136),
			Vector2(146,121), Vector2(179,37)]:
		var road := road_clearance_info(anchor.x, anchor.y)
		var tangent: Vector2 = road.tangent
		for side in [-1, 1]:
			var point: Vector2 = road.nearest + tangent.orthogonal() * (road.half_w + 1.15) * side
			if absf(point.x - 83.24) < 15.0 and point.y < 148.0:
				continue
			if road_clearance_info(point.x, point.y).edge_dist < 0.85:
				continue
			if placed_building_centers.any(func(b: Vector4): return Vector2(b.x, b.z).distance_to(point) < b.w + 1.0):
				continue
			if streetlight_positions.any(func(p: Vector3): return Vector2(p.x, p.z).distance_to(point) < 2.0):
				continue
			var pos := Vector3(point.x, sample_height(point.x, point.y), point.y)
			if poses.any(func(t: Transform3D): return t.origin.distance_to(pos) < 9.0):
				continue
			poses.append(Transform3D(Basis(Vector3.UP, atan2(tangent.x, tangent.y)), pos))
	var source := preload("res://assets/models/buildings/winter_marker.glb").instantiate()
	var model := source.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = model.mesh
	source.free()
	batch.instance_count = poses.size()
	for index in poses.size():
		batch.set_instance_transform(index, poses[index])
	var markers := MultiMeshInstance3D.new()
	markers.name = "WinterMarkers"
	markers.multimesh = batch
	markers.visibility_range_end = 300.0
	add_child(markers)


func _build_streetlights() -> void:
	var light_positions: Array[Vector3] = []
	streetlight_positions.clear()
	var bulb_xforms: Array[Transform3D] = []
	var bulb_colors: Array[Color] = []
	var arms: Array[Transform3D] = []
	var hoods: Array[Transform3D] = []
	var pole_xforms: Array[Transform3D] = []
	var used_pole_cells: Dictionary = {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 913
	for road_data: Dictionary in _roads:
		var kind: String = String(road_data.get("kind", "secondary"))
		if kind == "zsd":
			continue
		var pts: Array = road_data.get("pts", [])
		if pts.size() < 2:
			continue
		if kind == "forest_trail" and rng.randf() > 0.35:
			continue
		var hw := _road_half_width(kind)
		var stride := maxi(2, int(pts.size() / 8))
		for i in range(0, pts.size(), stride):
			var p: Array = pts[i]
			var p_prev: Array = pts[maxi(0, i - 1)]
			var p_next: Array = pts[mini(pts.size() - 1, i + 1)]
			var seg_dir := Vector2(float(p_next[0]) - float(p_prev[0]), float(p_next[2]) - float(p_prev[2]))
			if seg_dir.length_squared() < 0.001:
				continue
			seg_dir = seg_dir.normalized()
			var side := Vector2(-seg_dir.y, seg_dir.x)
			var gx := float(p[0]) + side.x * (hw + 2.4)
			var gz := float(p[2]) + side.y * (hw + 2.4)
			if kind == "dam" and passage.below(p[0], p[2]):
				continue
			var cell := Vector2i(floori(gx / 28.0), floori(gz / 28.0))
			if used_pole_cells.has(cell):
				continue
			var gy := sample_height(gx, gz)
			if gy < 0.2:
				continue
			if float(road_clearance_info(gx, gz).edge_dist) < 1.6 or _near_any_poi(gx, gz, 15.0):
				continue
			used_pole_cells[cell] = true
			var pos := Vector3(gx, gy + 5.6, gz)
			var inward := Vector3(-side.x, 0, -side.y)
			var frame := Basis.looking_at(inward, Vector3.UP)
			var head := pos + inward * 1.62 + Vector3.UP * .48
			streetlight_positions.append(pos)
			light_positions.append(head - Vector3.UP * .15)
			arms.append(Transform3D(frame, pos + inward * .74 + Vector3.UP * .55))
			hoods.append(Transform3D(frame, head + Vector3.UP * .075))
			bulb_xforms.append(Transform3D(frame, head))
			bulb_colors.append(Color(1.0, 0.72, 0.35))
			pole_xforms.append(Transform3D(Basis(), Vector3(gx, gy + 3.1, gz)))
			_winch_anchors.append(Vector3(gx, gy + 1.2, gz))
			if light_positions.size() >= 180:
				break
		if light_positions.size() >= 180:
			break

	_lamp_boxes("LanternArms", arms, Vector3(.095, .105, 1.5))
	_lamp_boxes("LanternHoods", hoods, Vector3(.43, .145, .91))
	var bulb_mesh := BoxMesh.new()
	bulb_mesh.size = Vector3(.34, .094, .75)
	bulb_mesh.material = _emissive_material(Color(1.0, 0.65, 0.24), 2.2)
	_place_chunks(self, "StreetlightBulbs", bulb_mesh, bulb_xforms, bulb_colors, 700.0, false)
	var pole_mesh := CylinderMesh.new()
	pole_mesh.top_radius = 0.08
	pole_mesh.bottom_radius = 0.12
	pole_mesh.height = 6.2
	pole_mesh.radial_segments = 12
	pole_mesh.rings = 1
	pole_mesh.material = _solid_material(Color(0.22, 0.23, 0.25))
	_place_chunks(self, "StreetlightPoles", pole_mesh, pole_xforms, [], 520.0, false)

	# Spatially distributed real warm lights (min 95m spacing) so lamps cover roads & trails evenly.
	var placed_lights: Array[Vector3] = []
	for pos in light_positions:
		if placed_lights.size() >= 24:
			break
		if pos.x < -1400.0 or pos.x > 2600.0:
			continue
		var too_close := false
		for prev in placed_lights:
			if prev.distance_squared_to(pos) < 95.0 * 95.0:
				too_close = true
				break
		if too_close:
			continue
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.60, 0.22)
		light.omni_range = 28.0
		light.light_energy = 2.4
		light.distance_fade_enabled = true
		light.distance_fade_begin = 150.0
		light.distance_fade_length = 40.0
		light.position = pos
		add_child(light)
		placed_lights.append(pos)


# --------------------------------------------------------------------------
# Buildings
# --------------------------------------------------------------------------

func _build_buildings() -> void:
	var plot := Plot.new()
	var woods := Plot.new()
	for tree in _forest_trees:
		woods.take(tree[0], tree[2], 1.0)
	placed_building_centers.clear()
	var placements: Array[Dictionary] = []
	for building: Dictionary in _buildings:
		var x := float(building.get("x", 0.0))
		var z := float(building.get("z", 0.0))
		var levels := clampi(int(building.get("levels", 1)), 1, 20)
		var seed_val := absi(int(roundf(x * 13.7 + z * 29.3))) + levels * 97
		var arch := CityVisuals.choose_archetype(x, z, levels, seed_val)
		var width := 9.0 + float(seed_val % 60) * 0.1
		var depth := 9.0 + float((seed_val / 7) % 60) * 0.1
		var height := float(levels) * 3.1
		var model := ""
		if arch == "dacha_winter":
			var row := absi(hash(Vector2i(floori(x / 180.0), floori(z / 180.0))))
			var at := Vector3(x, 0, z)
			if not is_city(at) and (not woods.vacant(x, z, 45.0) or row % 5 < 3):
				model = "izba"
				width = 8.56
				depth = 14.88
				height = 7.17
			else:
				model = "dream_brick" if row % 2 == 0 else "dream_plank"
				width = 6.59
				depth = 13.82
				height = 7.91
		elif arch == "industrial_hangar":
			width = 12.0 + float(seed_val % 60) * 0.1
			depth = 10.0 + float((seed_val / 5) % 50) * 0.1
		var radius := sqrt(width * width + depth * depth) * 0.5
		var clearance := road_clearance_info(x, z)
		var edge_dist := float(clearance.edge_dist)
		if edge_dist < radius + 2.5:
			var nearest: Vector2 = clearance.nearest
			var away := Vector2(x, z) - nearest
			if away.length_squared() < 0.01:
				var tang: Vector2 = clearance.tangent
				away = Vector2(-tang.y, tang.x)
			else:
				away = away.normalized()
			var push := (radius + 3.2) - edge_dist
			if push > 14.0:
				continue
			x += away.x * push
			z += away.y * push
			clearance = road_clearance_info(x, z)
			if float(clearance.edge_dist) < radius + 2.2:
				continue
		if _near_any_poi(x, z, 20.0 + radius * 0.5):
			continue
		var y := sample_height(x, z)
		if y < 0.25:
			continue
		if not plot.vacant(x, z, radius):
			continue
		plot.take(x, z, radius)
		var tang2: Vector2 = clearance.tangent
		var road_yaw := atan2(tang2.x, tang2.y) if tang2.length_squared() > 0.01 else float(seed_val % 360) * PI / 180.0
		var yaw := road_yaw + (PI * 0.5 if (seed_val % 2 == 0) else 0.0)
		if not model.is_empty():
			var front: Vector2 = clearance.nearest - Vector2(x, z)
			if is_inf(clearance.edge_dist):
				var road := nearest_road_point(Vector3(x, y, z))
				front = Vector2(road.x - x, road.z - z)
			yaw = atan2(front.x, front.y)
		var tint := 0.86 + float(seed_val % 15) * 0.01
		var col := Color(tint, tint * 0.98, tint * 0.96)
		placements.append({
			"x": x, "y": y - 0.15, "z": z,
			"w": width, "h": height, "d": depth,
			"yaw": yaw, "levels": levels, "archetype": arch, "model": model, "color": col,
		})
		placed_building_centers.append(Vector4(x, y, z, radius))

	_rows(placements, plot, woods)
	_stretch_blocks(placements, plot)
	_industry(placements, plot, woods)
	StreetFront.place(self, placements, plot, woods)
	Settlement.place(self, placements, plot, woods)
	Works.replace(self, placements, woods)
	var root := Node3D.new()
	root.name = "Buildings"
	add_child(root)
	CityVisuals.build_city_buildings(root, placements)
	_houses = placements
	var solids: Array[Array] = []
	for item in placements:
		if item.model == "brick_warehouse":
			var dock := BoxShape3D.new()
			dock.size = Vector3(14, 1.92, 2.55)
			solids.append([dock, Transform3D(Basis(Vector3.UP, item.yaw), Vector3(item.x, item.y, item.z)).translated_local(Vector3(0, 0.12, 5.26))])
		if item.model == "stalinka_corner":
			StreetFront.walls(item, solids)
			continue
		if item.model == "kitchen":
			_winter_lamp(root, Transform3D(Basis(Vector3.UP, item.yaw), Vector3(item.x, item.y, item.z)) * Vector3(-7, 2.6, 8.6), Color("ffac60"))
		if item.model == "boiler_house":
			var pose := Transform3D(Basis(Vector3.UP, item.yaw), Vector3(item.x, item.y, item.z))
			_winter_lamp(root, pose * Vector3(8.5, 5.3, 8.0), Color("ffac60"))
			var steam := preload("res://scenes/steam.tscn").instantiate() as GPUParticles3D
			steam.position = pose * Vector3(-7, 39.2, -2)
			root.add_child(steam)
			var pipes := BoxShape3D.new()
			pipes.size = Vector3(15.6, 2.5, 1.4)
			solids.append([pipes, pose.translated_local(Vector3(-3.2, 1.25, 7.7))])
		if item.model == "factory":
			_winter_lamp(root, Transform3D(Basis(Vector3.UP, item.yaw), Vector3(item.x, item.y, item.z)) * Vector3(-9.0, 5.3, 9.1), Color("ffac60"))
		var box := BoxShape3D.new()
		box.size = Vector3(item.w, item.h, item.d)
		solids.append([box, Transform3D(Basis(Vector3.UP, item.yaw), Vector3(item.x, item.y + item.h * 0.5, item.z))])
	_build_solids(root, solids)


func _industry(placements: Array[Dictionary], plot: Plot, woods: Plot) -> void:
	var sites := {
		"boiler_house": [Vector2(-3834, 2921), Vector2(-564, -1692), Vector2(-4995, 6140)],
		"factory": [Vector2(-3310, 3576), Vector2(-4918, 5616), Vector2(-582, -2075)],
	}
	for model: String in sites:
		var size := Vector3(24.4, 10.2, 14.4) if model == "boiler_house" else Vector3(36.4, 10.8, 16.4)
		var radius := Vector2(size.x, size.z).length() * 0.5
		for at: Vector2 in sites[model]:
			var road := road_clearance_info(at.x, at.y)
			if road.edge_dist < radius + 3.0 or _near_any_poi(at.x, at.y, radius + 45.0):
				continue
			if not plot.vacant(at.x, at.y, radius + 2.0) or not woods.vacant(at.x, at.y, radius + 2.0):
				continue
			var front: Vector2 = road.nearest - at
			var y := sample_height(at.x, at.y)
			plot.take(at.x, at.y, radius)
			placed_building_centers.append(Vector4(at.x, y, at.y, radius))
			placements.append({
				"x": at.x, "y": y, "z": at.y, "w": size.x, "h": size.y, "d": size.z,
				"yaw": atan2(front.x, front.y), "levels": 2, "archetype": "industrial_hangar",
				"model": model, "color": Color.WHITE,
			})


# Fill vacant lots along straight stretches after the original addresses are taken.
func _rows(placements: Array[Dictionary], plot: Plot, woods: Plot) -> void:
	for i in placements.size():
		var house := placements[i]
		if not house.model.begins_with("dream") or i % 3 != 0:
			continue
		var radius := placed_building_centers[i].w
		var turn := Basis(Vector3.UP, house.yaw)
		for side in [-1, 1]:
			var at := Vector3(house.x, 0, house.z) + turn.x * (18.0 * float(side))
			var road := road_clearance_info(at.x, at.z)
			if road.edge_dist < radius + 2.5 or road.edge_dist > 25.0:
				continue
			var way: Vector2 = road.nearest - Vector2(at.x, at.z)
			if way.normalized().dot(Vector2(turn.z.x, turn.z.z)) < 0.999:
				continue
			if not plot.vacant(at.x, at.z, radius) or not woods.vacant(at.x, at.z, radius) or _near_any_poi(at.x, at.z, 25.0):
				continue
			at.y = sample_height(at.x, at.z)
			if at.y < 0.25:
				continue
			var neighbor := house.duplicate()
			neighbor.merge({"x": at.x, "y": at.y - 0.15, "z": at.z, "yaw": atan2(way.x, way.y)}, true)
			placements.append(neighbor)
			placed_building_centers.append(Vector4(at.x, at.y, at.z, radius))
			plot.take(at.x, at.z, radius)


# A Leningrad panel block is a long slab, not a cube. Each one grows along
# its street as far as the neighbours and the roads allow.
func _stretch_blocks(placements: Array[Dictionary], plot: Plot) -> void:
	for i in placements.size():
		var item := placements[i]
		if item.archetype != "khrushchevka_panel":
			continue
		plot.release(item.x, item.z, placed_building_centers[i].w)
		for width: float in [48.0, 36.0, 24.0]:
			var radius := Vector2(width, item.d).length() * 0.5
			if (plot.vacant(item.x, item.z, radius) and road_clearance_info(item.x, item.z).edge_dist > radius + 2.2
				and not _near_any_poi(item.x, item.z, 20.0 + radius)):
				item.w = width
				placed_building_centers[i].w = radius
				break
		plot.take(item.x, item.z, placed_building_centers[i].w)


func _build_solids(parent: Node3D, solids: Array[Array]) -> void:
	var bodies := {}
	for solid in solids:
		var pose: Transform3D = solid[1]
		var key := Vector2i(floori(pose.origin.x / 400.0), floori(pose.origin.z / 400.0))
		if not bodies.has(key):
			var body := StaticBody3D.new()
			body.name = "Solids_%d_%d" % [key.x, key.y]
			body.collision_layer = WORLD_LAYER
			body.collision_mask = WORLD_LAYER
			bodies[key] = body
		var owner_id: int = bodies[key].create_shape_owner(bodies[key])
		bodies[key].shape_owner_set_transform(owner_id, pose)
		bodies[key].shape_owner_add_shape(owner_id, solid[0])
	for body: StaticBody3D in bodies.values():
		parent.add_child(body)


func is_city(pos: Vector3) -> bool:
	return city.covers(pos)


func is_built(pos: Vector3) -> bool:
	for item in _houses:
		var gap := Basis(Vector3.UP, -float(item.yaw)) * Vector3(pos.x - item.x, 0.0, pos.z - item.z)
		if absf(gap.x) < item.w * 0.5 + 3.0 and absf(gap.z) < item.d * 0.5 + 3.0:
			return true
	return false


# Ploughs the roads once the ways off them are known, as pairs of ends.
func raise_banks(ways: PackedVector2Array) -> void:
	banks = SnowBanks.new(self, ways + Roadside.entrances(self) + Station.entrances(self))
	add_child(banks)


func free_spot(pos: Vector3) -> Vector3:
	if not is_built(pos):
		return pos
	var road := nearest_road_point(pos)
	return Vector3(road.x, sample_height(road.x, road.z) + 0.4, road.z)


# --------------------------------------------------------------------------
# Trees
# --------------------------------------------------------------------------

func _build_trees() -> void:
	var plots := Plot.new()
	for spot in placed_building_centers:
		plots.take(spot.x, spot.z, spot.w)
	_tree_density_grid.clear()
	tree_spots.clear()
	var forest := Forest.new()
	forest.name = "Trees"
	add_child(forest)
	for item in _forest_trees:
		var at := Vector3(float(item[0]), sample_height(float(item[0]), float(item[2])), float(item[2]))
		if at.y > 0.5 and road_clearance_info(at.x, at.z).edge_dist >= 3.2 and not _near_any_poi(at.x, at.z, 18.0):
			if not plots.vacant(at.x, at.z, 1.0):
				continue
			forest.plant(at, remap(clampf(float(item[3]), 0.9, 2.3), 0.9, 2.3, 0.72, 1.15))
	var grove := RandomNumberGenerator.new()
	grove.seed = 14033
	for center in [Vector2(-17, -6), Vector2(26, -10), Vector2(5, 64), Vector2(26, 101), Vector2(94, 98), Vector2(103, 176)]:
		for i in 9:
			var point: Vector2 = center + Vector2.from_angle(i * 2.4) * sqrt(float(i)) * 3.3
			if road_clearance_info(point.x, point.y).edge_dist < 5.0 or _near_any_poi(point.x, point.y, 15):
				continue
			if placed_building_centers.any(func(b: Vector4): return Vector2(b.x, b.z).distance_to(point) < b.w + 3.5):
				continue
			forest.plant(Vector3(point.x, sample_height(point.x, point.y), point.y), grove.randf_range(0.7, 1.1))
	_northern_groves(forest, plots)
	forest.lay()
	settle(forest)


func _northern_groves(forest: Forest, plots: Plot) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 42011
	for at in forest.spots:
		if at.x > 400 and at.z < -500:
			plots.take(at.x, at.z, 1.7)
	var centers := PackedVector2Array([Vector2(1200, -2710), Vector2(1580, -2890), Vector2(2030, -3010),
			Vector2(2680, -2860), Vector2(3040, -2690), Vector2(3680, -2130), Vector2(3510, -1080)])
	for id in Settlement.NORTH:
		var village := poi_position(id)
		centers.append(Vector2(village.x, village.z))
	for center in centers:
		for i in 12:
			var stand := center + Vector2.from_angle(i * 2.4) * rng.randf_range(70, 165)
			for j in 17:
				var point := stand + Vector2.from_angle(j * 2.4) * sqrt(float(j)) * rng.randf_range(4.5, 6.5)
				if not plots.vacant(point.x, point.y, 1.8) or road_clearance_info(point.x, point.y).edge_dist < 9:
					continue
				if _near_any_poi(point.x, point.y, 50):
					continue
				plots.take(point.x, point.y, 1.8)
				forest.plant(Vector3(point.x, sample_height(point.x, point.y), point.y), rng.randf_range(0.7, 1.24))


# Makes a planted forest part of the world: trunks stop a truck, hold the
# winch and count towards the density.
func settle(forest: Forest) -> void:
	var trunk := CylinderShape3D.new()
	trunk.radius = 0.3
	trunk.height = 3.0
	var solids: Array[Array] = []
	for at in forest.spots:
		tree_spots.append(at)
		_winch_anchors.append(at + Vector3.UP)
		var cell := Vector2i(floori(at.x / 120.0), floori(at.z / 120.0))
		_tree_density_grid[cell] = int(_tree_density_grid.get(cell, 0)) + 1
		solids.append([trunk, Transform3D(Basis.IDENTITY, at + Vector3.UP * 1.5)])
	_build_solids(forest, solids)


# --------------------------------------------------------------------------
# Landmarks
# --------------------------------------------------------------------------

func _build_landmarks() -> void:
	_zsd_barriers.clear()
	_zsd_lights.clear()
	_build_garage()
	_build_azs()
	_build_fuel_posts()
	_build_dps_post()
	_build_full_bay_hubs()
	for child in get_children():
		if child.name == "DamDPSPost" or child.name.begins_with("Hub_"):
			PropBatch.cull_ranges(child, 360.0, 140.0, 2600.0)
	_build_ice_relief()
	_build_megalopolis()
	sites.waterfront(self)


func set_zsd_open(open: bool) -> void:
	_zsd_is_open = open
	set_zsd_barriers(open)


func set_zsd_barriers(open: bool) -> void:
	for arm in _zsd_barriers:
		if arm != null and is_instance_valid(arm):
			arm.rotation_degrees.z = 88.0 if open else 0.0
	var mat := _emissive_material(Color(0.18, 0.95, 0.35) if open else Color(1.0, 0.1, 0.1), 3.5)
	for bulb in _zsd_lights:
		if bulb != null and is_instance_valid(bulb):
			bulb.material_override = mat


func is_zsd_open() -> bool:
	return _zsd_is_open


func _build_full_bay_hubs() -> void:
	_build_regional_hub("gsk_u_deda", "ГСК «У ДЕДА» · ЛЕСНОЙ АВТОРЫНОК", Color(1.0, 0.72, 0.32))
	_build_regional_hub("zelenogorsk", "ЗЕЛЕНОГОРСК · БАЗА ТК МАКСИМА", Color(0.55, 1.0, 0.68))
	_build_regional_hub("kronstadt", KRONSTADT_GARAGE_NAME.to_upper(), Color(1.0, 0.78, 0.38))
	_build_regional_hub("tunnel_s1", "ТОННЕЛЬ С-1 · КОТЛИН — БРОНКА", Color(1.0, 0.58, 0.20))
	_build_regional_hub("bronka", "БРОНКА · КЛАДБИЩЕ ЖЕЛЕЗА (НИКИТА)", Color(0.82, 0.62, 1.0))
	_build_regional_hub("pesochny", "ПЕСОЧНЫЙ · РАДИОМАСТЕРСКАЯ", Color("ffe28a"))
	_build_regional_hub("sertolovo", "СЕРТОЛОВО · УЗЕЛ СВЯЗИ", Color("83dcff"))
	_build_regional_hub("chernaya_rechka", "ЧЁРНАЯ РЕЧКА · РАДИОПОСТ", Color("80e6dc"))
	_build_regional_hub("arfa", "АРФА · ЛЕСНАЯ ЭСТРАДА", Color("ffd580"))
	_build_regional_hub("peterhof", "ПЕТЕРГОФ · ПАРКОВЫЕ АЛЛЕИ", Color(1.0, 0.82, 0.48))
	_build_regional_hub("kpp_strelna", "КПП «СТРЕЛЬНА» (6Б) · ЮЖНЫЙ ШЛЮЗ ЗСД", Color(1.0, 0.42, 0.34))
	_build_regional_hub("crystal_island", "МЫС РИФ · КРИСТАЛЬНЫЙ ОСТРОВ (ЕЛ-000007)", Color(0.42, 0.92, 1.0))


func _build_regional_hub(poi_id: String, title: String, glow_col: Color) -> void:
	if not pois.has(poi_id):
		return
	var root := Node3D.new()
	root.name = "Hub_" + poi_id
	root.position = above_ground(poi_position(poi_id), 0)
	add_child(root)
	match poi_id:
		"gsk_u_deda":
			_office(root, Vector3(3, 0, 22), PI - 0.14, "ГСК «У ДЕДА»", glow_col)
		"zelenogorsk":
			_office(root, Vector3(20.3, 0, -6.1), -1.55, "ТК МАКСИМА", glow_col)
		"kronstadt":
			_office(root, Vector3(1, 0, -19.8), -0.28, "ГАРАЖ .122", glow_col)
			_build_kronstadt_service_pad(root)
		"bronka":
			sites.place(root, "scrap_gate", _yard(root, Vector3(12, 0, 13), -2.4))
		"pesochny", "sertolovo":
			var lane := road_clearance_info(root.position.x, root.position.z)
			var side: Vector2 = lane.tangent.orthogonal()
			var titleplate := "РАДИО" if poi_id == "pesochny" else "СВЯЗЬ"
			_office(root, Vector3(side.x, 0, side.y) * 24.0, atan2(-side.x, -side.y), titleplate, glow_col)
		"peterhof":
			var pavilion := sites.place(root, "park_pavilion", _yard(root, Vector3(15, 0, -14), -0.82))
			_winter_lamp(pavilion, Vector3(0, 3, 0), glow_col)
		"arfa":
			var stage := sites.place(root, "park_pavilion", _yard(root, Vector3(30, 0, 12), -1.92))
			_winter_lamp(stage, Vector3(0, 3, 0), glow_col)
		"chernaya_rechka":
			_office(root, Vector3(11, 0, -27), -0.4, "ЭФИР", glow_col)
		"crystal_island":
			sites.place(root, "crystal_dome", _yard(root, Vector3(25, 0, -19), -0.92))
		"kpp_strelna":
			_plaza(root)
	if poi_id in Settlement.NORTH:
		preload("res://scripts/northern_scenery.gd").new().build(self, root, poi_id)
	var light := OmniLight3D.new()
	light.light_color = glow_col
	light.omni_range = 36.0
	light.light_energy = 4.2
	light.position = Vector3(0.0, 5.5, 4.0)
	root.add_child(light)
	_ground_ring(root.position.x, root.position.z, 14.0, glow_col)
	var sign := Label3D.new()
	sign.text = title
	sign.font_size = 58
	sign.modulate = glow_col
	sign.pixel_size = 0.018
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(-4.0, 6.2, 0.0)
	sign.visibility_range_begin = 20.0
	root.add_child(sign)


func _yard(hub: Node3D, offset: Vector3, yaw: float) -> Transform3D:
	var pose := road_transform(hub.position + offset, Basis(Vector3.UP, yaw) * Vector3.FORWARD)
	pose.origin -= hub.position
	return pose


func _office(hub: Node3D, offset: Vector3, yaw: float, title: String, tint: Color) -> void:
	var office := sites.place(hub, "garage_office", _yard(hub, offset, yaw))
	var sign := Label3D.new()
	sign.name = "Plate"
	sign.text = title
	sign.font_size = 80
	sign.pixel_size = 0.008
	sign.modulate = Color("1a2934")
	sign.outline_size = 0
	sign.position = Vector3(5.5, 5.88, 5.92)
	sign.visibility_range_end = 145
	office.add_child(sign)
	sign.double_sided = false
	preload("res://scripts/sign_label_fit.gd").fit(sign, Vector2(5.6, 0.68), Vector2(0.09, 0.05), sign.pixel_size)
	_winter_lamp(office, Vector3(5.5, 5.1, 1.4), tint)
	_winter_lamp(office, Vector3(5.5, 6.4, 6.45), tint)


func _plaza(hub: Node3D) -> void:
	var lane := road_clearance_info(hub.position.x, hub.position.z)
	var axis := Vector3(lane.tangent.x, 0, lane.tangent.y)
	var pose := road_transform(hub.position - axis * 140, -axis)
	pose.origin -= hub.position
	plaza = sites.place(hub, "toll_plaza", pose)
	for x in [-PLAZA_LANE_M, PLAZA_LANE_M]:
		var pivot := Node3D.new()
		pivot.position = Vector3(x - 3.25, 1.24, 6.62)
		_place_box(plaza, pivot.position - Vector3.UP * 0.23, Vector3(0.38, 0.78, 0.46), Color("ce231f"), true)
		plaza.add_child(pivot)
		_place_box(pivot, Vector3(2.92, 0, 0), Vector3(5.84, 0.18, 0.19), Color("e6e5db"), true)
		for i in 6:
			_place_box(pivot, Vector3(0.49 + i * 0.96, 0, 0), Vector3(0.43, 0.19, 0.2), Color("ce231f"), false)
		_zsd_barriers.append(pivot)
		for side in [-1, 1]:
			var bulb := _place_sphere_ret(plaza, Vector3(x + 0.45, 6.28, side * 6.27), 0.34, _emissive_material(Color.RED, 3.5))
			_zsd_lights.append(bulb)
		_winter_lamp(plaza, Vector3(x, 5.1, 2), Color("ffda9d"))
	set_zsd_barriers(_zsd_is_open)


func _build_kronstadt_service_pad(hub: Node3D) -> void:
	var pos := kronstadt_service_position()
	_ground_ring(pos.x, pos.z, KRONSTADT_SERVICE_RADIUS, Color("76c7d4"))
	var pad := Node3D.new()
	pad.name = "ServicePad"
	pad.position = pos - hub.position
	hub.add_child(pad)
	var sign := Label3D.new()
	sign.text = "ГАРАЖ .122\nРЕМОНТ И ТЮНИНГ"
	sign.position = Vector3(0.0, 4.0, 0.0)
	sign.font_size = 52
	sign.pixel_size = 0.014
	sign.modulate = Color("a5e5ed")
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.visibility_range_end = 160.0
	pad.add_child(sign)
	_winter_lamp(pad, Vector3(0.0, 5.0, 0.0), Color("a5e5ed"))


func _instantiate_landmark_glb(path: String, parent: Node3D) -> Node3D:
	if not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var visual := packed.instantiate() as Node3D
	if visual == null:
		return null
	visual.name = "Visual"
	parent.add_child(visual)
	return visual


func _place_collider_box(parent: Node3D, pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = WORLD_LAYER
	body.position = pos
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	parent.add_child(body)


func _ground_ring(x: float, z: float, radius: float, color: Color) -> void:
	# A flat translucent disc can cover the tires on the downhill side of a depot.
	var st := RoadSurface.new(self, Color.WHITE)
	# Clear the 6 cm lip of the tilted fuel-station slab where the ring crosses it.
	var center := Vector3(x, 0.07, z)
	for i in 48:
		var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.0)
		var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * ((i + 1) % 48) / 48.0)
		st.strip(center + a * radius, center + a * (radius - 0.22),
			center + b * radius, center + b * (radius - 0.22), Vector2.ZERO, Vector2.ONE)
	var ring := MeshInstance3D.new()
	ring.mesh = st.commit()
	ring.material_override = _emissive_material(color, 1.0, true)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ring)


func _winter_lamp(parent: Node3D, pos: Vector3, tint: Color) -> void:
	var lamp := SpotLight3D.new()
	lamp.name = "WinterLamp" + str(parent.get_child_count())
	lamp.position = pos
	lamp.rotation_degrees.x = -90
	lamp.spot_range = 13.5
	lamp.spot_angle = 59.0
	lamp.spot_angle_attenuation = 0.85
	lamp.light_color = tint.lerp(Color("ffbd78"), 0.32) if tint.r > tint.b else tint
	lamp.light_energy = 6.0
	lamp.light_specular = 0.3
	lamp.light_volumetric_fog_energy = 1.8
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 100.0
	lamp.distance_fade_length = 45.0
	parent.add_child(lamp)


func _build_garage() -> void:
	var poi: Dictionary = pois.get("sestroretsk_garage", {})
	var x := float(poi.get("x", 0.0))
	var z := float(poi.get("z", 0.0))
	var y := sample_height(x, z)
	var root := Node3D.new()
	root.name = "SestroretskGarage"
	root.position = Vector3(x, y, z)
	add_child(root)
	var visual := _instantiate_landmark_glb("res://assets/models/buildings/garage_box.glb", root)
	if visual != null:
		PropBatch.flatten_static(visual)
		root.position.y -= 0.20
		_place_collider_box(root, Vector3(0, 0.19, 0), Vector3(9.48, 0.385, 6.28))
		# Simple perimeter colliders leaving the wide +Z doorway & forecourt open.
		_place_collider_box(root, Vector3(0.0, 2.3, -3.1), Vector3(9.6, 4.6, 0.5))
		_place_collider_box(root, Vector3(-4.7, 2.3, 0.0), Vector3(0.5, 4.6, 6.4))
		_place_collider_box(root, Vector3(4.7, 2.3, 0.0), Vector3(0.5, 4.6, 6.4))
		_place_collider_box(root, Vector3(3.1, 2.3, 3.1), Vector3(3.4, 4.6, 0.5))
	else:
		_place_box(root, Vector3(0.0, 1.6, 0.0), Vector3(9.0, 3.2, 6.0), Color(0.30, 0.24, 0.20), true)
		_place_box(root, Vector3(0.0, 3.5, 0.0), Vector3(9.6, 0.6, 6.6), Color(0.75, 0.80, 0.86), true)
		_place_box(root, Vector3(-1.4, 1.35, 3.04), Vector3(3.8, 2.6, 0.08), Color(0.18, 0.22, 0.24), false)
		_place_emissive_box(root, Vector3(2.4, 1.85, 3.04), Vector3(1.8, 1.0, 0.08), Color(1.0, 0.72, 0.32), 2.0)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.74, 0.40)
	light.omni_range = 26.0
	light.light_energy = 2.2
	_winter_lamp(root, Vector3(-1.35, 4.1, 3.6), Color("ffd294"))
	light.position = Vector3(-1.0, 4.1, 5.2)
	root.add_child(light)
	RouteProps.decorate_garage(root)
	var workshop := ServiceBay.new()
	root.add_child(workshop)
	workshop.garage(self)
	# Slope the entry from the sill to the ground, then follow the terrain through spawn.
	var apron := RoadSurface.new(self, Color.WHITE)
	var gate_y := root.position.y + 0.3825
	var a := Vector3(x - 7, gate_y - sample_height(x - 7, z + 3.14), z + 3.14)
	var b := Vector3(x + 7, gate_y - sample_height(x + 7, z + 3.14), z + 3.14)
	var c := Vector3(x - 7, 0.018, z + 8)
	var d := Vector3(x + 7, 0.018, z + 8)
	apron.strip(a, b, c, d, Vector2.ZERO, Vector2.ONE)
	apron.strip(c, d, c + Vector3.BACK * 10, d + Vector3.BACK * 10, Vector2.ZERO, Vector2.ONE)
	var pad := MeshInstance3D.new()
	pad.name = "GarageApron"
	pad.mesh = apron.commit()
	pad.material_override = Surfaces.cladding("concrete")
	pad.visibility_range_end = 900.0
	add_child(pad)
	_build_surface_collider(pad.mesh, "GarageApronCollider")
	PropBatch.cull_ranges(root, 320.0, 110.0, 2200.0)


func _build_azs() -> void:
	var poi: Dictionary = pois.get("sestroretsk_azs", {})
	var x := float(poi.get("x", 0.0))
	var z := float(poi.get("z", 0.0))
	var y := sample_height(x, z)
	var root := Node3D.new()
	root.name = "AZS14"
	root.position = Vector3(x, y, z)
	add_child(root)
	var visual := _instantiate_landmark_glb("res://assets/models/buildings/azs_14.glb", root)
	if visual != null:
		# Place the 20 cm GLB slab along the slope, with a low lip at the approaches.
		var dx := sample_height(x + 1, z) - sample_height(x - 1, z)
		var dz := sample_height(x, z + 1) - sample_height(x, z - 1)
		root.basis = Basis(Quaternion(Vector3.UP, Vector3(-dx, 2, -dz).normalized()))
		root.position.y -= 0.17
		_place_collider_box(root, Vector3(0, 0.10, 0), Vector3(25, 0.20, 20))
		# Independent metric colliders matching 1:1 pillars, dispensers, EV station & rear kiosk (4.5 m canopy clear!).
		for pillar in [Vector3(-6.8, 2.25, -3.6), Vector3(6.8, 2.25, -3.6), Vector3(-6.8, 2.25, 3.6), Vector3(6.8, 2.25, 3.6)]:
			_place_collider_box(root, pillar, Vector3(0.65, 4.5, 0.65))
		_place_collider_box(root, Vector3(-3.0, 0.9, 0.0), Vector3(1.8, 1.8, 3.6))
		_place_collider_box(root, Vector3(3.5, 1.1, 1.5), Vector3(1.2, 2.2, 1.2))
		_place_collider_box(root, Vector3(2.5, 1.55, -6.4), Vector3(4.6, 3.1, 3.2))
		_place_collider_box(root, Vector3(9.4, 3.2, 3.6), Vector3(1.2, 6.4, 0.8))
	else:
		_place_box(root, Vector3(0.0, 4.2, 0.0), Vector3(16.0, 0.6, 9.0), Color(0.42, 0.46, 0.50), true)
		_place_emissive_box(root, Vector3(0.0, 4.25, 4.54), Vector3(15.6, 0.22, 0.08), Color(1.0, 0.62, 0.16), 2.2)
		_place_emissive_box(root, Vector3(0.0, 4.25, -4.54), Vector3(15.6, 0.22, 0.08), Color(1.0, 0.62, 0.16), 2.2)
		for pillar in [Vector3(-6.5, 2.1, -3.5), Vector3(6.5, 2.1, -3.5), Vector3(-6.5, 2.1, 3.5), Vector3(6.5, 2.1, 3.5)]:
			_place_box(root, pillar, Vector3(0.55, 4.2, 0.55), Color(0.35, 0.36, 0.38), true)
		_place_box(root, Vector3(-3.0, 0.9, 0.0), Vector3(1.2, 1.8, 0.8), Color(0.55, 0.32, 0.24), true)
		_place_box(root, Vector3(3.5, 1.0, 1.5), Vector3(1.6, 2.0, 1.0), Color(0.26, 0.40, 0.30), true)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.78, 0.45)
	light.omni_range = 34.0
	light.light_energy = 2.7
	for x_offset in [-4.8, 4.8]:
		_winter_lamp(root, Vector3(x_offset, 4.88, 1.2), Color("fff1d2"))
	light.position = Vector3(0.0, 4.1, 0.0)
	root.add_child(light)
	var sign := Label3D.new()
	sign.text = "АЗС №14 · НОЧНОЙ ТАРИФ 4.92 ₽"
	sign.font_size = 56
	sign.modulate = Color(1.0, 0.84, 0.46)
	sign.pixel_size = 0.016
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0.0, 7.6, 0.0)
	root.add_child(sign)
	RouteProps.decorate_azs(root)
	if visual != null:
		Station.landmark(self, root, visual)
		PropBatch.flatten_static(visual, [], true)
	_ground_ring(x, z, 12.0, Color(1.0, 0.58, 0.18))
	PropBatch.cull_ranges(root, 320.0, 110.0, 2200.0)


func _build_fuel_posts() -> void:
	for poi: Dictionary in pois.values():
		if not poi.has("yaw"):
			continue
		var post: Node3D = FuelPost.new(self, poi)
		add_child(post)
		_ground_ring(poi.x, poi.z, 12.0, Color(1.0, 0.58, 0.18))


func _build_dps_post() -> void:
	var poi: Dictionary = pois.get("dam_dps_post", {})
	var x := float(poi.get("x", 0.0))
	var z := float(poi.get("z", 0.0))
	var y := sample_height(x, z)
	# Place the 3x3m DPS radar booth strictly perpendicular OFF the dam roadway on the shoulder, facing the road.
	var shoulder := find_roadside_spot(Vector3(x, y, z), 5.0)
	dps_post_position = shoulder
	var root := Node3D.new()
	root.name = "DamDPSPost"
	root.position = shoulder
	var road_pt := nearest_road_point(shoulder)
	var to_road := Vector3(road_pt.x - shoulder.x, 0.0, road_pt.z - shoulder.z)
	if to_road.length_squared() > 0.01:
		root.basis = Basis.looking_at(to_road.normalized(), Vector3.UP)
	add_child(root)
	var visual := _instantiate_landmark_glb("res://assets/models/buildings/dps_post.glb", root)
	if visual != null:
		PropBatch.flatten_static(visual, ["RadarDishPivot", "SearchlightMount"])
		_place_collider_box(root, Vector3(0.0, 1.75, 0.0), Vector3(5.2, 3.5, 4.2))
		var dish_hook := visual.find_child("RadarDishPivot", true, false) as Node3D
		if dish_hook != null:
			_dps_dish = dish_hook
		else:
			_dps_dish = Node3D.new()
			_dps_dish.position = Vector3(0.0, 3.6, 0.0)
			root.add_child(_dps_dish)
		var spot_hook := visual.find_child("SearchlightMount", true, false) as Node3D
		_dps_spot = SpotLight3D.new()
		_dps_spot.light_color = Color(1.0, 0.92, 0.74)
		_dps_spot.spot_range = 48.0
		_dps_spot.light_energy = 6.5
		_dps_spot.spot_angle = 32.0
		if spot_hook != null:
			spot_hook.add_child(_dps_spot)
		else:
			_dps_spot.position = Vector3(0.0, 3.65, -1.65)
			root.add_child(_dps_spot)
	else:
		# Procedural fallback if GLB is unavailable.
		_place_box(root, Vector3(0.0, 1.4, 0.0), Vector3(3.0, 2.8, 3.0), Color(0.9, 0.9, 0.92), true)
		_place_box(root, Vector3(0.0, 0.6, 0.0), Vector3(3.1, 1.2, 3.1), Color(0.08, 0.08, 0.1), true)
		_place_box(root, Vector3(0.0, 2.0, 0.0), Vector3(3.1, 1.0, 3.1), Color(0.08, 0.08, 0.1), true)
		_place_emissive_box(root, Vector3(0.0, 1.95, -1.58), Vector3(1.9, 0.65, 0.08), Color(0.82, 0.92, 1.0), 1.8)
		_place_sphere(root, Vector3(-0.6, 2.95, 0.0), 0.16, _emissive_material(Color(0.15, 0.45, 1.0), 3.2))
		_place_sphere(root, Vector3(0.6, 2.95, 0.0), 0.16, _emissive_material(Color(1.0, 0.15, 0.15), 3.2))
		_dps_dish = Node3D.new()
		_dps_dish.position = Vector3(0.0, 3.2, 0.0)
		root.add_child(_dps_dish)
		_place_box(_dps_dish, Vector3(0.0, 0.0, 0.0), Vector3(0.2, 1.0, 0.2), Color(0.3, 0.3, 0.32), true)
		var dish := CylinderMesh.new()
		dish.top_radius = 0.1
		dish.bottom_radius = 1.1
		dish.height = 0.3
		dish.material = _emissive_material(Color(0.9, 0.92, 0.95), 0.4)
		var dish_instance := MeshInstance3D.new()
		dish_instance.mesh = dish
		dish_instance.position = Vector3(0.0, 1.2, 0.0)
		dish_instance.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		_dps_dish.add_child(dish_instance)
		_dps_spot = SpotLight3D.new()
		_dps_spot.light_color = Color(1.0, 0.9, 0.7)
		_dps_spot.spot_range = 45.0
		_dps_spot.light_energy = 6.0
		_dps_spot.spot_angle = 30.0
		_dps_spot.position = Vector3(0.0, 3.4, 0.0)
		root.add_child(_dps_spot)


func _build_ice_relief() -> void:
	var root := Node3D.new()
	root.name = "IceRelief"
	add_child(root)
	var mound := SphereMesh.new()
	mound.radius = 1.0
	mound.height = 2.0
	mound.radial_segments = 24
	mound.rings = 8
	var powder := Surfaces.snow().duplicate() as ShaderMaterial
	powder.set_shader_parameter("scaled_drift", true)
	mound.material = powder
	var drifts: Array[Transform3D] = []
	for i in snowdrift_centers.size():
		var c := snowdrift_centers[i]
		var radius := snowdrift_radii[i]
		var dimensions := Vector3(radius, snowdrift_depths[i] + DRIFT_SINK, radius)
		drifts.append(Transform3D(Basis.from_scale(dimensions), above_ground(c, -DRIFT_SINK)))
	_place_chunks(root, "Snowdrifts", mound, drifts, [], 1200.0, false)
	var patch := CylinderMesh.new()
	patch.top_radius = 1.0
	patch.bottom_radius = 1.0
	patch.height = 0.04
	patch.radial_segments = 24
	patch.rings = 1
	patch.material = _solid_material(Color(0.04, 0.08, 0.14))
	var patches: Array[Transform3D] = []
	for i in thin_ice_centers.size():
		var radius := thin_ice_radii[i]
		patches.append(Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), thin_ice_centers[i] + Vector3.UP * 0.04))
	_place_chunks(root, "ThinIce", patch, patches, [], 1200.0, false)
	var ridges: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 424
	var chunk := PropBatch.shape("props", "ice_hummock")
	var hummock_count := 0
	var attempts := 0
	while hummock_count < 60 and attempts < 800:
		attempts += 1
		var hx := rng.randf_range(-1400.0, -400.0)
		var hz := rng.randf_range(300.0, 2200.0)
		if sample_height(hx, hz) > 0.5:
			continue
		if float(road_clearance_info(hx, hz).edge_dist) < 9.0:
			continue
		var size := rng.randf_range(2.0, 7.0)
		var height := rng.randf_range(1.2, 3.5)
		_place_hummock(root, ridges, Vector3(hx, 0.0, hz), size, height, rng.randf_range(0.0, TAU))
		_winch_anchors.append(Vector3(hx, 0.9, hz))
		hummock_count += 1
	_place_chunks(root, "Hummocks", chunk, ridges, [], 520.0, true)


func _place_hummock(parent: Node3D, ridges: Array[Transform3D], pos: Vector3, size: float, height: float, yaw: float) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = WORLD_LAYER
	body.collision_mask = WORLD_LAYER
	body.position = pos
	body.rotation.y = yaw
	parent.add_child(body)
	for row in [-1, 0, 1]:
		var spin := Basis(Vector3.UP, rng_f() + (PI if row == 0 else 0.0))
		var dimensions := Vector3(size * 0.24, height * (0.9 if row == 0 else 0.6), size * 0.58)
		ridges.append(body.transform * Transform3D(spin * Basis.from_scale(dimensions), Vector3.BACK * row * size * 0.3))
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(size, height, size)
	collider.shape = shape
	collider.position = Vector3(0.0, height * 0.5, 0.0)
	body.add_child(collider)


func rng_f() -> float:
	return _rng.randf_range(-0.25, 0.25)


func _build_megalopolis() -> void:
	var poi: Dictionary = pois.megalopolis_spire
	capital = Megalopolis.new()
	capital.name = "Megalopolis"
	capital.position = Vector3(poi.x, 0, poi.z)
	add_child(capital)
	_spire_beacon = capital.build(sites, _ice)
	towns = TownLights.new()
	towns.build(self)
	add_child(towns)


# --------------------------------------------------------------------------
# Environment & snow
# --------------------------------------------------------------------------

func _build_environment() -> void:
	var world_environment := WorldEnvironment.new()
	add_child(world_environment)
	_moon = DirectionalLight3D.new()
	add_child(_moon)
	var res := CityVisuals.apply_winter_atmosphere(world_environment, _moon)
	_env = res.env
	_sky_material = res.sky_material
	update_time_of_day(0.0)


var _storm := 0.0
var invitation := false


func winter_fog(intensity: float) -> void:
	_storm = clampf(intensity, 0.0, 1.0)
	if _env == null:
		return
	capital.weather(0.0 if invitation else _day, 0.0 if invitation else _storm)
	towns.weather(_day, _storm)
	var clear := _sky_material.sky_horizon_color.lerp(Color(0.40, 0.51, 0.69), 0.7)
	var daylight := smoothstep(0.0, 1.0, _day)
	var mist := Color(0.139, 0.17, 0.225).lerp(clear, daylight)
	var snowstorm := Color(0.225, 0.273, 0.355).lerp(Color(0.54, 0.62, 0.74), daylight)
	_env.fog_light_color = mist.lerp(snowstorm, _storm)
	_env.fog_density = 0.00016 if invitation else lerpf(0.00042, 0.0046, _storm)


func set_detail(shading: bool, beams: bool, shadow_distance: float) -> void:
	_env.ssao_enabled = shading
	_env.volumetric_fog_enabled = beams
	_moon.directional_shadow_max_distance = shadow_distance


func update_time_of_day(hour: float) -> void:
	## Eternal December night: deep darkness 21:00-06:00, slightly lighter leaden twilight 07:00-17:00.
	_day = CityVisuals.update_atmosphere_time(_env, _sky_material, _moon, hour)
	capital.stars.time(hour)
	winter_fog(_storm)


func _build_snow() -> void:
	snow = preload("res://scenes/snow.tscn").instantiate() as GPUParticles3D
	add_child(snow)


# --------------------------------------------------------------------------
# Rovers
# --------------------------------------------------------------------------

func _spawn_rovers() -> void:
	var ice: Dictionary = pois.get("ice_ramp_sestroretsk", {})
	var ix := float(ice.get("x", -233.0))
	var iz := float(ice.get("z", 334.0))
	var burlak_points := PackedVector3Array()
	for i in 4:
		burlak_points.append(Vector3(ix + i * 40.0, 0.0, iz + sin(i * 1.3) * 60.0))
	_spawn_rover("res://assets/models/rovers/rover_burlak.glb", Vector3(ix, sample_height(ix, iz), iz), burlak_points, true)
	for street in preload("res://scripts/post.gd").new().streets(self):
		_spawn_rover("res://assets/models/rovers/rover_ryzhik.glb", street.rounds[0][0], [], false, street)
	var od_x := -600.0
	var od_z := 900.0
	var odi_points := PackedVector3Array()
	for i in 5:
		odi_points.append(Vector3(od_x + i * 55.0, 0.0, od_z + cos(i * 0.9) * 90.0))
	_spawn_rover("res://assets/models/rovers/rover_odichavshy.glb", Vector3(od_x, sample_height(od_x, od_z), od_z), odi_points, false)


func _spawn_rover(path: String, position: Vector3, patrol: PackedVector3Array, searchlight: bool, street := {}) -> void:
	var packed: PackedScene = load(path)
	if packed == null:
		return
	var instance: Node3D = packed.instantiate()
	if "ryzhik" in path:
		instance.name = "Rover_ryzhik"
	elif "burlak" in path:
		instance.name = "Rover_burlak"
	elif "odichavshy" in path:
		instance.name = "Rover_odichavshy"
	instance.position = position
	add_child(instance)
	PropBatch.cull_ranges(instance, 280.0, 120.0, 500.0)
	_rovers.append(instance)
	var agent := RoverAgent.new()
	agent.world = self
	agent.patrol_points = patrol
	agent.searchlight = searchlight
	if not street.is_empty():
		couriers.append(agent)
		agent.assign(street, couriers.size())
	instance.add_child(agent)
	_agents.append(agent)
	agent.tree_exiting.connect(_agents.erase.bind(agent), CONNECT_ONE_SHOT)


func courier_positions() -> PackedVector3Array:
	var positions := PackedVector3Array()
	for agent in couriers:
		positions.append(agent.get_parent().global_position)
	return positions


func rover_room(body: Node3D, positions := courier_positions()) -> float:
	var room := INF
	var pose := body.global_transform
	for point in positions:
		var offset := point - pose.origin
		if offset.length_squared() > 900 or absf(offset.y) > 3.0:
			continue
		var ahead := -offset.dot(pose.basis.z)
		if ahead > 0 and absf(offset.dot(pose.basis.x)) < 2.0:
			if ahead <= 8.0:
				return 0.0
			room = minf(room, ahead - 8.0)
	return room


# --------------------------------------------------------------------------
# Primitives & materials
# --------------------------------------------------------------------------

func _place_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, collision: bool) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = _solid_material(color)
	var instance := MeshInstance3D.new()
	instance.mesh = box
	instance.position = pos
	parent.add_child(instance)
	if collision:
		var body := StaticBody3D.new()
		body.collision_layer = WORLD_LAYER
		body.collision_mask = WORLD_LAYER
		body.position = pos
		parent.add_child(body)
		var shape := BoxShape3D.new()
		shape.size = size
		var collider := CollisionShape3D.new()
		collider.shape = shape
		body.add_child(collider)


func _place_sphere(parent: Node3D, pos: Vector3, radius: float, material: Material) -> void:
	_place_sphere_ret(parent, pos, radius, material)


func _place_sphere_ret(parent: Node3D, pos: Vector3, radius: float, material: Material) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = sphere
	instance.position = pos
	parent.add_child(instance)
	return instance


func _place_emissive_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, energy: float) -> void:
	var box := BoxMesh.new()
	box.size = size
	box.material = _emissive_material(color, energy)
	var instance := MeshInstance3D.new()
	instance.mesh = box
	instance.position = pos
	parent.add_child(instance)


func _load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	return ResourceLoader.load(path) as Texture2D


func _solid_material(color: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	return material


func _emissive_material(color: Color, energy: float, transparent := false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if transparent:
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.albedo_color.a = 0.35
	return material


func _load_json(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("Cannot open " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		return parsed
	return {}


func _process(delta: float) -> void:
	_time += delta
	if _dps_dish != null:
		_dps_dish.rotate_y(delta * 1.8)
	if _dps_spot != null:
		_dps_spot.rotation_degrees.y = sin(_time * 0.7) * 70.0
	if _spire_beacon != null:
		_spire_beacon.light_energy = 6.0 + 4.0 * sin(_time * 2.2)
	if snow != null and follow_target != null:
		snow.position = follow_target.global_position
