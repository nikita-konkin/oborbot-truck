class_name Works
extends Node3D
## Reserves industrial sites before roadside props and undergrowth are scattered.

const SHEDS := {
	"brick_warehouse": Vector3(15, 6.6, 8),
	"sheet_warehouse": Vector3(13, 5.6, 10),
	"box_hangar": Vector3(11.4, 6.25, 8.4),
	"round_hangar": Vector3(11, 6.5, 8.8),
}


static func replace(world: WorldBuilder, houses: Array[Dictionary], woods: Plot) -> void:
	for house in houses:
		if house.archetype != "industrial_hangar" or not house.model.is_empty():
			continue
		var radius := Vector2(house.w, house.d).length() / 2
		if not woods.vacant(house.x, house.z, radius) or world._near_any_poi(house.x, house.z, radius + 25):
			continue
		var road := world.road_clearance_info(house.x, house.z)
		var front: Vector2 = road.nearest - Vector2(house.x, house.z)
		for model: String in SHEDS:
			var size: Vector3 = SHEDS[model]
			var depth: float = {"brick_warehouse": 13.6, "sheet_warehouse": 11.6, "round_hangar": 9.75, "box_hangar": 10.0}[model]
			if house.w < size.x + 0.8 or house.d < depth:
				continue
			house.model = model
			house.y += 0.15
			house.yaw = atan2(front.x, front.y)
			house.w = size.x
			house.h = size.y
			house.d = size.z
			break


var _solids: Array[Array] = []
var _meshes := {}


func build(world: WorldBuilder, plot: Plot, lamps: Lanterns) -> void:
	name = "Works"
	for house in world._houses:
		if house.model in SHEDS:
			var pose := Transform3D(Basis(Vector3.UP, house.yaw), Vector3(house.x, house.y, house.z))
			var height: float = {"sheet_warehouse": 4.55, "brick_warehouse": 5.45, "box_hangar": 5.4, "round_hangar": 4.97}[house.model]
			var offset := 3.1 if house.model == "sheet_warehouse" else 0.0
			lamps.heads.append(pose * Vector3(offset, height, house.d / 2 + 0.62))
			if house.model == "brick_warehouse":
				plot.take(house.x, house.z, 10.0)
	for at in [Vector2(-3863, 2912), Vector2(-4942, 5642)]:
		_place(plot, "substation", _street(world, at), 13.1, Vector3(18, 2.2, 18))
	for at in [Vector2(-3353, 3539), Vector2(-3810, 2948)]:
		var pump := _street(world, at)
		_place(plot, "pump_station", pump, 8.5, Vector3(10, 4.7, 7))
		for side in [-1, 1]:
			_box(pump, Vector3(6.2, 1, side * 1.6), Vector3(2.4, 2, 0.9))
	_depot(world, plot, lamps, Vector2(21, 47), -PI / 2)
	_depot(world, plot, lamps, Vector2(-813, -1881), PI / 2)
	_place(plot, "kiosk", _street(world, Vector2(-3296, 3525)), 2.2, Vector3(3, 3, 2.5))
	_place(plot, "kiosk_pair", _street(world, Vector2(-593, -1701)), 3.6, Vector3(6.2, 3, 2.5))
	_place(plot, "lattice", _street(world, Vector2(-617, -1721)), 5.6, Vector3.ZERO)
	_place(plot, "relay", _street(world, Vector2(-3834, 2885)), 5.6, Vector3.ZERO)
	_line(world, plot)
	_crossing(world, plot)
	world._build_solids(self, _solids)


func _crossing(world: WorldBuilder, plot: Plot) -> void:
	var road := world.road_clearance_info(-3796, 2984)
	var axis: Vector2 = road.tangent
	var center := Vector3(road.nearest.x, 0, road.nearest.y)
	var pose := Transform3D(Basis(Vector3.UP, atan2(axis.x, axis.y)), world.above_ground(center, 0))
	_place(plot, "pipeline", pose, 0, Vector3.ZERO)
	_box(pose, Vector3(0, 8.12, 0), Vector3(28, 1.44, 2.9))
	for side in [-1, 1]:
		for i in range(13, 32, 2):
			var point := pose * Vector3(i * side, 0, 0)
			plot.take(point.x, point.z, 2)
		_box(pose, Vector3(14 * side, 3.5, 0), Vector3(1, 9.5, 3))
		_box(pose, Vector3(22 * side, 2.7, 0), Vector3(16, 1, 2.2))
		for x in [21, 28, 30]:
			_box(pose, Vector3(x * side, 0.4, 0), Vector3(1, 4, 2.5))


