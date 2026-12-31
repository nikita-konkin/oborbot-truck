extends RefCounted
## One surveyed alignment for the two paved approaches, ramps and elevated deck.

const RAMP := 240.0

var route := Curve3D.new()
var water := Vector2(INF, -INF)
var north := Vector3.ZERO
var south := Vector3.ZERO


func _init(world: WorldBuilder, points: Array) -> void:
	route.bake_interval = 4.0
	for point: Array in points:
		route.add_point(Vector3(point[0], 0, point[2]))
	for i in range(0, int(route.get_baked_length()), 30):
		var spot := route.sample_baked(i)
		if world.sample_height(spot.x, spot.z) <= 0.05:
			water.x = minf(water.x, i)
			water.y = i
	assert(water.x > RAMP and water.y + RAMP < route.get_baked_length(), "ZSD lacks room for the coastal ramps")
	north = world.above_ground(route.sample_baked(water.x - RAMP), world._road_layer_raise("zsd"))
	south = world.above_ground(route.sample_baked(water.y + RAMP), world._road_layer_raise("zsd"))


func approaches() -> Array:
	var roads := []
	for interval: Vector2 in [Vector2(0, water.x - RAMP + 0.5), Vector2(water.y + RAMP - 0.5, route.get_baked_length())]:
		var points := []
		var steps := ceili((interval.y - interval.x) / 8.0)
		for i in steps + 1:
			var spot := route.sample_baked(lerpf(interval.x, interval.y, float(i) / steps))
			points.append([spot.x, 0, spot.z])
		roads.append({"kind": "zsd", "pts": points})
	return roads


func height(x: float, z: float, ground: float) -> float:
	if z < north.z or z > south.z:
		return ground
	var distance := route.get_closest_offset(Vector3(x, 0, z))
	var rise := clampf((distance - water.x) / RAMP + 1.0, 0, 1)
	var fall := clampf((distance - water.y) / RAMP, 0, 1)
	return lerpf(lerpf(north.y, deck(), rise), south.y, fall)


func deck() -> float:
	return maxf(12.0, maxf(north.y, south.y))


func below(spot: Vector3, ground: float) -> bool:
	return spot.x > south.x - 12 and spot.x < north.x + 12 and height(spot.x, spot.z, ground) > maxf(ground, spot.y) + 0.6
