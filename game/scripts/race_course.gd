extends RefCounted
## A marked course assembled from directed sections of the surveyed roads.

const Lane := preload("res://scripts/lane_path.gd")
const TABLE := {
	"dam": {
		"title": "Дамба  ·  До звона", "laps": 1, "level": 1, "prize": 2900,
		"crew": [["Шарынин", 4], ["Галина", 5]],
		"roads": [[454, 205, 0], [455, 0, 6], [190, 37, 0], [191, 0, 14], [209, 12, 0], [208, 0, 11]]
	},
	"town": {
		"title": "Сестрорецк  ·  Вторая смена", "laps": 3, "level": 0, "prize": 2700,
		"crew": [["Галина", 5], ["Федя", 7]],
		"roads": [[129, 10, 44], [130, 39, 0], [129, 0, 10]]
	},
	"park": {
		"title": "Петергоф  ·  Фонтаны спят", "laps": 2, "level": 1, "prize": 2600,
		"crew": [["Карпыза", 10], ["Лида", 9]],
		"roads": [[107, 24, 33], [111, 0, 26], [276, 0, 24], [489, 0, 3], [109, 29, 0], [107, 0, 24]]
	},
	"port": {
		"title": "Бронка  ·  Порожняк", "laps": 2, "level": 2, "prize": 4000,
		"crew": [["Конкин", 14], ["Стас", 8]],
		"roads": [[158, 95, 0], [159, 0, 94], [418, 25, 0], [158, 101, 95]]
	},
	"ice": {
		"title": "Губа  ·  На огни", "laps": 1, "level": 1, "prize": 2300,
		"crew": [["Соня", 6], ["Карпыза", 2]],
		"ice": [Vector2(-2620, 4000), Vector2(-1860, 3790), Vector2(-1120, 4080), Vector2(-310, 4300), Vector2(430, 4740), Vector2(1250, 4780)]
	},
	"reef": {
		"title": "Риф  ·  Кристалл", "laps": 1, "level": 0, "prize": 2700,
		"crew": [["Галина", 13], ["Конкин", 3]],
		"ice": [Vector2(-850, 1450), Vector2(-1850, 1540), Vector2(-3000, 1640), Vector2(-4100, 1910), Vector2(-4870, 2180), Vector2(-5370, 2130)]
	},
	"forest": {
		"title": "Зеленогорск  ·  Просека", "laps": 1, "level": 1, "prize": 3600,
		"crew": [["Карпыза", 2], ["Стёпа", 12]],
		"roads": [[106, 4, 86], [145, 0, 2], [428, 0, 27], [540, 0, 3], [1222, 0, 4], [1257, 0, 2], [1259, 0, 4], [442, 27, 0], [443, 0, 22], [464, 11, 0], [50, 72, 0], [51, 0, 63], [115, 0, 3], [70, 7, 0], [69, 0, 10], [146, 6, 0], [147, 0, 15]]
	},
	"wall": {
		"title": "Лахта  ·  До стены", "laps": 1, "level": 0, "prize": 2900,
		"crew": [["Лида", 9], ["Шарынин", 11]],
		"roads": [[147, 27, 47], [130, 39, 0], [132, 0, 21], [184, 23, 0], [186, 0, 16], [412, 0, 20], [309, 19, 0], [310, 0, 2], [149, 1, 0], [43, 5, 0], [42, 2, 0], [41, 0, 49], [148, 0, 2], [506, 0, 4], [44, 59, 0], [45, 0, 14], [47, 0, 3], [48, 0, 1]]
	},
	"zsd": {
		"title": "ЗСД  ·  Верхний ярус", "laps": 1, "level": 2, "prize": 2100,
		"crew": [["Шарынин", 18], ["Федя", 4]],
		"bridge": true
	},
	"loop": {
		"title": "Разлив  ·  Малый круг", "laps": 2, "level": 0, "prize": 2400,
		"crew": [["Федя", 7], ["Лида", 9]],
		"roads": [[67, 12, 23], [255, 46, 0], [256, 0, 10], [68, 24, 0], [67, 0, 12]]
	},
	"trail": {
		"title": "Чёрная речка  ·  Ночная смена", "night": true, "laps": 1, "level": 0, "prize": 2600,
		"crew": [["Стёпа", 12], ["Соня", 6]],
		"roads": [[1924, 53, 0], [1126, 6, 0], [1127, 0, 4], [1965, 3, 0], [1964, 0, 2], [2053, 9, 0], [2052, 0, 2], [655, 2, 0], [652, 7, 0], [651, 0, 9], [704, 0, 5], [2088, 25, 0], [675, 10, 0], [625, 29, 0], [623, 14, 0], [622, 0, 9], [2012, 2, 0], [2011, 0, 2], [520, 10, 0]]
	},
	"east": {
		"title": "Каменка  ·  Дальний свет", "laps": 1, "level": 1, "prize": 3100,
		"crew": [["Шарынин", 4], ["Карпыза", 10]],
		"roads": [[54, 6, 55], [420, 4, 0], [408, 5, 0], [407, 29, 0], [406, 0, 7], [487, 3, 0], [488, 0, 7], [207, 2, 0], [205, 4, 0], [204, 0, 3], [323, 0, 2], [474, 0, 59], [260, 47, 0], [259, 0, 16], [173, 43, 0], [93, 13, 0]]
	},
	"pines": {
		"title": "Сосны  ·  Три оборота", "laps": 3, "level": 1, "prize": 3300,
		"crew": [["Конкин", 14], ["Галина", 5]],
		"roads": [[874, 10, 0], [872, 9, 0], [871, 0, 6], [1929, 18, 0], [1927, 0, 28], [874, 19, 10]]
	},
	"shift": {
		"title": "Парголово  ·  Пересменка", "laps": 1, "level": 2, "prize": 3500,
		"crew": [["Стас", 8], ["Федя", 7]],
		"roads": [[105, 0, 144], [469, 0, 3], [462, 68, 0], [287, 38, 0], [239, 63, 0]]
	},
	"north": {
		"title": "Северное шоссе  ·  До рассвета", "laps": 1, "level": 2, "prize": 4700,
		"crew": [["Карпыза", 2], ["Шарынин", 18]],
		"roads": [[102, 18, 0], [64, 46, 0], [65, 0, 141], [93, 0, 13], [173, 0, 43], [287, 0, 38], [462, 0, 68], [469, 3, 0], [105, 144, 0]]
	},
}

