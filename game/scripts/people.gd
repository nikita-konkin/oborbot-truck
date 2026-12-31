class_name People
extends Node3D
## Places winter crews and passengers beside the fixtures that support and light them.

const WALKERS := ["walker_a", "walker_b", "walker_c"]

var _street: Scenery
var _world: WorldBuilder
var _meshes := {}
var _luck := RandomNumberGenerator.new()


func build(street: Scenery, details: StreetDetails) -> void:
	name = "People"
	_street = street
	_world = street._world
	_luck.seed = Scenery.SEED
	_services()
	_depots()
	_waterfront()
	_stops()
	_warehouses()
	_towns(details)


func _services() -> void:
	var station := _world.get_node("AZS14") as Node3D
	_fit("attendant", station.transform.translated_local(Vector3(-4.65, 0.2, 1.52)), -0.55)
	for canopy: MeshInstance3D in _world.find_children("canopy_detail", "MeshInstance3D", true, false):
		_ground("attendant", canopy.global_transform.translated_local(Vector3(-3.6, 0, -3.4)), 0.95)
	var post := _world.get_node("DamDPSPost") as Node3D
	var shoulder := post.transform.translated_local(Vector3(4.3, 0, -1.85))
	_street._lanterns.uplight(post.transform * Vector3(0, 3.65, -1.65), shoulder.origin + Vector3.UP)
	_ground("inspector", shoulder, PI + 0.7)
	for shop: MeshInstance3D in _street.find_children("tyres_near_*", "MeshInstance3D", true, false):
		_ground("mechanic", shop.transform.translated_local(Vector3(3.55, 0, 6.05)), -0.65)
		if hash(shop.position) % 2 == 0:
			_ground("trucker_lean", shop.transform.translated_local(Vector3(-5.45, 0, 3.5)), 0)
	for cafe: MeshInstance3D in _street.find_children("cafe_near_*", "MeshInstance3D", true, false):
		var side := 1 if hash(cafe.position) % 2 else -1
		_ground("trucker_smoke", cafe.transform.translated_local(Vector3(side * 2.45, 0, 6.5)), -side * 1.2)
	for motel: MeshInstance3D in _street.find_children("motel_detail", "MeshInstance3D", true, false):
		_ground("trucker_smoke", motel.global_transform.translated_local(Vector3(-4.5, 0, 5.2)), 0.8)


func _depots() -> void:
	var garage := _world.get_node("SestroretskGarage") as Node3D
	_fit("mechanic", garage.transform.translated_local(Vector3(-2.92, 0.3825, -0.45)), 0.9)
	for bay: MeshInstance3D in _street.find_children("workshop_near_*", "MeshInstance3D", true, false):
		_fit("mechanic", bay.transform.translated_local(Vector3(-2.6, 0.31, -0.35)), 0.63)
		_fit("welder_man", bay.transform.translated_local(Vector3(2.85, 0.31, 0.4)), -0.95)
		_ground("trucker_smoke", bay.transform.translated_local(Vector3(-5.1, 0, 7.4)), 0.48)


func _waterfront() -> void:
	for site: Vector3 in [Port.BRONKA, Port.KOTLIN]:
		var quay := Transform3D(Basis(Vector3.UP, PI if site == Port.BRONKA else PI / 2), site)
		for x in [-33, 12]:
			_fit("loader", quay.translated_local(Vector3(x, 1.8, -3.4)), 1.35 if x < 0 else -1.35)
		for x in [-22, -43, 14, 33]:
			var spot := quay.translated_local(Vector3(x, 0, _luck.randf_range(17.5, 21)))
			if _world.sample_surface(spot.origin.x, spot.origin.z) == "OPEN_ICE":
				_stand("fisherman", spot, PI + _luck.randf_range(-1.3, 1.3))


