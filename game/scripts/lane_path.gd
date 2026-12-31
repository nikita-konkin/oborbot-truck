extends RefCounted
## The lane a truck follows on a real trip. A road centre line is smoothed and
## shifted to the right. It starts where the truck stands, turning round first if
## the way leads back, and ends on the shoulder so that others can drive past.

const LANE_M := 2.4
const PARK_M := 5.2
const STEP_M := 3.0
const BLEND_M := 21.0
const SOFTENING := 12
const GRIP := 4.0
const BRAKE := 4.0
const CRAWL := 3.5
const EASE_M := 6.0
const REACH_M := 90.0
const CORNER_M := 6.0
const FOLD := 2.4

var _points := PackedVector2Array()
var _marks := PackedFloat32Array()
var _paces := PackedFloat32Array()
var _skew := 0.0


func _init(centre: PackedVector2Array, heading := Vector2.ZERO, offset := LANE_M, short := 0.0, centreline := false, parking := PARK_M) -> void:
	var line := _softened(_even(_clean(centre), short), 6 if centreline else SOFTENING)
	var back := heading != Vector2.ZERO and heading.dot(line[1] - line[0]) < 0.0
	var lengths := _lengths(line)
	if back:
		_turn(line[0], heading.normalized(), offset)
	var start := LANE_M if back else offset
	for i in line.size():
		var along := line[mini(i + 2, line.size() - 1)] - line[maxi(i - 2, 0)]
		var side := lerpf(start, LANE_M, clampf(lengths[i] / BLEND_M, 0.0, 1.0))
		side = lerpf(parking, side, clampf((lengths[-1] - lengths[i]) / BLEND_M, 0.0, 1.0))
		var spot := line[i] if centreline else line[i] + along.normalized().orthogonal() * -side
		if _points.is_empty() or (spot - _points[-1]).dot(along) > 0.0:
			_points.append(spot)
	_marks = _lengths(_points)
	if heading != Vector2.ZERO:
		_skew = self.heading(0.0).angle_to(heading)
	_paces.resize(_marks.size())
	for i in range(_marks.size() - 1, -1, -1):
		var curve := absf(heading(_marks[i] - 3.0).angle_to(heading(_marks[i] + 3.0))) / 6.0
		var limit := maxf(CRAWL, sqrt(GRIP / maxf(curve, 0.001)))
		if i < _marks.size() - 1:
			limit = minf(limit, sqrt(_paces[i + 1] ** 2 + 2.0 * BRAKE * (_marks[i + 1] - _marks[i])))
		_paces[i] = limit


func length() -> float:
	return _marks[-1]


func point(distance: float) -> Vector2:
	var next := clampi(_marks.bsearch(distance), 1, _marks.size() - 1)
	var span := maxf(_marks[next] - _marks[next - 1], 0.001)
	return _points[next - 1].lerp(_points[next], clampf((distance - _marks[next - 1]) / span, 0.0, 1.0))


func heading(distance: float) -> Vector2:
	var at := clampf(distance, 0.0, length())
	var reach := clampf(minf(at, length() - at), 0.3, 1.8)
	return (point(at + reach) - point(at - reach)).normalized().rotated(_skew * maxf(0.0, 1.0 - at / EASE_M))


func pace(distance: float) -> float:
	return _paces[mini(_marks.bsearch(distance), _paces.size() - 1)]


func nearest(spot: Vector2) -> float:
	var best := 0.0
	var gap := INF
	var distance := 0.0
	while distance <= minf(REACH_M, length()):
		var away := point(distance).distance_squared_to(spot)
		if away < gap:
			gap = away
			best = distance
		distance += 1.0
	return best


# Thinned road points can run past a turn and back, which no truck can follow.
func _clean(line: PackedVector2Array) -> PackedVector2Array:
	var clean := PackedVector2Array([line[0]])
	for i in range(1, line.size()):
		while clean.size() > 1 and absf((clean[-1] - clean[-2]).angle_to(line[i] - clean[-1])) > FOLD:
			clean.remove_at(clean.size() - 1)
		if clean[-1].distance_to(line[i]) > 1.0 or i == line.size() - 1:
			clean.append(line[i])
	return clean


func _even(line: PackedVector2Array, short: float) -> PackedVector2Array:
	var marks := _lengths(line)
	var end := maxf(CORNER_M, marks[-1] - short)
	var count := maxi(2, ceili(end / STEP_M))
	var even := PackedVector2Array()
	var next := 1
	for i in count + 1:
		var at := end * i / count
		while next < line.size() - 1 and marks[next] < at:
			next += 1
		var span := maxf(marks[next] - marks[next - 1], 0.001)
		even.append(line[next - 1].lerp(line[next], clampf((at - marks[next - 1]) / span, 0.0, 1.0)))
	return even


func _softened(line: PackedVector2Array, passes: int) -> PackedVector2Array:
	for turn in passes:
		var soft := line.duplicate()
		for i in range(1, line.size() - 1):
			soft[i] = (line[i - 1] + line[i] * 2.0 + line[i + 1]) / 4.0
		line = soft
	return line


func _turn(centre: Vector2, heading: Vector2, offset: float) -> void:
	var right := heading.orthogonal() * -1.0
	var middle := centre + right * (offset - LANE_M) * 0.5
	var radius := (offset + LANE_M) * 0.5
	for i in 9:
		var angle := PI * i / 8.0
		_points.append(middle + (right * cos(angle) + heading * sin(angle)) * radius)


func _lengths(line: PackedVector2Array) -> PackedFloat32Array:
	var lengths := PackedFloat32Array([0.0])
	for i in range(1, line.size()):
		lengths.append(lengths[-1] + line[i - 1].distance_to(line[i]))
	return lengths
