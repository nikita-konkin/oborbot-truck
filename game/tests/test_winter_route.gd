extends SceneTree
## Проверяет зимний свет, покрытие и объекты первого маршрута.

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	world.update_time_of_day(12.0)
	var clear := world._env.fog_light_color
	world.update_time_of_day(1.4)
	var night := world._sky_material.sky_horizon_color
	var weather := WeatherSystem.new()
	weather.blizzard_intensity = 1.0
	weather._apply_world_visuals(world)
	var storm := world._env.fog_light_color
	world.update_time_of_day(12.0)
	var checks := {
		"Missing or obstructing winter markers": _clear(world),
		"Storm tint lost": world._env.fog_light_color.get_luminance() > maxf(clear.get_luminance(), storm.get_luminance()),
		"Missing twilight": world._sky_material.sky_horizon_color.v > night.v,
		"Missing branch geometry": Forest.KINDS.all(func(kind: String) -> bool: return PropBatch.shape("nature", kind).get_faces().size() > 400),
		"Missing canopy lighting": world.find_children("WinterLamp*", "SpotLight3D", true, false).size() >= 4,
		"Missing roughness": world.get_node("RoadsAsphalt").get_child(0).material_override.get_shader_parameter("bed_rough") != null,
		"Missing streetlight arms": _count_instances(world.get_node("LanternArms")) == world.streetlight_positions.size(),
		"Missing contact shadows": world._env.ssao_enabled,
	}
	var failures := 0
	for key in checks:
		if not checks[key]:
			printerr(key)
			failures += 1
	weather.free()
	world.queue_free()
	await process_frame
	print("Winter failures ", failures)
	quit(1 if failures else 0)


func _clear(world: WorldBuilder) -> bool:
	var markers := world.get_node_or_null("WinterMarkers") as MultiMeshInstance3D
	if not markers or markers.multimesh.instance_count < 6:
		return false
	for index in markers.multimesh.instance_count:
		var point := markers.multimesh.get_instance_transform(index).origin
		if world.road_clearance_info(point.x, point.z).edge_dist < 0.84:
			return false
		if absf(point.x - 83.24) < 15.0 and point.z < 148.0:
			return false
	return true


func _count_instances(holder: Node) -> int:
	var total := 0
	for child in holder.get_children():
		if child is MultiMeshInstance3D:
			total += (child as MultiMeshInstance3D).multimesh.instance_count
	return total
