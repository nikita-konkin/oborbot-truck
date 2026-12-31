class_name PropBatch
extends RefCounted
## Collects copies of the Blender props and draws each kind in batches by
## neighbourhood. Solid kinds also get one box collider per copy.
##
## MODELS holds the folder, the distance at which the prop vanishes, and
## whether a truck can hit it.

const CHUNK_M := 200.0
const FLAT := ["dry_grass", "reeds", "stump", "rock_a", "mailbox", "trash_bin", "oil_drum", "snow_heap"]
const MODELS := {
	"bread_kiosk": ["post", 240.0, true], "post_kiosk": ["post", 240.0, true], "rover_dock": ["post", 180.0, true],
	"bush_a": ["nature", 170.0, false], "bush_b": ["nature", 170.0, false], "bush_c": ["nature", 170.0, false],
	"stump": ["nature", 130.0, false], "log_fallen": ["nature", 160.0, false],
	"rock_a": ["nature", 130.0, false], "rock_b": ["nature", 220.0, true], "rock_c": ["nature", 320.0, true],
	"reeds": ["nature", 160.0, false], "dry_grass": ["nature", 90.0, false],
	"guardrail": ["props", 420.0, true], "concrete_barrier": ["props", 300.0, true],
	"power_pole": ["props", 520.0, true], "power_pole_braced": ["props", 520.0, true],
	"lamp_pole": ["props", 520.0, false],
	"bus_stop": ["props", 450.0, true], "fence_wood": ["props", 240.0, true], "fence_concrete": ["props", 380.0, true],
	"fence_mesh": ["props", 260.0, true], "garage_row": ["props", 600.0, true],
	"bench": ["props", 130.0, false], "trash_bin": ["props", 110.0, false], "dumpster": ["props", 200.0, true],
	"mailbox": ["props", 90.0, false], "notice_board": ["props", 140.0, false], "electric_cabinet": ["props", 180.0, true],
	"phone_booth": ["props", 220.0, true], "oil_drum": ["props", 130.0, false], "drum_group": ["props", 170.0, true],
	"pallet_stack": ["props", 170.0, true], "crate_stack": ["props", 170.0, true], "tyre_stack": ["props", 170.0, true],
	"cable_reel": ["props", 190.0, true], "gas_cylinders": ["props", 130.0, true], "scrap_heap": ["props", 200.0, true],
	"firewood_stack": ["props", 170.0, true], "container_20": ["props", 520.0, true], "water_tower": ["props", 1400.0, true],
	"heat_pipe": ["props", 420.0, true], "snow_heap": ["props", 300.0, false], "snowman": ["props", 150.0, false],
	"moon_house": ["props", 420.0, true],
	"ice_hummock": ["props", 420.0, false],
}

var _poses := {}
static var _shapes := {}


func add(model: String, pose: Transform3D) -> void:
	var home := Vector2i(floori(pose.origin.x / CHUNK_M), floori(pose.origin.z / CHUNK_M))
	_poses.get_or_add(model, {}).get_or_add(home, []).append(pose)


func poses(model: String) -> Array[Transform3D]:
	var found: Array[Transform3D] = []
	for group: Array in _poses.get(model, {}).values():
		found.append_array(group)
	return found


func spots() -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for model: String in _poses:
		for poses: Array in _poses[model].values():
			for pose: Transform3D in poses:
				found.append({"model": model, "at": pose.origin})
	return found


func lay(parent: Node3D) -> Array[Array]:
	var solids: Array[Array] = []
	for model: String in _poses:
		var mesh := shape(MODELS[model][0], model)
		if model == "fence_concrete":
			_barbs(parent, _poses[model])
		var bounds := mesh.get_aabb()
		var box := BoxShape3D.new()
		box.size = bounds.size
		for home: Vector2i in _poses[model]:
			var poses: Array = _poses[model][home]
			var group := batch(mesh, poses, Vector3((home.x + 0.5) * CHUNK_M, 0.0, (home.y + 0.5) * CHUNK_M), MODELS[model][1])
			if model in FLAT:
				group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(group)
			if MODELS[model][2]:
				for pose: Transform3D in poses:
					solids.append([box, pose * Transform3D(Basis.IDENTITY, bounds.get_center())])
	return solids


