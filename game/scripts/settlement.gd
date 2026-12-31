class_name Settlement
extends RefCounted
## Road-facing buildings on surveyed lots, reserved before drifts and trees.

const BALCONIES := ["balcony", "balcony", "loggia", "veranda"]
const NORTH := ["pesochny", "sertolovo", "chernaya_rechka", "arfa"]
const LOTS := {
	"": [5, "khrushchevka_panel", Vector3(24, 15, 12), Vector2(-4975, 5800), Vector2(2050, 3329), Vector2(-732, -1944)],
	"kitchen": [2, "industrial_hangar", Vector3(30, 13, 15), Vector2(-3101, 3508), Vector2(3948, 3429), Vector2(-3361, 3269), Vector2(-79, -89), Vector2(-4238, -3335), Vector2(-1051, 7187)],
	"commune": [4, "khrushchevka_panel", Vector3(28, 13.5, 12), Vector2(-3519, 3367), Vector2(4038, 3407), Vector2(-3244, 3449), Vector2(-84, 82), Vector2(-4235, -3266), Vector2(-1050, 7256)],
	"nine_storey": [9, "tower_2033", Vector3(24, 28.5, 12), Vector2(3876, 3648), Vector2(-3390, 3617), Vector2(-3384, 3316), Vector2(-68, 118), Vector2(-4377, -3510), Vector2(-999, 7284)],
	"abandoned": [1, "dacha_winter", Vector3(9, 5.8, 8), Vector2(-734, -2026), Vector2(-4913, 5651), Vector2(-3211, 3407), Vector2(26, 82), Vector2(-4248, -3310), Vector2(-923, 7296)],
	"cottage": [2, "dacha_winter", Vector3(11, 7.8, 9), Vector2(3984, 3486), Vector2(-315, -2033), Vector2(-3313, 3410), Vector2(-85, 22), Vector2(-4243, -3366), Vector2(-1024, 7279)],
}


static func place(world: WorldBuilder, placements: Array[Dictionary], plot: Plot, woods: Plot) -> void:
	_villages(world, placements, plot, woods)
	for model: String in LOTS:
		var size: Vector3 = LOTS[model][2]
		var radius := Vector2(size.x, size.z).length() * 0.5 + 2.0
		for at: Vector2 in LOTS[model].slice(3):
			var road := world.road_clearance_info(at.x, at.y)
			if road.edge_dist < radius + 3.0 or is_inf(road.edge_dist) or world._near_any_poi(at.x, at.y, radius + 40.0):
				continue
			if not plot.vacant(at.x, at.y, radius) or not woods.vacant(at.x, at.y, radius):
				continue
			var front: Vector2 = road.nearest - at
			var y := world.sample_height(at.x, at.y)
			plot.take(at.x, at.y, radius)
			world.placed_building_centers.append(Vector4(at.x, y, at.y, radius))
			placements.append({
				"x": at.x, "y": y, "z": at.y, "w": size.x, "h": size.y, "d": size.z,
				"yaw": atan2(front.x, front.y), "levels": LOTS[model][0],
				"archetype": LOTS[model][1], "model": model, "color": Color.WHITE,
			})


static func _villages(world: WorldBuilder, placements: Array[Dictionary], plot: Plot, woods: Plot) -> void:
	for id: String in NORTH:
		var center := world.poi_position(id)
		var road := world.road_clearance_info(center.x, center.z)
		var axis: Vector2 = road.tangent
		for i: int in [-5, -4, -3, -2, 2, 3, 4, 5]:
			var spot := Vector2(center.x, center.z) + axis * (i * 29.0)
			var lane := world.road_clearance_info(spot.x, spot.y)
			for side: int in [-1, 1]:
				if (i + side) % 4 == 0:
					continue
				var at: Vector2 = lane.nearest + lane.tangent.orthogonal() * side * (23 + absi(i * 7 + side) % 11)
				var near := world.road_clearance_info(at.x, at.y)
				if Station.SHOPS.any(func(lot: Vector2): return lot.distance_to(at) < 34):
					continue
				if near.edge_dist < 14 or not plot.vacant(at.x, at.y, 11) or not woods.vacant(at.x, at.y, 10):
					continue
				var front: Vector2 = near.nearest - at
				var y := world.sample_height(at.x, at.y)
				var loghouse := id in ["arfa", "chernaya_rechka"] and i % 2 == 0
				var home := "dream_brick" if id == "sertolovo" or i * side == 3 else "dream_plank"
				plot.take(at.x, at.y, 10)
				world.placed_building_centers.append(Vector4(at.x, y, at.y, 10))
				placements.append({
					"x": at.x, "y": y - 0.15, "z": at.y, "yaw": atan2(front.x, front.y),
					"w": 8.56 if loghouse else 6.59, "h": 7.17 if loghouse else 7.91, "d": 14.88 if loghouse else 13.82,
					"archetype": "dacha_winter", "model": "izba" if loghouse else home, "levels": 2, "color": Color.WHITE,
				})


## The four-column sheet repeats 1.25 times across each bay and five floors.
static func dress(site: Dictionary, houses: Dictionary) -> void:
	var cell := Vector2i(floori(site.x / 128.0), floori(site.z / 128.0))
	var home := Transform3D(Basis(Vector3.UP, site.yaw), Vector3(site.x, site.y, site.z))
	var bays := maxi(1, roundi(site.w / 12.0))
	var span: float = site.w / bays
	var rise: float = site.h * 0.94 / site.levels
	var scale := Vector3(span / 12.0, rise / 2.914, 1.0)
	for bay in bays:
		var middle: float = (bay + 0.5) * span - site.w * 0.5
		var porch := home.translated_local(Vector3(middle, 0, site.d * 0.5))
		houses.get_or_add("porch", {}).get_or_add(cell, []).append(porch.scaled_local(scale))
		for floor in range(1, site.levels):
			for side in [-1, 1]:
				for column in [-1, 1]:
					var x: float = middle + column * span * 0.2
					var wall := home.translated_local(Vector3(x, rise * floor, site.d * side * 0.5))
					var pose := wall.rotated_local(Vector3.UP, PI if side < 0 else 0.0)
					var index := absi(hash(Vector4i(roundi(site.x), bay, floor, side * 2 + column)))
					var model: String = BALCONIES[index % BALCONIES.size()]
					houses.get_or_add(model, {}).get_or_add(cell, []).append(pose.scaled_local(scale))
