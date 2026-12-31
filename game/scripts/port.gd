class_name Port
extends Node3D
## Reserves the winter waterfront and pairs each structure with its distant silhouette.

const BEACON := Vector3(-33, 0, 24)
const BRONKA := Vector3(-4920, 0, 5160)
const KOTLIN := Vector3(-3040, 0, 3130)

var _solids: Array[Array] = []
var _meshes := {}


func build(world: WorldBuilder, plot: Plot, lamps: Lanterns) -> void:
	name = "Port"
	for site in [BRONKA, KOTLIN]:
		var quay := Transform3D(Basis(Vector3.UP, PI if site == BRONKA else PI / 2), site)
		var count := 3 if site == BRONKA else 2
		for i in range(-count, count + 1):
			var pose := quay.translated_local(Vector3(i * 24, 0, 0))
			_place(plot, "pier", pose, 16)
			_box(pose, Vector3(0, 0.65, 0), Vector3(24, 2.3, 20))
		var deck := quay.translated_local(Vector3.UP * 1.8)
		_crane(plot, lamps, deck.translated_local(Vector3(-24, 0, 0)), false)
		if site == BRONKA:
			_crane(plot, lamps, deck.translated_local(Vector3(48, 0, 0)), true)
		_yard(plot, deck, lamps)
		_ramp(plot, quay.translated_local(Vector3(0, 0, -17)))
		_bank(quay, 24 * count + 12)
	var cape := world.poi_position("crystal_island")
	var tower := Transform3D(Basis.IDENTITY, world.above_ground(cape + BEACON, 0))
	_place(plot, "lighthouse", tower, 3.6)
	var base := CylinderShape3D.new()
	base.radius = 3.2
	base.height = 18
	_solids.append([base, tower.translated_local(Vector3.UP * 9)])
	for island in [Vector3(-5491, 0, 2238), Vector3(-2810, 0, 2730)]:
		var fort := Transform3D(Basis.IDENTITY, island)
		_place(plot, "sea_fort", fort, 24)
		var wall := CylinderShape3D.new()
		wall.radius = 23.5
		wall.height = 11
		_solids.append([wall, fort.translated_local(Vector3.UP * 5)])
	var church := Transform3D(Basis.IDENTITY, world.above_ground(Vector3(-3350, 0, 3130), 0))
	_place(plot, "naval_cathedral", church, 39)
	_box(church, Vector3(0, 9, 0), Vector3(51, 24, 52))
	_box(church, Vector3(0, 0, 28), Vector3(17, 4, 4))
	world._build_solids(self, _solids)


func _place(plot: Plot, model: String, pose: Transform3D, radius: float) -> void:
	plot.take(pose.origin.x, pose.origin.z, radius)
	var index := get_child_count()
	for far in [false, true]:
		var key := model + ("_far" if far else "")
		if not _meshes.has(key):
			_meshes[key] = PropBatch.shape("port", key)
		var copy := MeshInstance3D.new()
		copy.name = model + ("_far_" if far else "_near_") + str(index)
		copy.transform = pose
		copy.mesh = _meshes[key]
		copy.custom_aabb = _meshes[model].get_aabb()
		copy.visibility_range_begin = 240.0 if far else 0.0
		copy.visibility_range_end = 4500.0 if far else 240.0
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		copy.set_meta("radius", radius)
		add_child(copy)


func _box(pose: Transform3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append([shape, pose.translated_local(center)])


func _crane(plot: Plot, lamps: Lanterns, pose: Transform3D, gantry: bool) -> void:
	_place(plot, "container_crane" if gantry else "portal_crane", pose, 10)
	lamps.heads.append(pose * (Vector3(3.2, 20.6, 12) if gantry else Vector3(2, 12.6, 4)))
	for x in [-5, 5]:
		for z in [-6, 6]:
			_box(pose, Vector3(x, 0.6, z), Vector3(1.86, 1.2, 3.7))
			var tip := Vector3(x, 24, z * 0.75) if gantry else Vector3(x * 0.4, 10, z / 3.0)
			var foot := Vector3(x, 1, z)
			var leg := Transform3D(Basis(Quaternion(Vector3.UP, foot.direction_to(tip))), foot.lerp(tip, 0.5))
			_box(pose * leg, Vector3.ZERO, Vector3(1.9, foot.distance_to(tip), 1.9))


func _yard(plot: Plot, deck: Transform3D, lamps: Lanterns) -> void:
	var batch := PropBatch.new()
	for x in [-41, 20]:
		var pole := deck.translated_local(Vector3(x + 8, 0, -6))
		batch.add("lamp_pole", pole)
		lamps.heads.append(pole * Scenery.LAMP_HEAD)
		_box(pole, Vector3.UP * 3.8, Vector3(0.35, 7.6, 0.35))
		for z in [-6, -2, 2, 6]:
			var stack := deck.translated_local(Vector3(x, 0, z))
			for level in (2 if z < 0 else 1):
				var pose := stack.translated_local(Vector3.UP * 2.59 * level)
				_place(plot, "container_40", pose, 6.4)
				_box(pose, Vector3.UP * 1.295, Vector3(12.19, 2.59, 2.44))
			if z > 0:
				for side in [-1, 1]:
					batch.add("container_20", stack.translated_local(Vector3(3.1 * side, 2.59, 0)))
	_solids.append_array(batch.lay(self))


func _bank(quay: Transform3D, span: int) -> void:
	var snow := SurfaceTool.new()
	snow.begin(Mesh.PRIMITIVE_TRIANGLES)
	snow.set_material(Surfaces.pack())
	for side in [-1, 1]:
		var start := -span if side < 0 else 4
		var end := -4 if side < 0 else span
		for x in range(start, end):
			for row in 6:
				for corner in [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(1, 0)]:
					snow.add_vertex(_drift(x + corner.x, row + corner.y, span))
	snow.index()
	snow.generate_normals()
	var bank := MeshInstance3D.new()
	bank.name = "Bank_%d" % span
	bank.mesh = snow.commit()
	bank.transform = quay
	bank.visibility_range_end = 550
	add_child(bank)


func _drift(x: int, row: int, span: int) -> Vector3:
	var edge := smoothstep(4, 8, absi(x)) * smoothstep(0, 6, span - absi(x))
	var height := 1.37 + 0.26 * sin(x * 0.42) + 0.17 * cos(x * 1.26)
	var width := 4.8 + 1.2 * sin(x * 0.29) + 0.44 * cos(x * 1.13)
	var t := row / 6.0
	var ridge := 0.09 * sin(x * 2.4 + row) * sin(t * PI)
	return Vector3(x, edge * (height * pow(1.0 - t, 1.5) + ridge) - 0.35 * (1.0 - edge + t * t), -9.8 - width * t)


func _ramp(plot: Plot, pose: Transform3D) -> void:
	_place(plot, "loading_ramp", pose, 8.2)
	var wedge := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x in [-4, 4]:
		points.append(Vector3(x, -0.55, -7))
		points.append(Vector3(x, -0.55, 7))
		points.append(Vector3(x, 1.82, 7))
		points.append(Vector3(x, 0.02, -7))
	wedge.points = points
	_solids.append([wedge, pose])
