extends Control
## Полоска одной цифры: прежнее значение и цветной отрезок изменения.

const TRACK := Color("1d3a3f")
const PRESENT := Color("d9cfae")

var _before := 0.0
var _after := 0.0
var _tint := PRESENT


func _init() -> void:
	custom_minimum_size.y = 6


func fill(before: float, after: float, tint: Color) -> void:
	_before = clampf(before, 0.0, 1.0)
	_after = clampf(after, 0.0, 1.0)
	_tint = tint
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), TRACK)
	draw_rect(Rect2(0, 0, size.x * minf(_before, _after), size.y), PRESENT)
	if not is_equal_approx(_before, _after):
		draw_rect(Rect2(size.x * minf(_before, _after), 0, size.x * absf(_after - _before), size.y), _tint)
