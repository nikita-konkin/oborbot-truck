extends SceneTree
## Проверяет поиск дороги под точкой карты.

const RoadIndex := preload("res://scripts/road_index.gd")

var failures := 0


func _init() -> void:
	_point_on_a_long_road_is_found()
	_point_beside_the_road_is_free()
	_margin_widens_the_road()
	_nearest_of_two_roads_wins()
	print("Road index failures ", failures)
	quit(1 if failures else 0)


func _point_on_a_long_road_is_found() -> void:
	_check(_index().kind(-137.0, 3.9) == "дамба", "Point on a long road was not found")


func _point_beside_the_road_is_free() -> void:
	_check(_index().kind(-137.0, 4.3) == "", "Point beside the road counts as road")


func _margin_widens_the_road() -> void:
	_check(_index().kind(-137.0, 4.9, 1.0) == "дамба", "Margin did not widen the road")


func _nearest_of_two_roads_wins() -> void:
	_check(_index().kind(61.0, 3.0) == "тропа", "Nearest of two crossing roads was not chosen")


func _index() -> RoadIndex:
	return RoadIndex.new([
		{"a": Vector3(-213, 0, 0), "b": Vector3(178, 0, 0), "kind": "дамба"},
		{"a": Vector3(61, 0, -47), "b": Vector3(61, 0, 52), "kind": "тропа"},
	], func(_kind: String) -> float: return 4.0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
