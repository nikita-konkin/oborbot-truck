## Detects an unattended roll after a stop, ignoring suspension travel and teleports.
extends RefCounted

var _anchor := Vector2.INF
var _last := Vector2.INF


func step(delta: float, position: Vector3, speed: float, driving: bool) -> bool:
	var point := Vector2(position.x, position.z)
	var moved := 0.0 if _last == Vector2.INF else point.distance_to(_last)
	_last = point
	if moved > maxf(3.0, absf(speed) * delta / 3.6 + 1.0):
		_anchor = Vector2.INF
		return false
	if driving or _anchor == Vector2.INF:
		_anchor = point if absf(speed) <= 0.1 and moved <= delta * 0.01 else Vector2.INF
		return false
	if point.distance_to(_anchor) < 0.6:
		return false
	_anchor = Vector2.INF
	return true
