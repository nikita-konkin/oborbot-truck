class_name StreetFront
extends RefCounted
## Two wings share a parapet and a foundation on each surveyed street.

const CORNERS := [
	Vector2(-3110, 3297), Vector2(-3223, 3178), Vector2(-3414, 3225),
	Vector2(-74, -40), Vector2(-34, 88), Vector2(-141, -6),
	Vector2(-4388, -3186), Vector2(-4253, -3172), Vector2(-4171, -3456),
]


static func place(world: WorldBuilder, placements: Array[Dictionary], plot: Plot, woods: Plot) -> void:
	for corner: Vector2 in CORNERS:
		var front: Vector2 = (world.road_clearance_info(corner.x, corner.y).nearest - corner).normalized()
		var row := corner + Vector2(front.y, -front.x) * 24.5 + front * 6.5
		if not _open(world, plot, woods, corner, 18.3) or not _open(world, plot, woods, row, 16.3):
			continue
		var level := minf(world.sample_height(corner.x, corner.y), world.sample_height(row.x, row.y))
		for at: Vector2 in [corner, row]:
			var radius := 18.3 if at == corner else 16.3
			plot.take(at.x, at.y, radius)
			world.placed_building_centers.append(Vector4(at.x, level, at.y, radius))
			placements.append({
				"x": at.x, "y": level, "z": at.y, "yaw": atan2(front.x, front.y),
				"w": 23.0 if at == corner else 26.0, "d": 23.0 if at == corner else 10.0,
				"h": 26.4 if at == corner else 22.05, "levels": 5,
				"model": "stalinka_corner" if at == corner else "stalinka_row",
				"archetype": "khrushchevka_panel", "color": Color.WHITE,
			})


## Leave the courtyard and the four-metre passage under the arch open.
static func walls(site: Dictionary, solids: Array[Array]) -> void:
	var pose := Transform3D(Basis(Vector3.UP, site.yaw), Vector3(site.x, site.y, site.z))
	for wall in [
		[Vector3(-6.5, 10, 0), Vector3(10, 20, 23)],
		[Vector3(1.25, 10, 6.5), Vector3(5.5, 20, 10)],
		[Vector3(9.75, 10, 6.5), Vector3(3.5, 20, 10)],
		[Vector3(6, 12, 6.5), Vector3(4, 16, 10)],
	]:
		var box := BoxShape3D.new()
		box.size = wall[1]
		solids.append([box, pose.translated_local(wall[0])])


static func _open(world: WorldBuilder, plot: Plot, woods: Plot, at: Vector2, radius: float) -> bool:
	return plot.vacant(at.x, at.y, radius) and woods.vacant(at.x, at.y, radius) \
		and world.road_clearance_info(at.x, at.y).edge_dist > radius + 3.0 \
		and not world._near_any_poi(at.x, at.y, radius + 40.0)