func _barbs(parent: Node3D, fences: Dictionary) -> void:
	for far in [false, true]:
		var mesh := shape("works", "barbs_far" if far else "barbs")
		for home: Vector2i in fences:
			var center := Vector3((home.x + 0.5) * CHUNK_M, 0, (home.y + 0.5) * CHUNK_M)
			var tops := batch(mesh, fences[home], center, 380 if far else 45, 145 if far else 0)
			tops.name = ("barbs_far_" if far else "barbs_near_") + str(home)
			tops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(tops)


static func batch(mesh: Mesh, poses: Array, center: Vector3, seen: float, near := 0.0) -> MultiMeshInstance3D:
	var copies := MultiMesh.new()
	copies.transform_format = MultiMesh.TRANSFORM_3D
	copies.mesh = mesh
	var count := poses.size()
	copies.instance_count = count
	var sheet := PackedFloat32Array()
	sheet.resize(count * 12)
	var offset := 0
	for pose: Transform3D in poses:
		var b := pose.basis
		var at := pose.origin - center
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
		offset += 12
	copies.buffer = sheet
	var instance := MultiMeshInstance3D.new()
	instance.multimesh = copies
	instance.position = center
	instance.visibility_range_begin = near
	instance.visibility_range_end = seen + CHUNK_M * 0.5
	return instance


# One copy as the renderer stores it. Whole sheets of rows go to the card at
# once, because setting copies one by one waits for the card in every batch.
static func row(pose: Transform3D, center: Vector3) -> PackedFloat32Array:
	var b := pose.basis
	var at := pose.origin - center
	return PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z])


# Blender names the materials, the game supplies the photographs. The mesh is
# shared, so on the next call its photographs have no names and stay.
static func shape(folder: String, model: String) -> Mesh:
	var key := folder + "/" + model
	if _shapes.has(key):
		return _shapes[key]
	var scene: Node = load("res://assets/models/%s/%s.glb" % [folder, model]).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	scene.free()
	for index in mesh.get_surface_count():
		var title := mesh.surface_get_material(index).resource_name
		if model.begins_with("factory") and title.get_slice(".", 0) in ["glass", "dark"]:
			var room := ShaderMaterial.new()
			room.shader = preload("res://scripts/factory.gdshader")
			room.set_shader_parameter("glazed", title.get_slice(".", 0) == "glass")
			room.set_shader_parameter("masonry", Surfaces.photo("concrete", "albedo"))
			mesh.surface_set_material(index, room)
			continue
		if model.begins_with("stalinka_") and title.get_slice(".", 0) == "plaster":
			title = "ochre"
		if not title.is_empty():
			mesh.surface_set_material(index, Surfaces.named(title))
	_shapes[key] = mesh
	return mesh


