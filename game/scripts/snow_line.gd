extends Node3D
## A continuous snowbound coast and a truck stop at the last cleared roads.

const INSET := 17.0
const PROFILE := [[29, -0.5], [24, 0.24], [19, 0.98], [15, 2.3], [9, 5.3], [3, 7.3], [-3, 6.1], [-12, 4.3], [-24, -2]]
const CHUNK := 72

var _world: WorldBuilder
var _wind := ShaderMaterial.new()
var _noise := FastNoiseLite.new()
var _luck := RandomNumberGenerator.new()


func build(world: WorldBuilder) -> void:
	name = "SnowLine"
	_world = world
	_wind.shader = preload("res://scripts/spindrift.gdshader")
	_luck.seed = 612033
	_noise.seed = 17120
	_noise.frequency = 0.034
	var corners := PackedVector2Array([world.city.LINE.front(), Vector2(world.terrain_x_max, world.terrain_z_min), Vector2(world.terrain_x_min, world.terrain_z_min), Vector2(world.terrain_x_min, world.terrain_z_max), world.city.LINE.back()])
	for i in range(1, corners.size()):
		var a := corners[i - 1]
		var b := corners[i]
		_side(Vector3(a.x, 0, a.y), Vector3(b.x, 0, b.y))
	_signs()


func _side(a: Vector3, b: Vector3) -> void:
	var along := a.direction_to(b)
	var inside := Vector3.UP.cross(along)
	var wall := StaticBody3D.new()
	wall.transform = Transform3D(Basis.looking_at(along), (a + b) * 0.5 + inside * (INSET - 14) + Vector3.UP * 40)
	var box := BoxShape3D.new()
	box.size = Vector3(28, 180, a.distance_to(b) + 60)
	wall.shape_owner_add_shape(wall.create_shape_owner(wall), box)
	add_child(wall)
	var count := ceili((a.distance_to(b) + 52) / 4.0)
	var previous := PackedVector3Array()
	var ice := PropBatch.shape("props", "ice_hummock")
	for start in range(0, count, CHUNK):
		var bank := SurfaceTool.new()
		var mist := SurfaceTool.new()
		var crags: Array[Transform3D] = []
		bank.begin(Mesh.PRIMITIVE_TRIANGLES)
		mist.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var center := a + along * (start * 4 + CHUNK * 2 - 26)
		for index in range(start, mini(count, start + CHUNK) + 1):
			var at := a + along * (index * 4 - 26)
			if index != start or previous.is_empty():
				previous = _drift(at, inside)
				if _luck.randf() < 0.28:
					var peak := previous[_luck.randi_range(3, 5)]
					var size := _luck.randf_range(0.9, 2.9)
					var turn := Basis(Vector3.UP, _luck.randf() * TAU).rotated(along, _luck.randf_range(-0.4, 0.4))
					crags.append(Transform3D(turn.scaled_local(Vector3(size, size * 0.85, size)), peak - Vector3.UP * 0.65))
			for point in previous:
				bank.add_vertex(point - center)
			for height: float in [-3.0, 22.0]:
				mist.set_uv(Vector2(index * 4, height))
				mist.add_vertex(_world.above_ground(at - inside * 3, height) - center)
			if index > start:
				for j in PROFILE.size() - 1:
					var first := (index - start - 1) * PROFILE.size() + j
					var next := first + PROFILE.size()
					for id in [first, first + 1, next, next, first + 1, next + 1]:
						bank.add_index(id)
		bank.generate_normals()
		var mesh := bank.commit()
		_strip(center, mesh, Surfaces.pack())
		_strip(center, mist.commit(), _wind)
		var snow := StaticBody3D.new()
		snow.position = center
		snow.shape_owner_add_shape(snow.create_shape_owner(snow), mesh.create_trimesh_shape())
		add_child(snow)
		if not crags.is_empty():
			add_child(PropBatch.batch(ice, crags, center, 340))


func _strip(center: Vector3, mesh: Mesh, surface: Material) -> void:
	var strip := MeshInstance3D.new()
	strip.position = center
	strip.mesh = mesh
	strip.material_override = surface
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	strip.visibility_range_end = 1750
	add_child(strip)


