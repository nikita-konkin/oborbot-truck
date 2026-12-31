extends SceneTree
## Проверяет, что подписи карты не закрывают друг друга и помещаются на ней.

const Labels := preload("res://scripts/map_labels.gd")

var failures := 0


func _init() -> void:
	var area := Rect2(64, 56, 710, 788)
	var spots := [Vector2(300, 120), Vector2(306, 112), Vector2(303, 131), Vector2(771, 118), Vector2(66, 841), Vector2(309, 121)]
	var markers: Array[Rect2] = []
	for spot: Vector2 in spots:
		markers.append(Rect2(spot - Vector2(8, 8), Vector2(16, 16)))
	var labels := Labels.new(area, markers)
	var boxes := spots.map(func(spot: Vector2) -> Rect2: return labels.place(spot, 137.0))
	_check(not _crossed(boxes), "Map captions cover each other")
	_check(boxes.all(func(box: Rect2) -> bool: return area.encloses(box)), "Map caption sticks out of the map")
	print("Map label failures ", failures)
	quit(1 if failures else 0)


func _crossed(boxes: Array) -> bool:
	for i in boxes.size():
		for k in i:
			if boxes[i].intersects(boxes[k]):
				return true
	return false


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
