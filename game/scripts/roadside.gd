class_name Roadside
extends Node3D
## Highway pull-ins and roadside instruments share the scenery's reserved land.

const LOTS := [
	Vector2(155.17, 308.72), Vector2(410.61, -1709.34), Vector2(-5742.21, -3241.10),
	Vector2(4137.35, 1123.46), Vector2(-6696.256, 6028.581), Vector2(3040.60, 3405.33),
	Vector2(514.05, 7889.22), Vector2(1880.15, -3184.99), Vector2(4337.77, 8401.12),
]

var _solids: Array[Array] = []
var _meshes := {}
var _tracks: Texture2D
const CameraPost := preload("res://scripts/road_camera.gd")
var _cameras: Array[CameraPost] = []


func watch(delta: float, target: Vector3) -> bool:
	for camera in _cameras:
		if camera.global_position.distance_squared_to(target) < 115.0 * 115.0:
			if camera.track(delta, camera.to_local(target)):
				return true
	return false


static func entrances(world: WorldBuilder) -> PackedVector2Array:
	var ways := PackedVector2Array()
	for lot: Vector2 in LOTS:
		var road: Vector2 = world.road_clearance_info(lot.x, lot.y).nearest
		var along := lot.direction_to(road).orthogonal() * 7.0
		for side: float in [-1.0, 1.0]:
			ways.append(lot + along * side)
			ways.append(road + along * side)
	return ways


func build(scene: Scenery, world: WorldBuilder, plot: Plot, lamps: Lanterns) -> void:
	var ways := entrances(world)
	for i in range(0, ways.size(), 4):
		var face := ways[i].direction_to(ways[i + 1])
		var turn := Basis(Vector3.UP, atan2(face.x, face.y))
		var left := Vector3(ways[i].x, 0, ways[i].y)
		var right := Vector3(ways[i + 2].x, 0, ways[i + 2].y)
		if not _vacant(plot, left, turn.z) or not _vacant(plot, right, turn.z):
			continue
		for at: Vector3 in [left, right]:
			plot.take(at.x, at.z, 9.0)
			var yard: Vector3 = at + turn.z * 10.0
			plot.take(yard.x, yard.z, 9.0)
			var pose := Transform3D(turn, world.above_ground(at, 0.0))
			if at == left:
				_place("cafe", pose)
				_box(pose, Vector3(0, 1.8, 0), Vector3(10, 4, 8))
				_box(pose, Vector3(0, 0.18, 5.2), Vector3(4, 0.54, 2.4))
				lamps.heads.append(pose * Vector3(0, 2.65, 5.5))
			else:
				_place("tyres", pose)
				_box(pose, Vector3(0, 2.2, -2.0), Vector3(10, 4.8, 4))
				_box(pose, Vector3(0, 3.65, 2.0), Vector3(4.4, 2, 4))
				for side: float in [-1.0, 1.0]:
					lamps.heads.append(pose * Vector3(side * 3.54, 3.29, 5))
					_box(pose, Vector3(side * 3.6, 2.2, 2.0), Vector3(2.8, 4.8, 4))
					_box(pose, Vector3(side * 3.5, 0.6, 4.65), Vector3(2.2, 1.3, 1.2))
				lamps.heads.append(pose * Vector3(0, 2.6, 4.1))
				lamps.heads.append(pose * Vector3(0, 2.5, -3.4))
			_yard(pose)
	_signals(scene, world, plot)
	scene._walk(["highway"], 1250.0, func(at: Vector3, way: Vector3, half: float) -> void:
		_pole(scene, world, plot, "camera", at, -way, half))
	world._build_solids(self, _solids)


func _vacant(plot: Plot, at: Vector3, front: Vector3) -> bool:
	var yard := at + front * 10.0
	return plot.vacant(at.x, at.z, 9.0) and plot.vacant(yard.x, yard.z, 9.0)


