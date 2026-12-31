class_name Station
extends Node3D
## Road-facing service yards with ploughed entrances and pooled lighting.

const MOTELS := [Vector2(408.26, -1761.76), Vector2(-6500.32, 5531.83), Vector2(4267.60, 8381.86)]
const SHOPS := [Vector2(3109.15, 3414.38), Vector2(4000.90, -1555.74), Vector2(2375.90, 381.04), Vector2(266.80, 175.11)]


static func entrances(world: WorldBuilder) -> PackedVector2Array:
	var ways := PackedVector2Array()
	for lot: Vector2 in MOTELS + SHOPS:
		var road: Vector2 = world.road_clearance_info(lot.x, lot.y).nearest
		var along := lot.direction_to(road).orthogonal() * 4
		for side in [-1, 1]:
			ways.append(lot + along * side)
			ways.append(road + along * side)
	return ways


static func grade(world: WorldBuilder, at: Vector3, yaw: float) -> Transform3D:
	var dx := world.sample_height(at.x + 1, at.z) - world.sample_height(at.x - 1, at.z)
	var dz := world.sample_height(at.x, at.z + 1) - world.sample_height(at.x, at.z - 1)
	var tilt := Basis(Quaternion(Vector3.UP, Vector3(-dx, 2, -dz).normalized()))
	return Transform3D(tilt * Basis(Vector3.UP, yaw), world.above_ground(at, 0))


static func landmark(world: WorldBuilder, root: Node3D, visual: Node3D) -> void:
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		if part.name.begins_with("Steel-clad canopy column"):
			part.scale.y *= 4.4 / 3.82
			part.position.y += 0.29
		elif part.position.y > 4 and absf(part.position.x) < 8.3 and absf(part.position.z) < 5.2:
			part.position.y += 0.5
	root.add_child(ServiceModel.new(world, "payment_terminal", Transform3D(Basis.IDENTITY, Vector3(-5.95, 0.265, 0))))
	for item in [["price_stele", -9, 6], ["fuel_tank", -8, -7.6], ["air_post", 7.6, -5.7],
			["vending", -4.3, -5.8], ["charger_truck", 9.4, -1.6], ["toilet", 10, -8]]:
		root.add_child(ServiceModel.new(world, item[0], Transform3D(Basis.IDENTITY, Vector3(item[1], 0.2, item[2]))))


func build(world: WorldBuilder, plot: Plot, lamps: Lanterns, roadside: Roadside) -> void:
	name = "Services"
	for kiosk: MeshInstance3D in world.find_children("kiosk_detail", "MeshInstance3D", true, false):
		lamps.heads.append(kiosk.global_transform * Vector3(1.05, 2.42, 2.6))
	lamps.heads.append(world.get_node("SestroretskGarage").transform * Vector3(0, 4.15, 0))
	for lot: Vector2 in MOTELS + SHOPS:
		var front: Vector2 = world.road_clearance_info(lot.x, lot.y).nearest - lot
		var pose := grade(world, Vector3(lot.x, 0, lot.y), atan2(front.x, front.y))
		var yard := pose * Vector3(0, 0, 12)
		if not plot.vacant(lot.x, lot.y, 11) or not plot.vacant(yard.x, yard.z, 9):
			continue
		plot.take(lot.x, lot.y, 11)
		plot.take(yard.x, yard.z, 9)
		var motel := lot in MOTELS
		add_child(ServiceModel.new(world, "motel" if motel else "parts_shop", pose))
		if motel:
			add_child(ServiceModel.new(world, "toilet", pose.translated_local(Vector3(6, 0, -6.5))))
		for side in [-1, 1]:
			lamps.heads.append(pose * Vector3(3.14 * side, 6.28, 3.1) if motel else pose * Vector3(3.2 * side, 5.1, 4.2))
		roadside._yard(pose)
