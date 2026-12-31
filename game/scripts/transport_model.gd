class_name TransportModel
extends RefCounted
## Applies a shared finish to both ranges of a vehicle without repainting other copies.

const CHANGE := 72.0

static var _cache := {}
static var _glass_near: StandardMaterial3D
static var _glass_far: StandardMaterial3D


static func pair(body: Node3D, model: String, paint: int) -> AABB:
	var path := "res://assets/models/transport/%s.glb" % model
	var near_mesh := _merged(path)
	var far_mesh := _merged(path.get_basename() + "_far.glb")
	var near := Node3D.new()
	near.name = "Near"
	var near_part := _part(near_mesh, paint, false, CHANGE)
	near.add_child(near_part)
	body.add_child(near)
	var bounds := near_mesh.get_aabb()
	var far := Node3D.new()
	far.name = "Far"
	var far_part := _part(far_mesh, paint, true, 2000.0 if bounds.size.y > 7.0 else 440.0)
	far_part.custom_aabb = bounds
	far.add_child(far_part)
	body.add_child(far)
	return bounds


static func twin(path: String, paint: int) -> Node3D:
	var far := load(path.get_basename() + "_far.glb").instantiate() as Node3D
	far.name = "Far"
	finish(far, paint, true)
	return far


static func finish(visual: Node3D, paint: int, far: bool) -> void:
	for part: MeshInstance3D in visual.find_children("*", "MeshInstance3D", true, false):
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		part.visibility_range_begin = CHANGE if far else 0.0
		part.visibility_range_end = 440.0 if far else CHANGE
		for i in part.mesh.get_surface_count():
			part.set_surface_override_material(i, _surface(part.mesh.surface_get_material(i).resource_name, paint, far))


static func _merged(path: String) -> ArrayMesh:
	if not _cache.has(path):
		var scene := load(path).instantiate() as Node3D
		_cache[path] = PropBatch.merge_mesh(scene, [], true)
		scene.free()
	return _cache[path]


static func _part(mesh: ArrayMesh, paint: int, far: bool, reach: float) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = "Mesh"
	part.mesh = mesh
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if far else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	part.visibility_range_begin = CHANGE if far else 0.0
	part.visibility_range_end = reach
	for i in mesh.get_surface_count():
		part.set_surface_override_material(i, _surface(mesh.surface_get_material(i).resource_name, paint, far))
	return part


static func _surface(title: String, paint: int, far: bool) -> Material:
	if title.get_slice(".", 0) == "glass":
		return _glass(far)
	return Surfaces.named(title, paint)


static func _glass(far: bool) -> StandardMaterial3D:
	if far:
		if _glass_far == null:
			_glass_far = StandardMaterial3D.new()
			_glass_far.albedo_color = Color("16222b")
			_glass_far.roughness = 0.08
			_glass_far.metallic = 0.25
			_glass_far.vertex_color_use_as_albedo = true
		return _glass_far
	if _glass_near == null:
		_glass_near = StandardMaterial3D.new()
		_glass_near.albedo_color = Color(0.05, 0.09, 0.13, 0.72)
		_glass_near.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		_glass_near.roughness = 0.05
		_glass_near.metallic = 0.28
		_glass_near.clearcoat_enabled = true
		_glass_near.clearcoat = 0.92
		_glass_near.clearcoat_roughness = 0.07
		_glass_near.vertex_color_use_as_albedo = true
	return _glass_near
