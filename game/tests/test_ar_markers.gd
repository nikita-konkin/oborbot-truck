extends SceneTree
## Проверяет, что AR-маяки стоят над настоящей землёй.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_beacon_stands_its_lift_above_the_ground()
	print("AR marker failures ", failures)
	quit(1 if failures else 0)


func _beacon_stands_its_lift_above_the_ground() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var place := world.poi_position("zelenogorsk")
	var lift := randf_range(3.0, 7.0)
	_check(is_equal_approx(world.above_ground(place, lift).y, world.sample_height(place.x, place.z) + lift), "Beacon is not standing above the ground")
	world.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
