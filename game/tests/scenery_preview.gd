extends SceneTree
## Captures the dressed world from the driver's height and prints the frame
## time of every view. Pass view names after -- to take only those.

const VIEWS := {
	"drive_polaris": [Vector3(-1780, 0, 3240), Vector3(-1738, 84, 3149), 76, 2.6],
	"drive_orion": [Vector3(-1780, 0, 3240), Vector3(-1809, 64, 3336), 69, 2.6],
	"drive_cassiopeia": [Vector3(-1780, 0, 3240), Vector3(-1857, 86, 3176), 73, 2.6],
	"drive_sluice": [Vector3(-1221, 0, 2248.6), Vector3(-1031, 7.1, 2186.35), 49.2, 8.55],
	"drive_kotlin": [Vector3(-1136, 0, 2219), Vector3(-3263, 54, 3340), 39, 3.4],
	"drive_zelenogorsk": [Vector3(-1700, 0, -1800), Vector3(-4329, 41, -3340), 36, 4.1],
	"drive_square": [Vector3(62, 0, 330), Vector3(34, 6, 259), 65, 2.6],
	"drive_shores": [Vector3(-3214, 0, 3334), Vector3(-970, 64, 790), 50, 5.2],
	"drive_trees": [Vector3(62, 0, 330), Vector3(34, 6, 259), 65, 2.6],
	"drive_gate": [Vector3(1756, 0, 3974), Vector3(1741, 3, 4030), 64, 2.6],
	"drive_plaza": [Vector3(1337, 0, 7981), Vector3(1342, 4, 7913), 64, 2.6],
	"drive_ice": [Vector3(1451, 0, 5560), Vector3(1439, 3, 5860), 70, 2.6],
	"drive_edge": [Vector3(-6710, 0, -3288), Vector3(-6772, 2, -3298), 66, 2.6],
	"drive_sky": [Vector3(1460, 0, 5620), Vector3(2920, 310, 7720), 74, 14.6],
	"art_07": [Vector3(2111, 0, 4250), Vector3(4545, 32, 4485), 34, 4.35],
	"art_15": [Vector3(2119, 0, 4485), Vector3(4545, 21, 4720), 35, 4.65],
	"art_16": [Vector3(2024, 0, 8252), Vector3(4545, 15, 4520), 30, 4.3],
	"art_17": [Vector3(2109, 0, 4937), Vector3(4545, 18, 4770), 36, 4.35],
	"lakhta": [Vector3(2113, 0, 3319), Vector3(4545, 70, 5110), 42, 3.5],
	"kotlin_city": [Vector3(-2750, 0, 3570), Vector3(4545, 112, 5110), 19, 3.6],
	"strelna_city": [Vector3(1332, 0, 8082), Vector3(4545, 94, 5110), 40, 3.6],
	"lock": [Vector3(-4293, 0, 4182), Vector3(-4237, 8, 4217), 36, 5.2],
	"viaduct": [Vector3(1246, 0, 7184), Vector3(1322, 10, 7273), 38, 4.2],
	"container_ship": [Vector3(-3052, 0, 3022), Vector3(-3006, 12, 3120), 41, 12],
	"icebreaker": [Vector3(-4976, 0, 5034), Vector3(-4916, 5, 4957), 45, 28],
	"icebreaker_bow": [Vector3(-4843, 0, 5042), Vector3(-4904, 10, 4960), 43, 9],
	"bronka_channel": [Vector3(-4932, 0, 5147), Vector3(-4912, 10, 4960), 24, 5.5],
	"skyline_1500": [Vector3(3045, 0, 5110), Vector3(4545, 247, 5110), 54, 15],
	"skyline_4000": [Vector3(545, 0, 5110), Vector3(4545, 263, 5110), 30, 4],
	"strelna": [Vector3(1336, 0, 7970), Vector3(1340, 4, 7942), 41, 3.2],
	"cathedral": [Vector3(-3294, 0, 3240), Vector3(-3350, 26, 3130), 42, 4],
	"kotlin_bay": [Vector3(-3040, 0, 3380), Vector3(-3350, 24, 3130), 15, 43],
	"fort": [Vector3(-2770, 0, 2787), Vector3(-2810, 6, 2730), 43, 3],
	"pier": [Vector3(-4912, 0, 5137), Vector3(-4921, 1.4, 5150), 54, 2.4],
	"bronka": [Vector3(-4820, 0, 5089), Vector3(-4930, 14, 5160), 48, 12],
	"yard": [Vector3(-4910, 0, 5190), Vector3(-4930, 3, 5160), 62, 5],
	"portal": [Vector3(-2988, 0, 3114), Vector3(-3026, 16, 3154), 52, 4],
	"beacon": [Vector3(-5434, 0, 2281), Vector3(-5460, 11, 2262), 53, 3],
	"garage": [Vector3(10, 3, 19), Vector3(0, 2, 0)],
	"azs": [Vector3(98, 3, 154), Vector3(83, 2, 134)],
	"road": [Vector3(123, 2.8, 141), Vector3(83, 2, 146)],
	"city": [Vector3(1700, 3, 3300), Vector3(4545, 160, 5109)],
	"shore": [Vector3(-540, 3, 330), Vector3(-700, 0, 420)],
}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var started := Time.get_ticks_msec()
	var world := WorldBuilder.new()
	root.add_child(world)
	print("World %d ms" % (Time.get_ticks_msec() - started))
	var planner := RoutePlanner.new()
	planner.build_graph(world)
	world.raise_banks(planner.links())
	started = Time.get_ticks_msec()
	var scenery := Scenery.new()
	root.add_child(scenery)
	scenery.build(world)
	print("Scenery %d ms" % (Time.get_ticks_msec() - started))
	var landmarks := LandmarkBuilder.new()
	root.add_child(landmarks)
	landmarks.build_all(world)
	var perimeter := CityPerimeter.new()
	root.add_child(perimeter)
	perimeter.build(world)
	var camera := Camera3D.new()
	camera.fov = 60
	camera.far = 16000
	root.add_child(camera)
	camera.make_current()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	var folder := OS.get_environment("TEMP").path_join(OS.get_environment("SCENERY_FOLDER") if OS.has_environment("SCENERY_FOLDER") else "scenery")
	DirAccess.make_dir_recursive_absolute(folder)
	var views := VIEWS.duplicate()
	views["strelna_open"] = views.strelna
	views["garage_inside"] = [Vector3(-1.6, 0, 3.1), Vector3(1, 1.4, -1.5), 78, 1.95]
	views["island"] = [Vector3(80, 0, 141), Vector3(77, 1.4, 130), 61, 2.1]
	views["bay"] = [Vector3(50.6, 0, 47), Vector3(59, 2.55, 47), 63, 2.4]
	for model in ["motel", "parts_shop", "pump_soviet", "pump_modern"]:
		var detail := root.find_child(model + "_detail", true, false) as MeshInstance3D
		if not detail:
			continue
		var place := detail.get_parent_node_3d()
		if model.begins_with("pump"):
			place = place.get_parent_node_3d()
		var base := place.global_position * Vector3(1, 0, 1)
		views[model] = [base + place.global_basis * Vector3(-5, 0, 18), base + Vector3.UP * 3.2, 49, 2.8]
	for copy: MeshInstance3D in scenery.get_node("Neo").find_children("*_near_*", "MeshInstance3D", false, false):
		var model := copy.name.get_slice("_near_", 0)
		if views.has(model):
			continue
		var size := copy.mesh.get_aabb().size
		var gap := maxf(size.x, size.y * 1.4)
		views[model] = [copy.position + copy.basis * (Vector3(0.63, 0, 0.7) if model == "stele" else Vector3(-0.21, 0, 1)) * gap, Vector3(copy.position.x, size.y * 0.47, copy.position.z), 52, 6.5 if model == "cooling" else clampf(size.y * 0.54, 1.5, 4)]
	for house in world._houses:
		if house.model in Works.SHEDS and not views.has(house.model):
			var center := Vector3(house.x, 0, house.z)
			views[house.model] = [center + Basis(Vector3.UP, house.yaw) * Vector3(9, 0, 17), center + Vector3.UP * 3, 48, 3]
	for copy: MeshInstance3D in scenery.get_node("Works").find_children("*_near_*", "MeshInstance3D", false, false):
		var key := copy.name.get_slice("_near_", 0)
		if views.has(key):
			continue
		var point := copy.position * Vector3(1, 0, 1)
		var bounds := copy.mesh.get_aabb().size
		var span := maxf(bounds.x, bounds.y)
		views[key] = [point + copy.basis * Vector3(span * 0.62, 0, span * 1.32), point + Vector3.UP * bounds.y * 0.43, 48, maxf(2.6, span * 0.29)]
	for model in ["cafe", "tyres", "mast", "signal", "camera"]:
		var copy := scenery.find_child(model + "_near_*", true, false) as MeshInstance3D
		if copy == null:
			continue
		var origin := copy.global_position
		origin.y = 0.0
		var offset := Vector3(-4, 0, 14) if model in ["cafe", "tyres"] else Vector3(-3, 0, 8)
		var focus := Vector3(-3, 5, 0) if model == "mast" else Vector3.UP * (2 if model in ["cafe", "tyres"] else 3)
		views[model] = [origin + copy.basis * offset, origin + copy.basis * focus]
		if model == "cafe":
			views["services"] = [origin + copy.basis * Vector3(7, 0, 24), origin + copy.basis * Vector3(7, 2, 0)]
			views["services_far"] = [origin + copy.basis * Vector3(7, 0, 125), origin + copy.basis * Vector3(7, 2, 0)]
	for model in ["guardrail", "bus_stop", "power_pole_braced", "water_tower", "garage_row", "moon_house", "ice_hummock", "dumpster", "container_20", "reeds", "log_fallen", "lamp_pole"]:
		var spots := scenery.spots().filter(func(spot: Dictionary) -> bool: return spot.model == model)
		if not spots.is_empty():
			var at: Vector3 = spots[spots.size() / 3].at
			var stand := world.nearest_road_point(at)
			var gap := Vector3(stand.x - at.x, 0, stand.z - at.z)
			views[model] = [at + gap.normalized() * 13.0 + gap.normalized().cross(Vector3.UP).normalized() * 9.0, Vector3(at.x, 1.2, at.z)]
	for house: Dictionary in world._houses:
		if house.archetype == "khrushchevka_panel" and house.w > 30.0 and house.levels == 5 and cos(house.yaw) > 0.6:
			var front := Basis(Vector3.UP, house.yaw) * Vector3(12.0, 0, house.d * 0.5 + 26.0)
			views["block"] = [Vector3(house.x, 0, house.z) + front, Vector3(house.x, 7, house.z)]
			var door := Vector3(house.x, 0, house.z) + Basis(Vector3.UP, house.yaw) * Vector3(house.w * 0.5 - 6, 0, house.d * 0.5)
			views["porch"] = [door + Basis(Vector3.UP, house.yaw) * Vector3(4, 0, 9), door + Vector3.UP * 3.2]
			break
	var dacha: Array = world._houses.filter(func(house: Dictionary) -> bool: return house.archetype == "dacha_winter")
	for model in ["dream_brick", "izba"]:
		var group := dacha.filter(func(item: Dictionary) -> bool: return item.model == model)
		var home: Dictionary = group[0]
		if model == "dream_brick":
			for candidate: Dictionary in group:
				if Vector2(candidate.x, candidate.z).distance_to(Vector2(3929, 3486)) < 2.0:
					home = candidate
					break
		var point := Vector3(home.x, 0, home.z)
		var turn := Basis(Vector3.UP, home.yaw)
		if model == "izba":
			views["izba"] = [point + turn * Vector3(11, 0, 12.5), point + Vector3.UP * 3.2]
		else:
			views["dream"] = [point + turn.z * 20.0, point + Vector3.UP * 3.6]
			views["dream_street"] = [point + turn * Vector3(10, 0, 17), point + turn * Vector3(-17, 3, 0)]
	for model in ["boiler_house", "factory"]:
		var site: Dictionary = world._houses.filter(func(item: Dictionary) -> bool: return item.model == model)[0]
		var point := Vector3(site.x, 0, site.z)
		var turn := Basis(Vector3.UP, site.yaw)
		var focus := point + Vector3.UP * (16.5 if model == "boiler_house" else 5.2)
		var offset := Vector3(19, 0, 38) if model == "boiler_house" else Vector3(17, 0, 30)
		views[model] = [point + turn * offset, focus]
		views[model + "_far"] = [point + turn * Vector3(-48, 0, 140), focus, 20.0, 35.0]
	for site: Dictionary in world._houses:
		if (not site.model in Settlement.LOTS and not site.model.begins_with("stalinka")) or views.has(site.model):
			continue
		var point := Vector3(site.x, 0, site.z)
		var turn := Basis(Vector3.UP, site.yaw)
		var distance: float = maxf(site.w, site.h * 1.32) + site.d * 0.42
		var focus: Vector3 = point + Vector3.UP * site.h * 0.41
		views[site.model] = [point + turn * Vector3(distance * 0.43, 0, distance), focus]
		if site.model == "stalinka_corner":
			views[site.model] = [point + turn * Vector3(-25, 0, 44), focus, 48, 5]
		views[site.model + "_far"] = [point + turn * Vector3(30, 0, 143), focus, 18.0, 19.0]
	for model in ["festive_tree", "garland", "gas_pipe", "billboard", "freight_banner", "bent_rail", "park_lamp", "twin_lamp", "shovel", "linden", "oak", "rowan", "cartons", "hydrant"]:
		var group := scenery.find_child(model + "_near_*", true, false) as MultiMeshInstance3D
		if group == null:
			continue
		if model == "garland":
			group = scenery.find_children("garland_near_*", "MultiMeshInstance3D", true, false)[2]
		var pose := group.global_transform * group.multimesh.get_instance_transform(0)
		var bounds := group.multimesh.mesh.get_aabb()
		var gap := maxf(3.0, maxf(bounds.size.x, bounds.size.y) * 1.24)
		var focus := pose * bounds.get_center()
		focus.y -= world.sample_height(focus.x, focus.z)
		views[model] = [pose * Vector3(-0.2 * gap, 0, gap), focus, 54, clampf(focus.y, 1.5, 4)]
		if model == "bent_rail":
			views[model] = [pose * Vector3(-3, 0, 9), focus, 54, 2.5]
		if model == "linden":
			views["avenue"] = [pose * Vector3(-19, 0, 96), focus, 18, 12]
	var yard: Dictionary = dacha[40]
	views["dacha"] = [Vector3(yard.x, 0, yard.z) + Basis(Vector3.UP, yard.yaw) * Vector3(7.0, 0, yard.d * 0.5 + 13.0), Vector3(yard.x, 0, yard.z)]
	for trail: Dictionary in world.get_map_roads():
		if trail.kind == "forest_trail" and trail.pts.size() > 6 and world.forest_density_at(Vector3(trail.pts[2][0], 0, trail.pts[2][2])) > 0.8:
			views["trail"] = [Vector3(trail.pts[2][0], 0, trail.pts[2][2]), Vector3(trail.pts[4][0], 0, trail.pts[4][2])]
			break
	var lit: Array = scenery.spots().filter(func(spot: Dictionary) -> bool: return spot.model == "lamp_pole" and world.forest_density_at(spot.at) > 0.9)
	var lamp: Vector3 = lit[lit.size() / 2].at
	var lane := world.road_clearance_info(lamp.x, lamp.z)
	var course := Vector3(lane.tangent.x, 0.0, lane.tangent.y)
	var middle := Vector3(lane.nearest.x, 0.0, lane.nearest.y)
	views["lamps"] = [middle - course * 24.0, middle + course * 40.0 + Vector3.UP * 3.0]
	var pipe := scenery.get_node("Works").find_child("pipeline_near_*", false, false) as MeshInstance3D
	var pipe_center := pipe.position * Vector3(1, 0, 1)
	views["pipeline"] = [pipe_center + pipe.basis.z * 28, pipe_center + Vector3.UP * 4.5, 48, 3.1]
	var fence := scenery.find_child("barbs_near_*", true, false) as MultiMeshInstance3D
	var panel := fence.transform * fence.multimesh.get_instance_transform(0)
	var foot := panel.origin * Vector3(1, 0, 1)
	views["barbs"] = [foot + panel.basis * Vector3(2, 0, 3), foot + Vector3.UP * 2.31, 42, 2.8]
	_yards(views, scenery, landmarks)
	_people(views, scenery, world)
	_hubs(views, world)
	var chosen := OS.get_cmdline_user_args()
	if chosen.is_empty() or Array(chosen).any(func(view: String) -> bool: return view.begins_with("hub_")):
		var infra := RoadInfrastructure.new()
		root.add_child(infra)
		infra.build_all(world)
	var traffic: TrafficManager
	if "highway" in chosen or "motorcade" in chosen:
		traffic = _traffic(views, world, camera)
		if "motorcade" in chosen:
			for car in traffic.fleet():
				var path: String = TrafficManager.TRAFFIC_MODELS[car.model_index].path
				if path.contains("/transport/"):
					var model := path.get_file().get_basename()
					chosen.append(model)
					views[model] = [Vector3.ZERO, Vector3.ZERO, 42, 2.0, car]
	if "crossing" in chosen:
		var crossing := MeshInstance3D.new()
		crossing.mesh = PropBatch.shape("port", "crossing")
		crossing.position = Vector3(-2780, 0, 2820)
		root.add_child(crossing)
		views["crossing"] = [crossing.position + Vector3(-6, 0, 14), crossing.position + Vector3.UP * 1.8, 41, 3]
	for view: String in views:
		if not chosen.is_empty() and not view in chosen:
			continue
		if views[view].size() == 5:
			_closeup(traffic, views[view], world)
		if view in ["strelna", "strelna_open"]:
			world.set_zsd_open(view == "strelna_open")
		var eye: Vector3 = views[view][0]
		var target: Vector3 = views[view][1]
		camera.fov = views[view][2] if views[view].size() > 2 else 60.0
		eye.y = world.sample_height(eye.x, eye.z) + (views[view][3] if views[view].size() > 3 else 2.6)
		target.y = world.sample_height(target.x, target.z) + maxf(views[view][1].y, 1.2)
		camera.position = eye
		camera.look_at(target)
		await create_timer(0.4).timeout
		for hour in ([1.4, 7.5, 12.0, 23.0] if OS.has_environment("SCENERY_WEATHER") else [1.4, 12.0]):
			world.winter_fog(1.0 if hour == 23.0 else 0.0)
			world.update_time_of_day(hour)
			for i in 8:
				await process_frame
			await RenderingServer.frame_post_draw
			if view.begins_with("drive_") or view.begins_with("art_") or view in ["highway", "island", "twin_lamp", "city", "skyline_1500", "skyline_4000", "strelna", "lakhta", "kotlin_city", "strelna_city"]:
				var times := PackedFloat32Array()
				for frame in 60:
					await RenderingServer.frame_post_draw
					times.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
				times.sort()
				print("%s %s median GPU %.3f ms" % [view, hour, times[30]])
			root.get_texture().get_image().save_png(folder.path_join("%s_%02d.png" % [view, int(hour)]))
		print("%s gpu %.2f ms, %d triangles, %d draws" % [view, RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()


func _people(views: Dictionary, scenery: Scenery, world: WorldBuilder) -> void:
	for person: MeshInstance3D in scenery.get_node("People").find_children("*_near_*", "MeshInstance3D", false, false):
		var role := person.name.get_slice("_near_", 0)
		if role == "attendant" and views.has(role):
			role = "fuel_crew"
		if role == "mechanic" and person.position.distance_to(world.spawn_pos) < 20:
			role = "garage_crew"
		if views.has(role):
			continue
		var pose := person.global_transform
		var focus := pose.origin
		focus.y += 1.05 - world.sample_height(focus.x, focus.z)
		var eye := pose * (Vector3(3, 0, 7) if role == "attendant" else Vector3(-2, 0, 7))
		if role == "garage_crew":
			eye = pose.origin + Vector3(3, 0, 6)
		if role == "fisherman":
			eye = pose.origin + Vector3(-7, 0, -1.5)
		if role == "loader":
			eye = pose.origin + Vector3(-6, 0, -3)
			views[role] = [eye, focus, 38, 4]
			continue
		views[role] = [eye, focus, 38, 2.2]
		if role == "inspector":
			var post := world.get_node("DamDPSPost") as Node3D
			views[role] = [pose.origin + post.basis * Vector3(-0.75, 0, -7), focus, 38, 2.2]
			views["people_far"] = [pose.origin + post.basis * Vector3(59.46, 0, -8), focus, 26, 2.2]
	for body: StaticBody3D in scenery.get_node("Transport").find_children("cargo_trees_*", "StaticBody3D", false, false):
		var key := "market" if body.get_meta("site") == "market" else "delivery"
		if not views.has(key):
			views[key] = [body.transform * Vector3(-8, 0, 6), body.position * Vector3(1, 0, 1) + Vector3.UP * 1.6, 48, 2.4]


func _traffic(views: Dictionary, world: WorldBuilder, camera: Camera3D) -> TrafficManager:
	seed(2033)
	var traffic := TrafficManager.new()
	traffic.world = world
	traffic.player = camera
	root.add_child(traffic)
	traffic.set_physics_process(false)
	traffic.set_vr_ar_visible(false)
	var road := Curve3D.new()
	for point in [Vector3(64.71, 0, 334.2), Vector3(91.21, 0, 320.6), Vector3(118.2, 0, 305.2), Vector3(161.04, 0, 277.25), Vector3(185.3, 0, 258.29)]:
		road.add_point(point)
	for i in 8:
		var car := traffic.fleet()[[1, 0, 29, 3, 5, 26, 6, 7][i]]
		car.road = road
		car.distance = (14 + i * 13) if i % 2 else traffic._leg_length(road) + road.get_baked_length() - 21 - i * 13
		traffic._place_vehicle(car, 0, traffic._leg_length(road))
		car.cached_pos = car.body.position
	var eye := road.sample_baked(4)
	views["highway"] = [eye, road.sample_baked(42) + Vector3.UP * 1.5, 46, 2.2]
	traffic._update_headlight_pool(eye, 1)
	return traffic


func _closeup(traffic: TrafficManager, view: Array, world: WorldBuilder) -> void:
	var focus: TrafficManager.Vehicle = view[4]
	for car in traffic.fleet():
		car.body.visible = car == focus
		car.cached_pos = Vector3.ONE * 10000
	var center := Vector3(118.2, 0, 305.2)
	var way := Vector3(-14, 0, 9).normalized()
	focus.body.transform = world.road_transform(center, way)
	focus.cached_pos = center
	var distance := focus.front + focus.rear
	view[0] = center + focus.body.basis * Vector3(-distance * 0.82, 0, -distance * 1.14)
	view[1] = center + Vector3.UP * maxf(1.2, focus.ar_label.position.y * 0.39)
	view[3] = 1.1 + distance * 0.19
	traffic._update_headlight_pool(center, 1)


func _yards(views: Dictionary, scenery: Scenery, landmarks: LandmarkBuilder) -> void:
	var gate := landmarks.get_node("TunnelS1/Entrance") as Node3D
	var middle := gate.global_position * Vector3(1, 0, 1)
	views["tunnel"] = [middle + gate.global_basis * Vector3(5, 0, 14), middle + gate.global_basis * Vector3(0, 4.1, -12), 55, 2.9]
	views["tunnel_lane"] = [middle + gate.global_basis * Vector3(-2.4, 0, -4), middle + gate.global_basis * Vector3(-2.4, 2, -60), 64, 2.4]
	for body: StaticBody3D in scenery.get_node("Transport").find_children("*", "StaticBody3D", false, false):
		var site: String = body.get_meta("site")
		var model: String = body.get_meta("model")
		var point := body.position * Vector3(1, 0, 1)
		if site == "block" and not views.has("parking"):
			views["parking"] = [point + body.basis * Vector3(9, 0, 11), point + Vector3.UP * 1.8, 52, 2.7]
		if model == "trailer_flatbed" and not views.has("depot"):
			views["depot"] = [point + body.basis * Vector3(16, 0, 13), point + Vector3.UP * 2.2, 55, 5]
		if model == "tug":
			views["tug"] = [point + Vector3(25, 0, -29), point + Vector3.UP * 4.5, 55, 6]
		if model == "locomotive" and not views.has("siding"):
			views["siding"] = [point + body.basis * Vector3(-17, 0, -17), point + Vector3.UP * 2, 55, 3]


func _hubs(views: Dictionary, world: WorldBuilder) -> void:
	for id in ["gsk_u_deda", "zelenogorsk", "kronstadt", "bronka", "peterhof", "crystal_island"]:
		var model := world.get_node("Hub_" + id).find_child("*_near", true, false) as MeshInstance3D
		var point := model.global_position * Vector3(1, 0, 1)
		var turn := model.global_basis.orthonormalized()
		var offset := Vector3(-8, 0, 27)
		var height := 4.0
		if id == "bronka":
			offset = Vector3(3, 0, 19)
		elif id == "peterhof":
			offset = Vector3(-5, 0, 14)
			height = 3.2
		elif id == "crystal_island":
			offset = Vector3(8, 0, 40)
			height = 10
		views["hub_" + id] = [point + turn * offset, point + Vector3.UP * height, 45, 3.3]