func _drift(at: Vector3, inside: Vector3) -> PackedVector3Array:
	var points := PackedVector3Array()
	var shift := _noise.get_noise_2d(at.x, at.z) * 5
	for band: Array in PROFILE:
		var spot: Vector3 = at + inside * (band[0] + shift + _luck.randf_range(-1.3, 1.3))
		var wave := _noise.get_noise_2d(spot.z * 1.8, spot.x * 1.8)
		var rise: float = band[1] * (1.0 + 0.23 * wave + _luck.randf_range(-0.08, 0.08))
		points.append(_world.above_ground(spot, rise))
	return points


func _signs() -> void:
	var sites := PackedVector3Array()
	var marker := PropBatch.shape("small", "delineator")
	for road: Dictionary in _world.get_map_roads():
		if road.kind not in ["dam", "highway", "secondary"]:
			continue
		for end in [0, -1]:
			var p: Array = road.pts[end]
			var q: Array = road.pts[1 if end == 0 else -2]
			var spot := Vector3(p[0], 0, p[2])
			if _world.interior.grow(-27).has_point(Vector2(spot.x, spot.z)) or _world.is_city(spot):
				continue
			var way := spot.direction_to(Vector3(q[0], 0, q[2]))
			var side := Vector3.UP.cross(way)
			var width := _world._road_half_width(road.kind)
			if not _world.interior.grow(-13).has_point(Vector2(spot.x + way.x * 9, spot.z + way.z * 9)):
				continue
			if Array(sites).any(func(site: Vector3) -> bool: return site.distance_to(spot) < 70):
				continue
			sites.append(spot)
			var turn := Basis.looking_at(-way)
			_sign(spot + way * 9 + side * (width + 1), turn, "ДАЛЬШЕ НЕ ЧИСТЯТ" if sites.size() % 2 else "ДОРОГА ЗАНЕСЕНА")
			for x in [-1, 1]:
				for i in 3:
					var pole := MeshInstance3D.new()
					pole.mesh = marker
					pole.transform = Transform3D(turn, _world.above_ground(spot + side * x * (width + 0.35) + way * i * 7, 0))
					pole.visibility_range_end = 220
					add_child(pole)
			if road.kind == "highway" and spot.x < _world.terrain_x_min + 45:
				_plough(spot - side * (width + 2.6) + way * 3, turn)


func _sign(spot: Vector3, turn: Basis, text: String) -> void:
	var sign := Node3D.new()
	sign.transform = Transform3D(turn, _world.above_ground(spot, 0))
	add_child(sign)
	for x in [-1, 1]:
		_world._place_box(sign, Vector3(x, 1.1, 0), Vector3(0.11, 2.5, 0.11), Color("56575a"), false)
	_world._place_box(sign, Vector3(0, 2.5, 0), Vector3(4.7, 1.15, 0.12), Color("f5db94"), false)
	_world._place_box(sign, Vector3(0, 2.5, 0.07), Vector3(4.54, 1, 0.05), Color("932a16"), false)
	var label := Label3D.new()
	label.text = text
	label.font_size = 66
	label.pixel_size = 0.0065
	label.outline_size = 2
	label.position = Vector3(0, 2.5, 0.105)
	label.visibility_range_end = 195
	sign.add_child(label)
	label.double_sided = false
	preload("res://scripts/sign_label_fit.gd").fit(label, Vector2(4.54, 1), Vector2(0.09, 0.05), label.pixel_size)


func _plough(spot: Vector3, turn: Basis) -> void:
	var body := StaticBody3D.new()
	body.name = "AbandonedPlough"
	body.transform = Transform3D(turn.rotated(Vector3.UP, PI - 0.74), _world.above_ground(spot, -0.32))
	var bounds := TransportModel.pair(body, "kamaz_plow", 0)
	var shape := BoxShape3D.new()
	shape.size = bounds.size
	var id := body.create_shape_owner(body)
	body.shape_owner_set_transform(id, Transform3D(Basis.IDENTITY, bounds.get_center()))
	body.shape_owner_add_shape(id, shape)
	add_child(body)
