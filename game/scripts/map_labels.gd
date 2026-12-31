extends RefCounted
## Finds a free place on the map for every caption, so that no caption covers
## another one or a marker. Earlier captions have the first choice of a place.

const HEIGHT := 16.0
const RINGS := [11.0, 28.0, 46.0, 66.0, 90.0]
const SIDES := [
	Vector2(1, 0), Vector2(-1, 0), Vector2(0, -1), Vector2(0, 1),
	Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(-1, 1),
]

var _bounds: Rect2
var _taken: Array[Rect2] = []


func _init(bounds: Rect2, markers: Array[Rect2]) -> void:
	_bounds = bounds.grow(-3.0)
	_taken = markers.duplicate()


func place(spot: Vector2, width: float) -> Rect2:
	var best := Rect2()
	var least := INF
	for ring: float in RINGS:
		for side: Vector2 in SIDES:
			var box := _box(spot, Vector2(width, HEIGHT), side, ring)
			var cost := _covered(box)
			if cost < least:
				least = cost
				best = box
			if cost == 0.0:
				_taken.append(best)
				return best
	_taken.append(best)
	return best


func _box(spot: Vector2, size: Vector2, side: Vector2, ring: float) -> Rect2:
	var corner := spot + side * ring + Vector2(side.x - 1.0, side.y - 1.0) * 0.5 * size
	return Rect2(corner.clamp(_bounds.position, _bounds.end - size), size)


func _covered(box: Rect2) -> float:
	return _taken.reduce(func(sum: float, other: Rect2) -> float: return sum + box.grow(1.0).intersection(other).get_area(), 0.0)
