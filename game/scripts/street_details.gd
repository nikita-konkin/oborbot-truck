class_name StreetDetails
extends Node3D
## Short-range decorations, paired tree meshes and narrow post colliders.

const TREES := ["linden", "oak", "rowan", "birch_a"]
const DISTANT := ["festive_tree", "flagpole", "billboard", "freight_banner", "park_lamp", "twin_lamp"]
const TINY := ["icicles", "garland", "grille", "manhole", "shovel", "battery", "jerrycan", "cone", "delineator", "gas_pipe", "hydrant", "cartons"]
const POSTS := {
	"linden": [0.26], "oak": [0.39], "rowan": [0.14], "birch_a": [0.19], "festive_tree": [0.32],
	"park_lamp": [0.18], "twin_lamp": [0.16], "flagpole": [0.13], "hydrant": [0.16],
	"billboard": [0.15, 2.73], "freight_banner": [0.15, 2.34],
}

var _groups := {}
var _street: Scenery


func build(street: Scenery) -> void:
	name = "StreetDetails"
	_street = street
	_squares()
	_yards()
	_roads()
	var solids: Array[Array] = []
	for model: String in _groups:
		_draw(model, solids)
	_street._world._build_solids(self, solids)


func _add(model: String, pose: Transform3D) -> void:
	var span := 96.0 if (model in TREES or model in DISTANT) else 160.0
	var cell := Vector2i(floori(pose.origin.x / span), floori(pose.origin.z / span))
	_groups.get_or_add(model, {}).get_or_add(cell, []).append(pose)


func _stand(model: String, pose: Transform3D, radius: float, sink := 0.045) -> bool:
	var x := pose.origin.x
	var z := pose.origin.z
	var world := _street._world
	if not _street._open(x, z, radius, radius) or world.road_clearance_info(x, z).edge_dist < radius + 0.7:
		return false
	pose.origin.y = world.sample_height(x, z) - sink
	if pose.origin.y < 0.6 or world.banks.heap(pose.origin).y >= 0.05:
		return false
	_street._plot.take(x, z, radius)
	_add(model, pose)
	if model == "park_lamp":
		_street._lanterns.heads.append(pose * Vector3(0, 4.64, 0))
	if model == "twin_lamp":
		for xhead in [-2, 2]:
			_street._lanterns.heads.append(pose * Vector3(xhead, 8.13, 0))
	return true


func _squares() -> void:
	for hub in ["sestroretsk_garage", "kronstadt", "zelenogorsk", "peterhof"]:
		var poi: Dictionary = _street._world.pois[hub]
		var square := false
		for i in 72:
			var at := Vector3(poi.x, 0, poi.z) + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4) * (32 + i)
			var pose := Transform3D(Basis(Vector3.UP, i), at)
			if not square and _stand("festive_tree", pose, 3.2):
				square = true
				_stand("flagpole", pose.translated_local(Vector3(-5, 0, 1)), 1.5)
				_stand("park_lamp", pose.translated_local(Vector3(5, 0, 1)), 0.65)
			elif i % (3 if hub == "peterhof" else 9) == 0:
				_stand("oak", pose, 5.2)


func _yards() -> void:
	for house: Dictionary in _street._world._houses:
		var pose := Transform3D(Basis(Vector3.UP, house.yaw), Vector3(house.x, house.y, house.z))
		var seed := absi(hash(Vector2i(house.x, house.z)))
		var radius := Vector2(house.w, house.d).length() * 0.5
		if house.model == "izba":
			var edge := pose.translated_local(Vector3(-4.26, 3.33, 2.77)).rotated_local(Vector3.UP, -PI / 2)
			_add("icicles", edge)
			if seed % 4 == 0:
				_add("garland", edge.translated_local(Vector3(0, -0.005, 0.018)))
		if house.model == "stalinka_row":
			var wall := pose.translated_local(Vector3(13.13, 0, 0)).rotated_local(Vector3.UP, PI / 2)
			_add("gas_pipe", wall)
			_add("grille", wall.translated_local(Vector3(1, 1.2, -0.105)))
			_add("ladder", wall.translated_local(Vector3(-4, 0, 0.73)))
		if house.archetype == "dacha_winter" and seed % 3 == 0:
			_stand("rowan", pose.translated_local(Vector3(-radius - 3, 0, 2)), 2.6)
		if house.archetype == "industrial_hangar":
			_stand("lumber", pose.translated_local(Vector3(2, 0, -radius - 3)), 2)
			_stand("cartons", pose.translated_local(Vector3(-radius - 1, 0, 1)), 0.8, 0.02)
		if house.archetype == "khrushchevka_panel":
			_stand("manhole", pose.translated_local(Vector3(-4, 0, radius + 2)), 0.55, -0.008)
			_stand("hydrant", pose.translated_local(Vector3(radius + 1, 0, 3)), 0.5)
			if seed % 3 == 0:
				_stand("park_lamp", pose.translated_local(Vector3(5, 0, radius + 2)), 0.7)
	for garage: Transform3D in _street._props.poses("garage_row"):
		var side := garage.translated_local(Vector3(5.24, 0, 0)).rotated_local(Vector3.UP, PI / 2)
		_add("grille", side.translated_local(Vector3(-1, 2.13, 0)))
		_add("shovel", side.translated_local(Vector3(1.7, 0.14, 0.045)))
		for i in 3:
			_stand(["battery", "jerrycan", "cartons"][i], side.translated_local(Vector3((i - 1) * 1.4, 0, 1.9)), 0.46 if i < 2 else 0.8, 0.015)


