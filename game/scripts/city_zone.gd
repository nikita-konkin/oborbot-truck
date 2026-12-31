extends RefCounted
## Closed land of the Megalopolis, bounded by the perimeter line.
##
## The line runs from the eastern edge of the map past Lakhta, over the ice and
## past Strelna to the southern edge. Everything behind it belongs to the city,
## far beyond the map as well, so nobody can go around its ends.

const LINE: Array[Vector2] = [
	Vector2(4378, 1750), Vector2(2900, 2700), Vector2(2150, 3000), Vector2(2150, 4300),
	Vector2(2040, 7700), Vector2(2040, 8616),
]
const BEYOND: Array[Vector2] = [Vector2(2040, 20000), Vector2(20000, 20000), Vector2(20000, 1750)]
const OPEN_ROADS := ["highway", "dam", "secondary"]
const GATE_GAP := 40.0

var _border := PackedVector2Array(LINE + BEYOND)


func covers(pos: Vector3) -> bool:
	return pos.x > 2000.0 and pos.z > 1700.0 and Geometry2D.is_point_in_polygon(Vector2(pos.x, pos.z), _border)


func gates(roads: Array) -> Array[Vector3]:
	var found: Array[Vector3] = []
	for road: Dictionary in roads:
		if road.kind not in OPEN_ROADS:
			continue
		for i in range(1, road.pts.size()):
			for side in range(1, LINE.size()):
				var spot: Variant = Geometry2D.segment_intersects_segment(
					Vector2(road.pts[i - 1][0], road.pts[i - 1][2]), Vector2(road.pts[i][0], road.pts[i][2]), LINE[side - 1], LINE[side])
				if spot != null and not found.any(func(gate: Vector3) -> bool: return Vector2(gate.x, gate.z).distance_to(spot) < GATE_GAP):
					found.append(Vector3(spot.x, 0.0, spot.y))
	return found


func outward(pos: Vector3) -> Vector3:
	for side in range(1, LINE.size()):
		if Geometry2D.get_closest_point_to_segment(Vector2(pos.x, pos.z), LINE[side - 1], LINE[side]).distance_to(Vector2(pos.x, pos.z)) < 1.0:
			var along := LINE[side - 1].direction_to(LINE[side])
			var away := Vector3(-along.y, 0.0, along.x)
			return -away if covers(pos + away * 5.0) else away
	return Vector3.LEFT