func _line(world: WorldBuilder, plot: Plot) -> void:
	var turn := Basis(Vector3.UP, PI / 6)
	var start := Vector3(-4942, 0, 5642)
	var previous := Vector3.ZERO
	var points := PackedVector3Array()
	for i in 6:
		var at := world.above_ground(start + turn.z * (35 + i * 115), 0)
		var model := "anchor" if i in [0, 5] else "pylon"
		_place(plot, model, Transform3D(turn, at), 6.7, Vector3.ZERO)
		if i > 0:
			for side in [-1, 1]:
				for arm in [Vector2(5, 21), Vector2(4, 27)]:
					var offset: Vector3 = turn.x * side * arm.x + Vector3.UP * arm.y
					for j in 24:
						for k in [j, j + 1]:
							var t := float(k) / 24
							points.append(previous.lerp(at, t) + offset - Vector3.UP * 18 * t * (1 - t))
		previous = at
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	var wires := ArrayMesh.new()
	wires.add_surface_from_arrays(Mesh.PRIMITIVE_LINES, arrays)
	wires.surface_set_material(0, Surfaces.named("dark"))
	var span := MeshInstance3D.new()
	span.mesh = wires
	span.name = "Conductors"
	span.visibility_range_end = 1600
	add_child(span)


func _depot(world: WorldBuilder, plot: Plot, lamps: Lanterns, at: Vector2, yaw: float) -> void:
	var yard := Transform3D(Basis(Vector3.UP, yaw), Vector3(at.x, 0, at.y))
	var gate := world.above_ground(yard.origin, 0)
	yard.origin = gate
	_place(plot, "gatehouse", yard, 8.8, Vector3.ZERO)
	_box(yard, Vector3(-6, 1.4, 0), Vector3(4, 4, 3.6))
	for side in [-1, 1]:
		_box(yard, Vector3(side * 3.65, 1.5, -0.26), Vector3(0.32, 3, 3.6))
	var scale := yard.translated_local(Vector3(0, 0, -15))
	scale.origin = world.above_ground(scale.origin, 0)
	var slope := (world.above_ground(scale * Vector3.BACK, 0).y - scale.origin.y)
	scale.basis = scale.basis * Basis(Vector3.RIGHT, -atan(slope))
	_place(plot, "weighbridge", scale, 9.5, Vector3.ZERO)
	_box(scale, Vector3(5, 1.4, 0), Vector3(3.8, 3.8, 3.6))
	_box(scale, Vector3(0, -0.25, 0), Vector3(4.6, 0.98, 12))
	for side in [-1, 1]:
		_box(scale, Vector3(side * 2.23, 0.4, 0), Vector3(0.18, 0.36, 12))
		var ramp := scale.translated_local(Vector3(0, -0.5, side * 7.5))
		ramp.basis = ramp.basis * Basis(Vector3.RIGHT, side * atan(0.18))
		_box(ramp, Vector3.ZERO, Vector3(4.6, 0.93, 3.05))
	var shop := yard.translated_local(Vector3(0, 0, -38))
	shop.origin = world.above_ground(shop.origin, 0)
	_place(plot, "workshop", shop, 12.5, Vector3.ZERO)
	_box(shop, Vector3(0, -0.26, 0), Vector3(18, 1.14, 12))
	_box(shop, Vector3(0, 3.6, -5.85), Vector3(18, 7.2, 0.3))
	_box(shop, Vector3(0, 6.3, 5.85), Vector3(4.7, 1.8, 0.3))
	for side in [-1, 1]:
		_box(shop, Vector3(side * 8.85, 3.6, 0), Vector3(0.3, 7.2, 12))
		_box(shop, Vector3(side * 5.675, 3.6, 5.85), Vector3(6.65, 7.2, 0.3))
	var interior := ServiceBay.new()
	add_child(interior)
	interior.depot(world, shop, lamps)
	for x in [-5.7, 0, 5.7]:
		lamps.heads.append(shop * Vector3(x, 5.98, 7.24))
	var office := yard.translated_local(Vector3(-17, 0, -23))
	office.origin = world.above_ground(office.origin, 0)
	_place(plot, "dispatch", office, 7.1, Vector3(10, 6.6, 7))


func _street(world: WorldBuilder, at: Vector2) -> Transform3D:
	var front: Vector2 = world.road_clearance_info(at.x, at.y).nearest - at
	return Transform3D(Basis(Vector3.UP, atan2(front.x, front.y)), Vector3(at.x, world.sample_height(at.x, at.y), at.y))


func _place(plot: Plot, model: String, pose: Transform3D, radius: float, size: Vector3) -> void:
	plot.take(pose.origin.x, pose.origin.z, radius)
	if model in ["lattice", "relay", "anchor", "pylon"]:
		var foot := 2.4 if model == "pylon" else (3.4 if model == "anchor" else 3.2)
		for x in [-foot, foot]:
			for z in [-foot, foot]:
				_box(pose, Vector3(x, 2, z), Vector3(1, 6, 1))
	if size != Vector3.ZERO:
		_box(pose, Vector3.UP * (size.y - 1) / 2, size + Vector3.UP)
	var index := get_child_count()
	for far in [false, true]:
		var key := model + ("_far" if far else "")
		if not _meshes.has(key):
			_meshes[key] = PropBatch.shape("works", key)
		var copy := MeshInstance3D.new()
		copy.name = model + ("_far_" if far else "_near_") + str(index)
		copy.transform = pose
		copy.mesh = _meshes[key]
		copy.custom_aabb = _meshes[model].get_aabb()
		copy.visibility_range_begin = 225.0 if far else 0.0
		copy.visibility_range_end = 3600.0 if far else 225.0
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.set_meta("radius", radius)
		add_child(copy)


func _box(pose: Transform3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append([shape, pose.translated_local(center)])