func _roads() -> void:
	var row := {"kind": 0, "left": 0}
	var park := _street._world.poi_position("peterhof") * Vector3(1, 0, 1)
	_street._walk(["secondary", "highway"], 12, func(at: Vector3, way: Vector3, half: float) -> void:
		var index := absi(hash(Vector2i(at.x, at.z)))
		var out := Vector3(way.z, 0, -way.x)
		var pose := Transform3D(_street._facing(-out), at + out * (half + 6))
		if _town(at):
			if index % 4 == 0:
				_stand("twin_lamp", pose.rotated_local(Vector3.UP, PI / 2), 2.4)
			elif index % 13 or at.distance_to(park) < 420:
				var luck := RandomNumberGenerator.new()
				luck.seed = index
				if row.left == 0:
					row.kind = (row.kind + luck.randi_range(1, TREES.size() - 1)) % TREES.size()
					row.left = luck.randi_range(2, 3)
				var spread := 0.18 if at.distance_to(park) < 420 else 1.0
				pose.origin += (way * luck.randf_range(-2.2, 2.2) + out * luck.randf_range(-1, 2)) * spread
				var width := luck.randf_range(0.82, 1.16)
				var height := 1.0 + luck.randf_range(-0.2, 0.25) * maxf(0.55, spread)
				pose.basis = Basis(Vector3.UP, luck.randf() * TAU).rotated(out, luck.randf_range(-0.06, 0.06) * spread)
				pose.basis = pose.basis.scaled_local(Vector3(width, height, width))
				if _stand(TREES[row.kind], pose, 3.8 * width):
					row.left -= 1
		elif index % 61 == 0:
			_stand("billboard" if index % 2 else "freight_banner", pose.rotated_local(Vector3.UP, 0.78), 3.7)
		elif index % 87 == 0:
			pose = pose.translated_local(Vector3(0, 0, -2.35))
			if not _stand("bent_rail", pose, 2.2):
				return
			_stand("water_barrier", pose.translated_local(Vector3(0, 0, 3.4)), 1.1)
			for side in [-1, 1]:
				_stand("cone", pose.translated_local(Vector3(side * 2.4, 0, 3.4)), 0.35)
				_stand("delineator", pose.translated_local(Vector3(side * 5, 0, 3.4)), 0.3))


func _town(at: Vector3) -> bool:
	for hub in ["sestroretsk_garage", "kronstadt", "zelenogorsk", "peterhof"]:
		var poi: Dictionary = _street._world.pois[hub]
		if at.distance_squared_to(Vector3(poi.x, 0, poi.z)) < 420 * 420:
			return true
	return false


func _card(model: String) -> QuadMesh:
	var card := QuadMesh.new()
	card.size = Vector2(16, 16)
	card.center_offset = Vector3.UP * 8
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/far_tree.gdshader")
	if model in Forest.KINDS:
		card.size = Vector2(Forest.CARD_M * 0.5, Forest.CARD_M)
		card.center_offset = Vector3.UP * Forest.CARD_M * 0.5
		material.set_shader_parameter("atlas", load("res://assets/textures/nature/far_trees.png"))
		material.set_shader_parameter("kinds", float(Forest.KINDS.size()))
		material.set_shader_parameter("column", float(Forest.KINDS.find(model)))
	else:
		material.set_shader_parameter("atlas", load("res://assets/textures/nature/%s.png" % model))
		material.set_shader_parameter("kinds", 1.0)
	material.set_shader_parameter("near", 0.0)
	card.material = material
	return card


func _draw(model: String, solids: Array[Array]) -> void:
	var folder := "nature" if model in TREES else "small"
	var mesh := PropBatch.shape(folder, model)
	var distant := model in TREES or model in DISTANT
	var far := mesh
	if model in TREES:
		far = _card(model)
	elif distant:
		far = PropBatch.shape(folder, model + "_far")
	for cell: Vector2i in _groups[model]:
		var poses: Array = _groups[model][cell]
		var center: Vector3 = poses[0].origin
		var near := PropBatch.batch(mesh, poses, center, 80)
		near.name = "%s_near_%d" % [model, get_child_count()]
		near.visibility_range_end = 80
		if model in TINY:
			near.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(near)
		if distant:
			var low := PropBatch.batch(far, poses, center, 240, 80)
			low.name = near.name.replace("_near_", "_far_")
			var bounds := mesh.get_aabb().merge(far.get_aabb())
			var chunk := bounds
			for pose: Transform3D in poses:
				chunk = chunk.merge(pose.translated(-center) * bounds)
			near.custom_aabb = chunk
			low.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			low.custom_aabb = near.custom_aabb
			add_child(low)
		for pose: Transform3D in poses:
			if model in POSTS:
				var post := CylinderShape3D.new()
				post.radius = POSTS[model][0] * pose.basis.x.length()
				post.height = minf(mesh.get_aabb().size.y, 4) * pose.basis.y.length()
				pose.basis = pose.basis.orthonormalized()
				var offset: float = POSTS[model][1] if POSTS[model].size() == 2 else 0
				for x in [-offset, offset] if offset else [0]:
					solids.append([post, pose.translated_local(Vector3(x, post.height / 2, 0))])
			elif model in ["lumber", "bent_rail"]:
				var box := BoxShape3D.new()
				box.size = mesh.get_aabb().size
				solids.append([box, pose.translated_local(mesh.get_aabb().get_center())])
