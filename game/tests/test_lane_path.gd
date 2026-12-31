extends SceneTree
## Проверяет полосу, по которой едет грузовик с настоящим рейсом.

const LanePath := preload("res://scripts/lane_path.gd")

var failures := 0


func _init() -> void:
	_lane_keeps_to_the_right()
	_trip_ends_on_the_shoulder()
	_delivery_stops_in_the_loading_bay()
	_stopping_short_shortens_the_trip()
	_turning_back_starts_where_the_truck_stands()
	_turning_back_never_jumps()
	_corner_is_turned_gradually()
	_corner_slows_the_truck()
	_braking_starts_well_before_a_corner()
	_heading_does_not_jump_at_the_start_of_a_turnaround()
	_truck_finds_its_place_on_the_lane()
	_truck_sets_off_the_way_it_was_standing()
	print("Lane path failures ", failures)
	quit(1 if failures else 0)


func _lane_keeps_to_the_right() -> void:
	var path := LanePath.new(_straight(200.0))
	_check(absf(path.point(100.0).y - LanePath.LANE_M) < 0.1, "Truck does not keep to the right lane")


func _trip_ends_on_the_shoulder() -> void:
	var path := LanePath.new(_straight(200.0))
	_check(absf(path.point(path.length()).y - LanePath.PARK_M) < 0.1, "Stopped truck does not leave the lane")


func _delivery_stops_in_the_loading_bay() -> void:
	var path := LanePath.new(_straight(213.0), Vector2.ZERO, LanePath.LANE_M, 31.0, false, 9.7)
	_check(path.point(path.length()).distance_to(Vector2(182.0, 9.7)) < 0.1, "Delivery truck did not stop in its loading bay")


func _stopping_short_shortens_the_trip() -> void:
	var path := LanePath.new(_straight(200.0), Vector2.ZERO, LanePath.LANE_M, 30.0)
	_check(absf(path.point(path.length()).x - 170.0) < 1.0, "Queued truck does not stop short of the one ahead")


func _turning_back_starts_where_the_truck_stands() -> void:
	var path := LanePath.new(_straight(200.0), Vector2.LEFT, LanePath.PARK_M)
	_check(path.point(0.0).distance_to(Vector2(0.0, -LanePath.PARK_M)) < 0.1, "Truck jumps when it turns back")


func _turning_back_never_jumps() -> void:
	_check(_widest_step(LanePath.new(_straight(200.0), Vector2.LEFT, LanePath.PARK_M)) < 2.0, "Turnaround has a gap")


func _corner_is_turned_gradually() -> void:
	var path := LanePath.new(PackedVector2Array([Vector2.ZERO, Vector2(80.0, 0.0), Vector2(80.0, 80.0)]))
	var sharpest := 0.0
	for i in int(path.length()) - 3:
		sharpest = maxf(sharpest, absf(path.heading(i + 1.0).angle_to(path.heading(i + 2.0))))
	_check(sharpest < 0.35, "Truck spins at a junction")


func _corner_slows_the_truck() -> void:
	var path := LanePath.new(PackedVector2Array([Vector2.ZERO, Vector2(80.0, 0.0), Vector2(80.0, 80.0)]))
	_check(path.pace(70.0) < 12.0, "Truck does not slow down for a corner")


func _braking_starts_well_before_a_corner() -> void:
	var path := LanePath.new(PackedVector2Array([Vector2.ZERO, Vector2(80.0, 0.0), Vector2(80.0, 80.0)]))
	_check(path.pace(55.0) < 14.0, "Truck brakes too late for a corner")


func _heading_does_not_jump_at_the_start_of_a_turnaround() -> void:
	var path := LanePath.new(_straight(200.0), Vector2.LEFT, LanePath.PARK_M)
	_check(absf(path.heading(0.0).angle_to(Vector2.LEFT)) < 0.25, "Truck snaps round as it sets off")


func _truck_finds_its_place_on_the_lane() -> void:
	var path := LanePath.new(_straight(200.0))
	_check(absf(path.nearest(Vector2(37.0, 2.4)) - 37.0) < 2.0, "Truck is not put where it already stands")


func _truck_sets_off_the_way_it_was_standing() -> void:
	var askew := Vector2.RIGHT.rotated(0.4)
	var path := LanePath.new(_straight(200.0), askew)
	_check(absf(path.heading(0.0).angle_to(askew)) < 0.05, "Truck snaps round as it sets off askew")


func _widest_step(path: LanePath) -> float:
	var widest := 0.0
	for i in int(path.length()):
		widest = maxf(widest, path.point(i).distance_to(path.point(i + 1.0)))
	return widest


func _straight(length: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2.ZERO, Vector2(length * 0.5, 0.0), Vector2(length, 0.0)])


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
