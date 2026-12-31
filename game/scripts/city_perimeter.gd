class_name CityPerimeter
extends Node3D
## Concrete wall around the closed Megalopolis.
##
## Slabs follow the ground and the ice without gaps. Every road that crosses the
## line ends at a shut checkpoint, watchtowers with searchlights stand between.

const PANEL := 5.0
const WALL_TOP := 3.3
const CHUNK := 100.0
const NEAR := 190.0
const MODELS := "res://assets/models/perimeter/%s.glb"
const GATE_HALF := 8.0
const TOWER_STEP := 90
const BEACON_STEP := 5
const SIGN := "САНКТ-ПЕТЕРБУРГ\nВЪЕЗД ПО ПРОПУСКАМ"

var gates: Array[Vector3] = []
var _world: WorldBuilder


func build(world: WorldBuilder) -> void:
	_world = world
	gates = world.city.gates(world.get_map_roads())
	var solid := BoxShape3D.new()
	solid.size = Vector3(PANEL + 0.4, 9.0, 1.2)
	var solids: Array[Array] = []
	var slabs := {}
	var beacons := {}
	var index := 0
	for side in range(1, world.city.LINE.size()):
		var from: Vector2 = world.city.LINE[side - 1]
		var to: Vector2 = world.city.LINE[side]
		var count := ceili(from.distance_to(to) / PANEL)
		for i in count:
			var pose := _pose(from.lerp(to, float(i) / count), from.lerp(to, float(i + 1) / count))
			var chunk := Vector2i(floori(pose.origin.x / CHUNK), floori(pose.origin.z / CHUNK))
			solids.append([solid, pose.translated_local(Vector3.UP * 3.0)])
			index += 1
			if gates.any(func(gate: Vector3) -> bool: return Vector2(gate.x - pose.origin.x, gate.z - pose.origin.z).length() < GATE_HALF):
				continue
			slabs.get_or_add(chunk, []).append(pose)
			if index % BEACON_STEP == 0:
				beacons.get_or_add(chunk, []).append(pose.translated_local(Vector3.UP * WALL_TOP))
			if index % TOWER_STEP == 0:
				_tower(pose)
	world._build_solids(self, solids)
	_batch("Slabs", slabs, "wall_panel", 2400.0)
	_batch("Beacons", beacons, "wall_beacon", 2600.0)
	for chunk: Vector2i in beacons:
		for pose: Transform3D in beacons[chunk]:
			_world.capital.ember(self, pose * Vector3(0, 0.5, 0))
	for gate in gates:
		_checkpoint(gate)


func gate_near(pos: Vector3) -> Vector3:
	var gate := gates[0]
	for other in gates:
		if other.distance_squared_to(pos) < gate.distance_squared_to(pos):
			gate = other
	return gate


func exit(pos: Vector3) -> Transform3D:
	var gate := gate_near(pos)
	var away := _world.city.outward(gate)
	var road := _world.free_spot(_world.nearest_road_point(gate + away * 40.0))
	return Transform3D(Basis.looking_at(away), Vector3(road.x, _world.sample_height(road.x, road.z) + 0.4, road.z))


func _pose(a: Vector2, b: Vector2) -> Transform3D:
	var from := Vector3(a.x, maxf(_world.sample_height(a.x, a.y), WorldBuilder.ICE_LEVEL), a.y)
	var to := Vector3(b.x, maxf(_world.sample_height(b.x, b.y), WorldBuilder.ICE_LEVEL), b.y)
	var along := from.direction_to(to)
	var face := along.cross(Vector3.UP).normalized()
	return Transform3D(Basis(along, face.cross(along).normalized(), face), (from + to) * 0.5)