func _stops() -> void:
	var lights := Plot.new()
	for head: Vector3 in _street._lanterns.heads + _world.streetlight_positions:
		lights.take(head.x, head.z, 14)
	for stop in _street._props.poses("bus_stop"):
		if lights.vacant(stop.origin.x, stop.origin.z, 0):
			continue
		var side := 1 if _luck.randf() < 0.5 else -1
		_ground("waiting_a", stop.translated_local(Vector3(1.25 * side, 0, 1.37)), -side * 0.32)
		var seat := stop.translated_local(Vector3(-0.74 * side, 0.17, 0.73))
		var boots := seat * Vector3(0, 0, 0.22)
		if absf(boots.y - _world.sample_height(boots.x, boots.z)) < 0.04:
			_fit("waiting_b", seat, 0)


func _warehouses() -> void:
	var count := 0
	for house: Dictionary in _world._houses:
		if house.model not in Works.SHEDS or _luck.randf() > 0.46:
			continue
		var yard := Transform3D(Basis(Vector3.UP, house.yaw), Vector3(house.x, 0, house.z))
		var side := 1 if _luck.randf() < 0.5 else -1
		var spot := yard.translated_local(Vector3(side * 3.8, 0, house.d / 2 + 3.7))
		if _stand("shoveler" if count % 3 == 1 else "loader", spot, -side * 1.83):
			count += 1
			if count == 32:
				break


func _towns(details: StreetDetails) -> void:
	var count := 0
	var neighbours := [Plot.new(), Plot.new(), Plot.new()]
	for model in ["festive_tree", "twin_lamp", "park_lamp"]:
		for group: Array in details._groups.get(model, {}).values():
			if model == "twin_lamp" and count >= 36:
				break
			for lamp: Transform3D in group:
				var side := 1 if _luck.randf() < 0.5 else -1
				var offset := Vector3(0.7, 0, 3.6 * side)
				if model == "festive_tree":
					offset = Vector3(4, 0, 3.4)
				var pose := lamp.translated_local(offset)
				var at := pose.origin
				var peers: Plot = neighbours[count % 3]
				if peers.vacant(at.x, at.z, 0) and _stand(WALKERS[count % 3], pose, PI if side > 0 else 0.0):
					peers.take(at.x, at.z, 10)
					count += 1
					if count == 56:
						return


func _stand(role: String, pose: Transform3D, yaw: float) -> bool:
	var point := pose.origin
	if not _street._open(point.x, point.z, 1, 1) or _world._near_any_poi(point.x, point.z, 34):
		return false
	return _ground(role, pose, yaw)


func _ground(role: String, pose: Transform3D, yaw: float) -> bool:
	pose.origin = _world.above_ground(pose.origin, 0)
	pose.origin.y = maxf(pose.origin.y, WorldBuilder.ICE_LEVEL)
	return _fit(role, pose, yaw)


func _fit(role: String, pose: Transform3D, yaw: float) -> bool:
	var at := pose.origin
	if _world.road_clearance_info(at.x, at.z).edge_dist < 1.5 or _world.banks.heap(at).y >= 0.05:
		return false
	if role not in ["trucker_lean", "waiting_b"]:
		yaw += _luck.randf_range(-0.27, 0.27)
	if role != "waiting_b":
		pose.basis.y *= _luck.randf_range(0.96, 1.04)
	pose = pose.rotated_local(Vector3.UP, yaw)
	_street._plot.take(at.x, at.z, 0.9)
	var index := get_child_count()
	for far in [false, true]:
		var key := role + ("_far" if far else "")
		if not _meshes.has(key):
			_meshes[key] = PropBatch.shape("people", key)
		var copy := MeshInstance3D.new()
		copy.name = role + ("_far_" if far else "_near_") + str(index)
		copy.transform = pose
		copy.mesh = _meshes[key]
		copy.custom_aabb = _meshes[role].get_aabb()
		copy.visibility_range_begin = 45 if far else 0
		copy.visibility_range_end = 220 if far else 45
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)
	return true