## Averaging four times the bearing aligns all four arms of a skewed crossing.
func _signals(scene: Scenery, world: WorldBuilder, plot: Plot) -> void:
	var crossings := {}
	var approaches := []
	for joint: Dictionary in world._junctions:
		if joint.kind == "highway":
			crossings[Vector2(joint.x, joint.z)] = Vector2.ZERO
	for road: Dictionary in world.get_map_roads():
		if road.kind not in ["highway", "secondary"] or road.pts.size() < 2:
			continue
		for end in [0, -1]:
			var point: Array = road.pts[end]
			var junction := Vector2(point[0], point[2])
			if not crossings.has(junction):
				continue
			var start := Vector3(point[0], 0, point[2])
			var next: Array = road.pts[1 if end == 0 else -2]
			var way := start.direction_to(Vector3(next[0], 0, next[2]))
			crossings[junction] += Vector2.from_angle(4.0 * atan2(way.z, way.x))
			approaches.append({"junction": junction, "way": way, "kind": road.kind, "at": start + way * 15.0})
	for arm: Dictionary in approaches:
		var axes: Vector2 = crossings[arm.junction]
		var axis := Vector2.from_angle(axes.angle() * 0.25)
		var offset := (hash(arm.junction) % 900) * 0.01
		if absf(axis.dot(Vector2(arm.way.x, arm.way.z))) < cos(PI / 4):
			offset += 9.0
		var model := "mast" if arm.kind == "highway" else "signal"
		_pole(scene, world, plot, model, arm.at, arm.way, world._road_half_width(arm.kind), offset)


func _pole(scene: Scenery, world: WorldBuilder, plot: Plot, model: String, lane: Vector3, face: Vector3, half: float, offset := 0.0) -> void:
	var turn := scene._facing(face)
	var at := lane + turn.x * (half + 3.6)
	var edge: float = world.road_clearance_info(at.x, at.z).edge_dist
	if edge < 2.5 or edge > 4.5 or not scene._open(at.x, at.z, 1.6, 1.0):
		return
	at.y = world.sample_height(at.x, at.z)
	if at.y < 0.5:
		return
	plot.take(at.x, at.z, 1.6)
	var pose := Transform3D(turn, at)
	_place(model, pose, offset)
	_box(pose, Vector3.UP * 1.95, Vector3(0.35, 4, 0.35))


func _yard(pose: Transform3D) -> void:
	if not _tracks:
		_tracks = _treads()
	var patch := Decal.new()
	patch.transform = pose.translated_local(Vector3(0, 0, 11.6))
	patch.size = Vector3(17, 1, 17)
	patch.texture_albedo = _tracks
	patch.modulate = Color(0.82, 0.79, 0.72, 0.72)
	patch.distance_fade_enabled = true
	patch.distance_fade_begin = 95.0
	add_child(patch)


func _treads() -> Texture2D:
	var road := preload("res://assets/textures/road_asphalt_snow.png")
	if DisplayServer.get_name() == "headless":
		return road
	var image := road.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	image.resize(256, 256)
	var noise := FastNoiseLite.new()
	noise.frequency = 0.08
	for y in 256:
		for x in 256:
			var edge := maxf(absf(x - 127.5), absf(y - 127.5))
			var tone := image.get_pixel(x, y)
			var rut := absf(absf(x - 128.0 + pow(y / 256.0, 3) * 55.0) - 14.0)
			tone *= lerpf(0.52, 1.0, smoothstep(2.0, 5.0, rut))
			tone.a = smoothstep(127.0, 92.0, edge + noise.get_noise_2d(x, y) * 12.0)
			image.set_pixel(x, y, tone)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _place(model: String, pose: Transform3D, offset := 0.0) -> void:
	var index := get_child_count()
	for far in [false, true]:
		var key := model + ("_far" if far else "")
		if not _meshes.has(key):
			_meshes[key] = PropBatch.shape("roadside", key)
		var copy := CameraPost.new() if model == "camera" and not far else MeshInstance3D.new()
		copy.name = model + ("_far_" if far else "_near_") + str(index)
		copy.transform = pose
		if copy is CameraPost:
			copy.mount(_meshes[key])
			_cameras.append(copy)
		else:
			copy.mesh = _meshes[key]
		if model in ["mast", "signal"]:
			copy.set_instance_shader_parameter("offset", offset)
		copy.custom_aabb = _meshes[model].get_aabb()
		copy.visibility_range_begin = 110.0 if far else 0.0
		copy.visibility_range_end = 550.0 if far else 110.0
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(copy)


func _box(pose: Transform3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	_solids.append([shape, pose.translated_local(center)])
