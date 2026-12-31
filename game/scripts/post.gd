extends RefCounted
## Surveyed blocks with two neighbouring entrances and a roadside post box.

const BLOCKS := {
	"Сестрорецк": Vector2(-52, 347),
	"Зеленогорск": Vector2(-4346, -3599),
	"Кронштадт": Vector2(-3214, 3358),
	"Петергоф": Vector2(-752, 7620),
	"Бронка": Vector2(-4975, 5800),
	"Лахта": Vector2(2050, 3329),
	"У Деда": Vector2(-732, -1944),
	"Северный": Vector2(3888, 3430),
	"Сестрорецк, центр": Vector2(230, -13),
	"Сестрорецк, у гаража": Vector2(-27.53, 63.49),
}


func streets(world: WorldBuilder) -> Array[Dictionary]:
	var streets: Array[Dictionary] = []
	for zone: String in BLOCKS:
		for house in world._houses:
			var center := Vector2(house.x, house.z)
			if center.distance_to(BLOCKS[zone]) > 1:
				continue
			var front := Vector2(sin(house.yaw), cos(house.yaw))
			var side := front.orthogonal()
			var road := world.road_clearance_info(center.x, center.y)
			var verge: Vector2 = road.nearest + road.nearest.direction_to(center) * (road.half_w + 3.2)
			var yard: Vector2 = center + front * (house.d * 0.5 + 6.0)
			var bays := roundi(house.w / 12.0)
			var shift := 0.5 if bays % 2 == 0 else 0.0
			var rounds: Array[PackedVector3Array] = []
			var direction := -1.0 if zone == "Бронка" else 1.0
			var start: Vector2 = verge + side * 30 * direction
			for bay in [0, 1]:
				var door: Vector2 = center + side * ((bay - shift) * house.w / bays) + front * (house.d * 0.5 + 2.4)
				var path := PackedVector3Array()
				for point: Vector2 in [start, verge, yard, door + front * 3.6, door]:
					var at := Vector3(point.x, world.sample_height(point.x, point.y), point.y)
					if path.is_empty() or path[-1].distance_to(at) > 0.1:
						path.append(at)
				rounds.append(path)
			var post: Vector3 = rounds[0][0] + Vector3(side.x, 0, side.y) * direction
			post.y = world.sample_height(post.x, post.z)
			streets.append({"zone": zone, "rounds": rounds, "post": post, "first": floori((bays - 1) * 0.5) + 1})
			break
	return streets
