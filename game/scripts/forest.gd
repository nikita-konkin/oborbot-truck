class_name Forest
extends Node3D
## A stand of trees. Near the camera they are the Blender models, farther away
## flat pictures of the same models, so a wall of forest costs little.

const KINDS := ["spruce_a", "spruce_b", "spruce_c", "pine_a", "pine_b", "pine_c", "birch_a", "birch_b"]
const TALL := [11.0, 15.0, 7.0, 16.0, 19.0, 12.0, 11.0, 14.0]
const CARD_M := 20.0
const GROVE_M := 100.0
const NEAR_CHUNK_M := 150.0
const FAR_CHUNK_M := 600.0
const DETAIL_M := 225.0
const SHADOW_M := 135.0
const HORIZON_M := 1500.0

var spots: Array[Vector3] = []
var _near := {}
var _cells := {}
var _lit: Array[MultiMeshInstance3D] = []
var _eye := Vector3(1e9, 1e9, 1e9)


# Pines and spruces keep to their own groves, with a birch here and there.
# Only spruces grow up in the shade of others.
func plant(at: Vector3, size: float, young := false) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(at)
	var patch := Vector2i(floori(at.x / GROVE_M), floori(at.z / GROVE_M))
	var grove := absi(hash(patch / 3)) % 5
	var kind := luck.randi_range(3, 5) if grove < 3 and luck.randf() < 0.8 and not young else luck.randi_range(0, 2)
	if not young and absi(hash(patch)) % 4 == 0 and luck.randf() < 0.4:
		kind = 6 + absi(hash(patch)) / 4 % 2
	var home := Vector2i(floori(at.x / NEAR_CHUNK_M), floori(at.z / NEAR_CHUNK_M))
	var tilt := Basis(Vector3.RIGHT.rotated(Vector3.UP, luck.randf() * TAU), luck.randf_range(0.0, 0.045))
	var pose := Transform3D(tilt * Basis(Vector3.UP, luck.randf() * TAU) * Basis.from_scale(Vector3(size, size * luck.randf_range(0.88, 1.15), size)), at - Vector3.UP * 0.12)
	spots.append(at)
	_near.get_or_add(Vector3i(home.x, home.y, kind), []).append(pose)


func lay() -> void:
	var models := KINDS.map(func(kind: String) -> Mesh: return PropBatch.shape("nature", kind))
	var distant := {}
	_cells.clear()
	_lit.clear()
	_eye = Vector3(1e9, 1e9, 1e9)
	for key: Vector3i in _near:
		var center := Vector3((key.x + 0.5) * NEAR_CHUNK_M, 0.0, (key.y + 0.5) * NEAR_CHUNK_M)
		var stand := PropBatch.batch(models[key.z], _near[key], center, DETAIL_M)
		stand.visibility_range_end = DETAIL_M
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stand.name = "Stand_%d_%d_%d" % [key.x, key.y, key.z]
		add_child(stand)
		var box := stand.multimesh.get_aabb()
		box.position += center
		_cells.get_or_add(Vector2i(key.x, key.y), []).append([stand, box])
		var home := Vector2i(floori(center.x / FAR_CHUNK_M), floori(center.z / FAR_CHUNK_M))
		var trees: Array = distant.get_or_add(home, [])
		var pivot := center + stand.multimesh.get_aabb().get_center()
		for pose: Transform3D in _near[key]:
			trees.append([pose, key.z, pivot - pose.origin])
	var card := _card()
	for home: Vector2i in distant:
		add_child(_backdrop(card, distant[home], Vector3((home.x + 0.5) * FAR_CHUNK_M, 0.0, (home.y + 0.5) * FAR_CHUNK_M)))


func _process(_delta: float) -> void:
	var viewport := get_viewport()
	var camera := viewport.get_camera_3d() if viewport != null else null
	if camera == null:
		return
	var eye := camera.global_position
	if eye.distance_squared_to(_eye) < 64.0:
		return
	_eye = eye
	var next: Array[MultiMeshInstance3D] = []
	var keep := {}
	var base := Vector2i(floori(eye.x / NEAR_CHUNK_M), floori(eye.z / NEAR_CHUNK_M))
	var reach := SHADOW_M * SHADOW_M
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for item: Array in _cells.get(base + Vector2i(dx, dz), []):
				var box: AABB = item[1]
				if eye.clamp(box.position, box.end).distance_squared_to(eye) <= reach:
					var stand: MultiMeshInstance3D = item[0]
					next.append(stand)
					keep[stand] = true
	for stand in _lit:
		if not keep.has(stand):
			stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for stand in next:
		stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_lit = next


func _backdrop(card: Mesh, trees: Array, center: Vector3) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.use_custom_data = true
	copies.mesh = card
	var count := trees.size()
	copies.instance_count = count
	var sheet := PackedFloat32Array()
	sheet.resize(count * 16)
	var offset := 0
	var inv_kinds := 1.0 / float(KINDS.size())
	for tree: Array in trees:
		var pose: Transform3D = tree[0]
		var b := pose.basis
		var at := pose.origin - center
		var shift: Vector3 = tree[2]
		sheet[offset] = b.x.x
		sheet[offset + 1] = b.y.x
		sheet[offset + 2] = b.z.x
		sheet[offset + 3] = at.x
		sheet[offset + 4] = b.x.y
		sheet[offset + 5] = b.y.y
		sheet[offset + 6] = b.z.y
		sheet[offset + 7] = at.y
		sheet[offset + 8] = b.x.z
		sheet[offset + 9] = b.y.z
		sheet[offset + 10] = b.z.z
		sheet[offset + 11] = at.z
		sheet[offset + 12] = float(tree[1]) * inv_kinds
		sheet[offset + 13] = shift.x
		sheet[offset + 14] = shift.y
		sheet[offset + 15] = shift.z
		offset += 16
	copies.buffer = sheet
	var instance := MultiMeshInstance3D.new()
	instance.name = "Backdrop_%d_%d" % [center.x, center.z]
	instance.multimesh = copies
	instance.position = center
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.visibility_range_end = HORIZON_M
	return instance


func _card() -> Mesh:
	var card := QuadMesh.new()
	card.size = Vector2(CARD_M * 0.5, CARD_M)
	card.center_offset = Vector3(0.0, CARD_M * 0.5, 0.0)
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/far_tree.gdshader")
	material.set_shader_parameter("atlas", load("res://assets/textures/nature/far_trees.png"))
	material.set_shader_parameter("kinds", float(KINDS.size()))
	material.set_shader_parameter("near", DETAIL_M)
	card.material = material
	return card
