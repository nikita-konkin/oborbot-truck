extends SceneTree
## Проверяет глубокий снег: где он лежит, как тормозит машину и сколько топлива съедает.

var failures := 0
var world := WorldBuilder.new()


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	root.add_child(world)
	await process_frame
	world.raise_banks(PackedVector2Array())
	_check(_edges_match(), "Drift depth changed across spatial cell boundaries")
	_check(_deepest() > 0.7, "No drift is deep enough to matter")
	_check(world.snowdrift_centers.size() > 40, "No drifts lie on land beside the roads")
	_check(not _covers_a_road(), "Snowdrift covers a public road")
	_check(world.snow_depth(0.0, 0.0) == 0.0, "Garage yard is buried in snow")
	_check(_wild_share() > 0.4, "Open land has no deep snow")
	_check(world.snow_depth(-2500.0, 1500.0) < 1.4 and world.snow_field(-2500.0, 1500.0) == 0.0, "Wind left deep snow on the ice")
	_check(_banks_clear(), "Snow bank stands on the asphalt")
	_check(world.get_node("SnowBanks").count() > 2000, "Roads have no snow banks")
	_check(_burned(2.5) > _burned(1.0), "Deep snow costs no extra fuel")
	print("Deep snow failures ", failures, ", drifts ", world.snowdrift_centers.size(), ", banks ", world.get_node("SnowBanks").count())
	world.free()
	quit(1 if failures else 0)


func _edges_match() -> bool:
	for i in world.snowdrift_centers.size():
		var center := world.snowdrift_centers[i]
		for direction in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var point: Vector3 = center + direction * world.snowdrift_radii[i] * 0.65
			var deepest := 0.0
			for j in world.snowdrift_centers.size():
				var offset := world.snowdrift_centers[j] - point
				var ratio := Vector2(offset.x, offset.z).length() / world.snowdrift_radii[j]
				if ratio < 1:
					deepest = maxf(deepest, (world.snowdrift_depths[j] + WorldBuilder.DRIFT_SINK) * sqrt(1 - ratio * ratio) - WorldBuilder.DRIFT_SINK)
			if not is_equal_approx(deepest, world._drift_depth(point.x, point.z)):
				return false
	return true


func _deepest() -> float:
	return world.snowdrift_centers.reduce(func(deep: float, c: Vector3) -> float: return maxf(deep, world.snow_depth(c.x, c.z)), 0.0)


func _covers_a_road() -> bool:
	for i in world.snowdrift_centers.size():
		var c := world.snowdrift_centers[i]
		if c.y == 0.0 and world.sample_height(c.x, c.z) >= 0.6 and float(world.road_clearance_info(c.x, c.z).edge_dist) < world.snowdrift_radii[i]:
			return true
	return false


func _wild_share() -> float:
	var luck := RandomNumberGenerator.new()
	luck.seed = 811
	var land := 0
	var deep := 0
	for i in 900:
		var x := luck.randf_range(world.terrain_x_min, world.terrain_x_max)
		var z := luck.randf_range(world.terrain_z_min, world.terrain_z_max)
		if world.sample_height(x, z) > 0.1 and float(world.road_clearance_info(x, z).edge_dist) > 25.0:
			land += 1
			deep += int(world.sample_surface(x, z) == "SNOWDRIFT")
	return float(deep) / land


func _banks_clear() -> bool:
	for poses: Array in world.get_node("SnowBanks")._found:
		for pose: Transform3D in poses:
			if not world._road_kind_at(pose.origin.x, pose.origin.z, 0.5).is_empty():
				return false
	return true


func _burned(strain: float) -> float:
	var money := EconomyState.new()
	var before: float = money.fuel_pct
	money.consume_tick(1.0, 1.0, false, false, strain)
	return before - money.fuel_pct


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
