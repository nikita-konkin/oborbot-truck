extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var missing := PackedStringArray()
	for id in Settlement.NORTH:
		var site := world.get_node_or_null("Hub_" + id + "/Beacon") as Node3D
		if not site or site.get_child_count() < 3:
			missing.append(id)
			continue
		var at := site.global_position
		if id == "sertolovo":
			var lights := site.get_node_or_null("BeaconLights") as MultiMeshInstance3D
			if not lights or lights.position.y < 140 or lights.visibility_range_end < 2500 or lights.multimesh.instance_count < 90:
				missing.append("distant tower lights")
		if world.road_clearance_info(at.x, at.z).edge_dist < 9 or absf(world.sample_height(at.x, at.z) - at.y) > 0.1:
			missing.append(id)
	world.queue_free()
	await process_frame
	if not missing.is_empty():
		printerr("No safe roadside landmark at ", missing)
	quit(int(not missing.is_empty()))