var world: WorldBuilder
var key: String
var spec: Dictionary
var lane: Lane
var prize: int
var fee: int
var deck := PackedVector2Array()
const INTERVAL := 10.0

var outline := PackedVector2Array()
var bounds := Rect2()
var turns: Array[Vector2] = []
var surface := "асфальт"
var gates := PackedFloat32Array([0.0])

func _init(bay: WorldBuilder, id: String) -> void:
	world = bay
	key = id
	spec = TABLE[id]
	prize = spec.prize
	fee = 200 + spec.level * 100
	var line := PackedVector2Array(spec.get("ice", []))
	if spec.has("bridge"):
		line = _viaduct()
	for section: Array in spec.get("roads", []):
		var road: Array = world.get_map_roads()[section[0]].pts
		var step := signi(section[2] - section[1])
		for index in range(section[1], section[2] + step, step):
			var spot := Vector2(road[index][0], road[index][2])
			if line.is_empty() or line[-1] != spot:
				line.append(spot)
	lane = Lane.new(line, Vector2.ZERO, 0.0, 0.0, true)
	_survey()
	var count := ceili(lane.length() / 52.0) if spec.laps > 1 else ceili(lane.length() / 85.0)
	for index in range(1, count * spec.laps + 1):
		gates.append(lane.length() * index / count)

func _survey() -> void:
	bounds = Rect2(lane.point(0), Vector2.ZERO)
	var bends := []
	for index in ceili(lane.length() / INTERVAL):
		var at := index * INTERVAL
		var point := lane.point(at)
		outline.append(point)
		bounds = bounds.expand(point)
		if world.sample_surface(point.x, point.y) == "FOREST_TRAIL":
			surface = "лес"
		var angle := absf(lane.heading(at - 25).angle_to(lane.heading(at + 25)))
		if angle > 0.04:
			bends.append(Vector2(angle, index))
	outline.append(lane.point(lane.length()))
	bounds = bounds.expand(outline[-1])
	bends.sort()
	bends.reverse()
	for bend: Vector2 in bends:
		var point := outline[int(bend.y)]
		if turns.is_empty() or turns.all(func(other: Vector2) -> bool: return point.distance_to(other) > bounds.size.length() * 0.12):
			turns.append(point)
		if turns.size() == 4:
			break
	if spec.has("ice"):
		surface = "лёд"