static func cull_ranges(root: Node, factor := 320.0, low := 110.0, high := 2600.0) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var item: Node = stack.pop_back()
		if item is MeshInstance3D:
			var part := item as MeshInstance3D
			if part.mesh != null and part.visibility_range_end == 0.0:
				var span := part.mesh.get_aabb().size * part.scale.abs()
				part.visibility_range_end = clampf(span.length() * factor, low, high)
		elif item is OmniLight3D or item is SpotLight3D:
			var lamp := item as Light3D
			if not lamp.distance_fade_enabled:
				var reach := (lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range
				lamp.distance_fade_enabled = true
				lamp.distance_fade_begin = maxf(reach * 4.5, 160.0)
				lamp.distance_fade_length = 45.0
		for child in item.get_children():
			stack.append(child)


static func merge_mesh(root: Node3D, skip: Array[String] = [], by_name := false, only_high := 0) -> ArrayMesh:
	var inv := root.global_transform.affine_inverse() if root.is_inside_tree() else Transform3D.IDENTITY
	var buckets := {}
	var order: Array = []
	var stack: Array = [[root, Transform3D.IDENTITY]]
	var parts: Array = []
	while not stack.is_empty():
		var pair: Array = stack.pop_back()
		var node: Node = pair[0]
		var xf: Transform3D = pair[1]
		if node != root and node.name in skip:
			continue
		var cur_xf := xf
		if node != root and node is Node3D:
			cur_xf = inv * (node as Node3D).global_transform if root.is_inside_tree() else xf * (node as Node3D).transform
		if node is MeshInstance3D:
			var part := node as MeshInstance3D
			if part.mesh != null:
				if only_high != 0:
					var box := cur_xf * part.mesh.get_aabb()
					var high := box.position.y > 4.0 and absf(box.get_center().z) < 5.0 and absf(box.get_center().x) < 8.0
					if (only_high > 0) != high:
						for child in node.get_children():
							stack.append([child, cur_xf])
						continue
				parts.append([part, cur_xf])
		for child in node.get_children():
			stack.append([child, cur_xf])
	if parts.size() == 1 and parts[0][1].is_equal_approx(Transform3D.IDENTITY) and parts[0][0].mesh is ArrayMesh:
		return parts[0][0].mesh as ArrayMesh
	for entry: Array in parts:
		var part: MeshInstance3D = entry[0]
		var cur_xf: Transform3D = entry[1]
		var is_id := cur_xf.is_equal_approx(Transform3D.IDENTITY)
		var norm_basis := cur_xf.basis.inverse().transposed()
		var norm_xf := Transform3D(norm_basis, Vector3.ZERO)
		var uni_scale := is_equal_approx(norm_basis.x.length_squared(), 1.0) and is_equal_approx(norm_basis.y.length_squared(), 1.0) and is_equal_approx(norm_basis.z.length_squared(), 1.0)
		var flip := cur_xf.basis.determinant() < 0.0
		for s in part.mesh.get_surface_count():
			var mat: Material = part.get_active_material(s)
			var arr := part.mesh.surface_get_arrays(s)
			var src_v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			if src_v.is_empty():
				continue
			var src_n = arr[Mesh.ARRAY_NORMAL]
			var src_t = arr[Mesh.ARRAY_TANGENT]
			var src_c = arr[Mesh.ARRAY_COLOR]
			var src_u = arr[Mesh.ARRAY_TEX_UV]
			var src_u2 = arr[Mesh.ARRAY_TEX_UV2]
			var src_i = arr[Mesh.ARRAY_INDEX]
			var fmt := (1 if src_n != null else 0) | (2 if src_t != null else 0) | (4 if src_c != null else 0) | (8 if src_u != null else 0) | (16 if src_u2 != null else 0)
			var key: Variant = [mat.resource_name if (by_name and mat != null) else mat, fmt]
			if not buckets.has(key):
				buckets[key] = {
					"mat": mat, "fmt": fmt,
					"v": PackedVector3Array(), "n": PackedVector3Array(), "t": PackedFloat32Array(),
					"c": PackedColorArray(), "u": PackedVector2Array(), "u2": PackedVector2Array(),
					"i": PackedInt32Array(),
				}
				order.append(key)
			var b: Dictionary = buckets[key]
			var bv: PackedVector3Array = b.v
			var bn: PackedVector3Array = b.n
			var bt: PackedFloat32Array = b.t
			var bc: PackedColorArray = b.c
			var bu: PackedVector2Array = b.u
			var bu2: PackedVector2Array = b.u2
			var bi: PackedInt32Array = b.i
			var base := bv.size()
			var count := src_v.size()
			if is_id:
				bv.append_array(src_v)
				if src_n != null:
					bn.append_array(src_n)
				if src_t != null:
					bt.append_array(src_t)
			else:
				bv.append_array(cur_xf * src_v)
				if src_n != null:
					var rot_n: PackedVector3Array = norm_xf * (src_n as PackedVector3Array)
					if not uni_scale:
						for k in count:
							rot_n[k] = rot_n[k].normalized()
					bn.append_array(rot_n)
				if src_t != null:
					if is_equal_approx(cur_xf.basis.x.x, 1.0) and is_equal_approx(cur_xf.basis.y.y, 1.0) and is_equal_approx(cur_xf.basis.z.z, 1.0) and uni_scale:
						bt.append_array(src_t)
					else:
						var tbase := base * 4
						bt.resize(tbase + count * 4)
						for k in count:
							var tk := k * 4
							var tv := (norm_basis * Vector3(src_t[tk], src_t[tk + 1], src_t[tk + 2])).normalized()
							bt[tbase + tk] = tv.x
							bt[tbase + tk + 1] = tv.y
							bt[tbase + tk + 2] = tv.z
							bt[tbase + tk + 3] = src_t[tk + 3]
			if src_c != null:
				bc.append_array(src_c)
			if src_u != null:
				bu.append_array(src_u)
			if src_u2 != null:
				bu2.append_array(src_u2)
			var ibase := bi.size()
			if src_i != null and src_i.size() > 0:
				var icnt: int = src_i.size()
				bi.resize(ibase + icnt)
				if flip:
					for k in range(0, icnt, 3):
						bi[ibase + k] = base + src_i[k]
						bi[ibase + k + 1] = base + src_i[k + 2]
						bi[ibase + k + 2] = base + src_i[k + 1]
				else:
					for k in icnt:
						bi[ibase + k] = base + src_i[k]
			else:
				bi.resize(ibase + count)
				if flip:
					for k in range(0, count, 3):
						bi[ibase + k] = base + k
						bi[ibase + k + 1] = base + k + 2
						bi[ibase + k + 2] = base + k + 1
				else:
					for k in count:
						bi[ibase + k] = base + k
			b.v = bv
			b.n = bn
			b.t = bt
			b.c = bc
			b.u = bu
			b.u2 = bu2
			b.i = bi
	var combined := ArrayMesh.new()
	for key in order:
		var b: Dictionary = buckets[key]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = b.v
		if int(b.fmt) & 1:
			arrays[Mesh.ARRAY_NORMAL] = b.n
		if int(b.fmt) & 2:
			arrays[Mesh.ARRAY_TANGENT] = b.t
		if int(b.fmt) & 4:
			arrays[Mesh.ARRAY_COLOR] = b.c
		if int(b.fmt) & 8:
			arrays[Mesh.ARRAY_TEX_UV] = b.u
		if int(b.fmt) & 16:
			arrays[Mesh.ARRAY_TEX_UV2] = b.u2
		arrays[Mesh.ARRAY_INDEX] = b.i
		combined.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		if b.mat != null:
			combined.surface_set_material(combined.get_surface_count() - 1, b.mat)
	return combined


static func flatten_static(root: Node3D, skip: Array[String] = [], split_canopy := false) -> MeshInstance3D:
	var combined := merge_mesh(root, skip, false, -1 if split_canopy else 0)
	var canopy := merge_mesh(root, skip, false, 1) if split_canopy else null
	if combined.get_surface_count() == 0 and (canopy == null or canopy.get_surface_count() == 0):
		return null
	var to_free: Array[Node] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node != root and node.name in skip:
			continue
		if node is MeshInstance3D:
			to_free.append(node)
		for child in node.get_children():
			stack.append(child)
	for node in to_free:
		node.free()
	var merged: MeshInstance3D = null
	if combined.get_surface_count() > 0:
		merged = MeshInstance3D.new()
		merged.name = "Merged"
		merged.mesh = combined
		root.add_child(merged)
		merged.owner = root
	if canopy != null and canopy.get_surface_count() > 0:
		var roof := MeshInstance3D.new()
		roof.name = "Canopy"
		roof.mesh = canopy
		root.add_child(roof)
		roof.owner = root
	return merged
