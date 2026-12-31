extends SceneTree
## Checks both lanes and the actual routed crossing between Kotlin and Bronka.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var structures := LandmarkBuilder.new()
	root.add_child(structures)
	structures.build_all(world)
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	await physics_frame
	await physics_frame
	var road := planner.compute_route(world.poi_position("kronstadt"), world.poi_position("bronka"))
	var gate := world.poi_position("tunnel_s1")
	var tunnel: Node3D = structures.get_node("TunnelS1")
	_check(world.road_clearance_info(gate.x, gate.z).center_dist < 1, "The mission stop is off the dam")
	_check(tunnel.position.y + structures.get_tunnel_clearance_m() < 0, "S-1 does not cross under the bay")
	var space := world.get_world_3d().direct_space_state
	var cover := space.intersect_ray(PhysicsRayQueryParameters3D.create(tunnel.position + Vector3.UP * 14, tunnel.position))
	_check(not cover.is_empty() and absf(cover.position.y) < 0.1, "The bay has no ice above S-1")
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 4.1, 14)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.collision_mask = WorldBuilder.WORLD_LAYER
	for lane: int in [-1, 1]:
		var last := INF
		for z in range(-270, 271, 3):
			var at := tunnel.to_global(Vector3(lane * 2.5, 0, z))
			var pose := world.road_transform(at, tunnel.global_basis.z * lane)
			if z % 30 == 0 and lane == 1:
				print(z, " ", pose.origin.y)
			if abs(z) <= 90 and lane == 1:
				var p := Vector2(at.x, at.z)
				var gap := INF
				for i in range(1, road.size()):
					gap = minf(gap, Geometry2D.get_closest_point_to_segment(p, road[i-1], road[i]).distance_to(p))
				_check(gap < 4, "The plotted route misses S-1 by %s m" % gap)
			query.transform = pose.translated_local(Vector3.UP * 2.33)
			var hits := space.intersect_shape(query, 1)
			if not hits.is_empty():
				_check(false, "Trailer hits %s at %s" % [hits[0].collider.get_path(), z])
				break
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pose.origin + Vector3.UP * 0.3, pose.origin - Vector3.UP * 0.25, WorldBuilder.WORLD_LAYER))
			if hit.is_empty() or (is_finite(last) and absf(last - hit.position.y) > 0.31):
				_check(false, "Broken tunnel lane at %s" % z)
				break
			last = hit.position.y
	print("S-1 failures ", failures)
	quit(int(failures > 0))


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		if failures < 8:
			printerr(message)
