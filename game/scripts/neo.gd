class_name Neo
extends Node3D
## Reserves checkpoint supports separately so the road beneath stays open.

var _world: WorldBuilder
var _plot: Plot
var _solids: Array[Array] = []
var _meshes := {}


func build(world: WorldBuilder, plot: Plot, lamps: Lanterns) -> void:
	name = "Neo"
	_world = world
	_plot = plot
	_monuments(lamps)
	_checkpoints(lamps)
	_industry(lamps)
	_terminals()
	world._build_solids(self, _solids)


func _monuments(lamps: Lanterns) -> void:
	var entry := _span("arch", Vector3(2010, 0, 3270), 11, Vector3(3.6, 11, 4))
	lamps.heads.append(entry * Vector3(0, 7.1, 0))
	_site("stele", entry.origin + entry.basis.x * 23, Vector3(5, 16, 3.6))
	var monument := _site("intellect", _world.poi_position("kpp_lakhta") + Vector3(-60, 0, 28), Vector3(6, 7, 5))
	lamps.uplight(monument * Vector3(0, 0.34, 5.4), monument * Vector3(0, 6, 0))
	_site("agitation", _world.poi_position("zelenogorsk"), Vector3(10, 7, 2))


func _checkpoints(lamps: Lanterns) -> void:
	var scan := _span("scanner", _world.poi_position("gorskaya_dam_entry"), 10, Vector3(1.65, 8, 2.4))
	lamps.heads.append(scan * Vector3(0, 6.2, 0))
	_site("watchtower", _world.poi_position("dam_dps_post") + Vector3(-46, 0, -11), Vector3(4.3, 12, 4.3))
	for id in ["kpp_strelna", "kpp_lakhta"]:
		var post := _site("pass_check", _world.poi_position(id) + Vector3(-41, 0, 21 if id == "kpp_strelna" else -4), Vector3(1.1, 2.1, 1))
		_site("barrier", post.origin + post.basis.x * 3, Vector3(1.2, 1.6, 1.2))


func _industry(lamps: Lanterns) -> void:
	var yard := Vector3(-4918, 0, 5652)
	var centre := _site("data_centre", yard, Vector3(12.4, 3.5, 3.4))
	lamps.heads.append(centre * Vector3(0, 5.7, 3.4))
	var plant := _site("cooling", centre * Vector3(14, 0, 0), Vector3(7.6, 4.4, 5))
	var steam := preload("res://scenes/steam.tscn").instantiate() as GPUParticles3D
	steam.position = plant * Vector3(1.78, 4.5, 0)
	steam.amount = 12
	steam.lifetime = 2.8
	add_child(steam)
	_site("orbita", centre * Vector3(-18, 0, 0), Vector3(8, 9, 8))
	_site("repeater", centre * Vector3(-5, 0, -14), Vector3(4, 18, 4))
	_site("server", centre * Vector3(8, 0, 2), Vector3(1.32, 2.3, 1.2))


func _terminals() -> void:
	for id in ["sestroretsk_garage", "kronstadt", "bronka"]:
		var depot := _world.poi_position(id)
		var desk := _site("waybill", depot, Vector3(1.4, 2.1, 1.5))
		_site("crt", desk * Vector3(-3.2, 0, 0), Vector3(1.25, 1.9, 1.4))
		_site("ratings", depot + Vector3(32, 0, -18), Vector3(4.9, 4, 1))
	for id in ["sestroretsk_azs", "kronstadt_azs", "zelenogorsk_azs"]:
		_site("tokens", _world.poi_position(id), Vector3(1.2, 2, 1.1))
	for id in ["peterhof", "zelenogorsk"]:
		_site("hologram", _world.poi_position(id), Vector3(2, 1.2, 2))


func _clear(at: Vector3, radius: float) -> bool:
	return _plot.vacant(at.x, at.z, radius + 1) and not _world._near_any_poi(at.x, at.z, radius + 26) and not _world.banks.trodden(at.x, at.z) and _world.road_clearance_info(at.x, at.z).edge_dist > radius + 1


func _span(model: String, target: Vector3, half: float, size: Vector3) -> Transform3D:
	var lane := _world.road_clearance_info(target.x, target.z)
	var radius := Vector2(size.x, size.z).length() * 0.5
	for i in 60:
		var probe: Vector2 = lane.nearest + lane.tangent * i * (3 if i % 2 else -3)
		var road := _world.road_clearance_info(probe.x, probe.y)
		var middle := _world.above_ground(Vector3(road.nearest.x, 0, road.nearest.y), 0)
		var pose := Transform3D(Basis.looking_at(Vector3(road.tangent.x, 0, road.tangent.y)), middle)
		if not _clear(middle + pose.basis.x * half, radius) or not _clear(middle - pose.basis.x * half, radius):
			continue
		for side in [-half, half]:
			var foot := pose.translated_local(Vector3(side, 0, 0))
			_plot.take(foot.origin.x, foot.origin.z, radius)
			_box(foot, size)
		_box(pose.translated_local(Vector3.UP * 6.7), Vector3(half * 2, 2, 1.6))
		_place(model, pose, 220)
		return pose
	push_error("No clear road span for " + model)
	return Transform3D.IDENTITY


func _site(model: String, target: Vector3, size: Vector3) -> Transform3D:
	var radius := Vector2(size.x, size.z).length() * 0.5
	for ring in range(0, 65, 4):
		for step in (24 if ring else 1):
			var at := target + Vector3.BACK.rotated(Vector3.UP, step * TAU / 24) * ring
			if not _clear(at, radius):
				continue
			var front := (_world.nearest_road_point(at) - at) * Vector3(1, 0, 1)
			var pose := Transform3D(Basis.looking_at(-front), _world.above_ground(at, 0))
			_plot.take(at.x, at.z, radius)
			if size.y <= 4:
				var access := pose * Vector3(0, 0, 2.4)
				_plot.take(access.x, access.z, 2.1)
			_place(model, pose, 90 if size.y < 4 else 220)
			_box(pose, size)
			return pose
	push_error("No clear site for " + model)
	return Transform3D.IDENTITY


func _box(pose: Transform3D, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append([shape, pose.translated_local(Vector3.UP * size.y * 0.5)])


func _place(model: String, pose: Transform3D, distance: float) -> void:
	var index := get_child_count()
	for far in [false, true]:
		var key := model + ("_far" if far else "")
		if not _meshes.has(key):
			_meshes[key] = PropBatch.shape("neo", key)
		var copy := MeshInstance3D.new()
		copy.name = model + ("_far_" if far else "_near_") + str(index)
		copy.transform = pose
		copy.mesh = _meshes[key]
		copy.custom_aabb = _meshes[model].get_aabb()
		copy.visibility_range_begin = distance if far else 0
		copy.visibility_range_end = distance * 6 if far else distance
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)