func _checkpoint(gate: Vector3) -> void:
	var away := _world.city.outward(gate)
	var root := Node3D.new()
	root.name = "CityGate"
	root.transform = Transform3D(Basis.looking_at(-away), Vector3(gate.x, _world.sample_height(gate.x, gate.z), gate.z))
	add_child(root)
	for side: float in [-1.0, 1.0]:
		_world._place_box(root, Vector3(side * 4.2, 0.6, 3.2 + side), Vector3(5.6, 1.6, 1.1), Color(0.52, 0.54, 0.58), true)
		root.get_child(-2).mesh.material = Surfaces.cladding("concrete", Color(2.3, 2.4, 2.6))
		_model(root, "barrier_arm", Transform3D(Basis(Vector3.UP, 0.0 if side > 0 else PI), Vector3(side * 5.75, 0, 5.6)))
	_world._place_box(root, Vector3(0.0, 1.5, 0.0), Vector3(16.6, 4.6, 0.3), Color(0.24, 0.27, 0.31), false)
	root.get_child(-1).mesh.material = Surfaces.cladding("rust", Color(0.58, 0.7, 0.84))
	var portal := _model(root, "city_gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.1)))
	for part: MeshInstance3D in portal.get_node("Near").find_children("*", "MeshInstance3D", true, false):
		part.create_trimesh_collision()
	_model(root, "radar_booth", Transform3D(Basis(Vector3.UP, 0.4), Vector3(-12.2, 0, 4.6)))
	_plate(portal, SIGN, Vector3(0, 7.08, 0.8), 0.0088, Vector2(7, 2))
	_plate(root, "ПРОЕЗД ЗАКРЫТ", Vector3(0, 2.9, 0.18), 0.008, Vector2(16.6, 1.6))
	var post := gate + away * 34.0 + away.cross(Vector3.UP) * 8.5
	post.y = _world.sample_height(post.x, post.z)
	var notice := _model(self, "pass_sign", Transform3D(root.basis, post))
	_plate(notice, SIGN, Vector3(0, 1.93, 0.055), 0.0033, Vector2(2.6, 1.1))
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.82, 0.52)
	lamp.omni_range = 30.0
	lamp.light_energy = 4.0
	lamp.position = Vector3(0.0, 7.5, 8.0)
	root.add_child(lamp)


func _plate(board: Node3D, title: String, at: Vector3, size: float, backing: Vector2) -> void:
	var plate := Label3D.new()
	plate.text = title
	plate.font_size = 64
	plate.outline_size = 0
	plate.pixel_size = size
	plate.position = at
	plate.visibility_range_end = 420
	plate.double_sided = false
	board.add_child(plate)
	preload("res://scripts/sign_label_fit.gd").fit(plate, backing, Vector2(0.15, 0.12), size)


func _tower(pose: Transform3D) -> void:
	var out := _world.city.outward(pose.origin)
	var at := pose.origin - out * 4.0
	at.y = maxf(_world.sample_height(at.x, at.z), WorldBuilder.ICE_LEVEL)
	var root := _model(self, "guard_tower", Transform3D(Basis.looking_at(-out), at))
	root.name = "Watchtower"
	var aim := (out * 0.54 + pose.basis.x + Vector3.DOWN * 0.69).normalized()
	for part: Node3D in root.find_children("Searchlight", "MeshInstance3D", true, false):
		part.global_basis = Basis.looking_at(-aim)
	_world.capital.searchlight(root, Vector3(1.42, 12.66, 1.42), root.basis.inverse() * aim)
	var post := pose.origin + out * 7.0 + pose.basis.x * 9.0
	post.y = maxf(_world.sample_height(post.x, post.z), WorldBuilder.ICE_LEVEL)
	_model(self, "rusty_sign", Transform3D(root.basis, post))


func _model(parent: Node3D, model: String, pose: Transform3D) -> Node3D:
	var root := Node3D.new()
	root.name = model
	root.transform = pose
	parent.add_child(root, true)
	for far in [false, true]:
		var copy: Node3D = load(MODELS % (model + ("_far" if far else ""))).instantiate()
		copy.name = "Far" if far else "Near"
		TransportModel.finish(copy, 0, far)
		for part: MeshInstance3D in copy.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_begin = NEAR if far else 0.0
			part.visibility_range_end = 2600.0 if far else NEAR
			for i in part.mesh.get_surface_count():
				if part.mesh.surface_get_material(i).resource_name == "ice":
					part.set_surface_override_material(i, Surfaces.named("frost"))
		root.add_child(copy)
	return root


func _batch(label: String, chunks: Dictionary, model: String, reach: float) -> void:
	for far in [false, true]:
		var mesh := PropBatch.shape("perimeter", model + ("_far" if far else ""))
		for chunk: Vector2i in chunks:
			var center := Vector3((chunk.x + 0.5) * CHUNK, 0, (chunk.y + 0.5) * CHUNK)
			var node := PropBatch.batch(mesh, chunks[chunk], center, 0.0, NEAR if far else 0.0)
			node.name = "%s_%s_%d_%d" % [label, "far" if far else "near", chunk.x, chunk.y]
			node.visibility_range_end = reach if far else NEAR
			if far:
				node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