func length() -> float:
	return lane.length() * spec.laps

func distance(at: float) -> float:
	return fposmod(at, lane.length()) if spec.laps > 1 else minf(at, lane.length())

func pose(at: float, side := 0.0) -> Transform3D:
	at = distance(at)
	var way := lane.heading(at)
	if not deck.is_empty():
		side *= clampf((at - 132) / 40, 0, 1)
	if key == "forest" and at > 2100 and at < 2600:
		side *= 0.3
	var pos := lane.point(at) - way.orthogonal() * side
	var pose := world.road_transform(Vector3(pos.x, 0, pos.y), Vector3(way.x, 0, way.y))
	for index in range(1, deck.size()):
		var low := deck[index - 1]
		var high := deck[index]
		if at >= low.x and at <= high.x:
			var grade := (high.y - low.y) / (high.x - low.x)
			pose.basis = Basis.looking_at(Vector3(way.x, grade, way.y))
			pose.origin.y = low.y + grade * (at - low.x)
			break
	return pose

func _viaduct() -> PackedVector2Array:
	var route := Curve2D.new()
	for road: Dictionary in world.get_map_roads():
		if road.kind == "zsd":
			for point: Array in road.pts:
				route.add_point(Vector2(point[0], point[2]))
			break
	var first := INF
	var last := 0.0
	for metre in range(0, int(route.get_baked_length()), 30):
		var spot := route.sample_baked(metre)
		if world.sample_height(spot.x, spot.y) <= 0.05:
			first = minf(first, metre)
			last = metre
	var start := route.get_baked_length() - 42
	var approach := route.sample_baked(start)
	var shoulder := approach.direction_to(route.sample_baked(start - 80)).orthogonal() * -WorldBuilder.PLAZA_LANE_M
	var line := PackedVector2Array([approach + shoulder, route.sample_baked(start - 122) + shoulder, route.sample_baked(start - 202)])
	for index in range(route.point_count - 2, 0, -1):
		var point := route.get_point_position(index)
		if route.get_closest_offset(point) > first:
			line.append(point)
	line.append(route.sample_baked(first - 215))
	var south := route.sample_baked(last + 240)
	var north := route.sample_baked(first - 240)
	var level := maxf(12, maxf(world.sample_height(south.x, south.y), world.sample_height(north.x, north.y)))
	deck.append(Vector2(start - last - 240, world.sample_height(south.x, south.y)))
	deck.append(Vector2(start - last, level))
	deck.append(Vector2(start - first, level))
	deck.append(Vector2(start - first + 240, world.sample_height(north.x, north.y)))
	return line

func kit(index := 0) -> Dictionary:
	var shade: String = ["097a78", "6b1222", "d9a21b", "1f3a68", "b8130b", "8db36a", "d9661f", "6ea8c4", "3a3f44", "af4875", "78b23d", "c77932", "54419d", "2589bc", "f7e9be"][TABLE.keys().find(key)]
	if index == 1:
		shade = "6dd6ee" if Color(shade).r > 0.55 else "ff8243"
	var coat := {"color": shade, "finish": "metallic"}
	return {"paint": {"cab": coat, "bonnet": coat}, "roof_lightbar": 1}

func depot() -> String:
	var finish := pose(length()).origin
	var gap := INF
	var destination := ""
	for site in preload("res://scripts/depot_yard.gd").SITES:
		var distance_m := finish.distance_to(site.anchor)
		if distance_m < gap:
			gap = distance_m
			destination = site.poi
	return destination

func refusal(cargo: bool, coupled: bool, order: bool, funds: float) -> String:
	if cargo:
		return "Сначала сдайте груз, он на гонку не записан"
	if coupled:
		return "Отцепите полуприцеп клавишей T"
	if order:
		return "Завершите заказ, диспетчер секундомер не выключит"
	if funds < fee:
		return "На взнос не хватает %d ₽" % ceili(fee - funds)
	return ""
