extends SceneTree
## Checks industrial meshes and the land occupied by both levels of detail.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model in ["boiler_house", "factory"]:
		_mesh(model, 25000)
		_mesh(model + "_far", 1000)
	var world := WorldBuilder.new()
	root.add_child(world)
	var low := world.get_node("Buildings/BuildingsLow")
	var woods := Plot.new()
	for tree in world.tree_spots:
		woods.take(tree.x, tree.z, 1.0)
	var solids := {}
	for body: StaticBody3D in world.get_node("Buildings").find_children("Solids_*", "StaticBody3D", false, false):
		for owner in body.get_shape_owners():
			var pose := body.shape_owner_get_transform(owner)
			solids[pose.origin] = body.shape_owner_get_shape(owner, 0)
	for model in ["boiler_house", "factory"]:
		var count := 0
		for site in world._houses:
			if site.model != model:
				continue
			count += 1
			var radius := Vector2(site.w, site.d).length() * 0.5
			print(model, " ", Vector2(site.x, site.z))
			var center := Vector3(site.x, site.y + site.h * 0.5, site.z)
			var box := solids.get(center) as BoxShape3D
			_check(box != null and box.size.is_equal_approx(Vector3(site.w, site.h, site.d)), "Missing collision at %s" % site)
			_check(woods.vacant(site.x, site.z, radius), "A tree crowds %s" % site)
			_check(world.road_clearance_info(site.x, site.z).edge_dist > radius, "A road crosses %s" % site)
			_check(not world._near_any_poi(site.x, site.z, radius + 25.0), "A mission point crowds %s" % site)
			for i in world.snowdrift_centers.size():
				var drift := world.snowdrift_centers[i]
				_check(Vector2(drift.x - site.x, drift.z - site.z).length() > radius + world.snowdrift_radii[i], "Snow blocks %s" % site)
		_check(count == 3, "Unexpected number of %s sites" % model)
		var total := 0
		for near: MultiMeshInstance3D in low.find_children(model + "_near_*", "MultiMeshInstance3D", false, false):
			if model == "factory":
				var mesh := near.multimesh.mesh
				var finishes := []
				for index in mesh.get_surface_count():
					var finish := mesh.surface_get_material(index) as ShaderMaterial
					if finish and finish.shader == preload("res://scripts/factory.gdshader"):
						finishes.append(finish.get_shader_parameter("glazed"))
				_check(true in finishes and false in finishes, "Broken factory windows lack glass or an open view into the hall")
			var far := low.get_node(near.name.replace("_near_", "_far_")) as MultiMeshInstance3D
			_check(near.visibility_range_end == far.visibility_range_begin, "Visibility ranges dont meet for %s" % model)
			_check(near.multimesh.buffer == far.multimesh.buffer, "Copies dont coincide for %s" % model)
			total += near.multimesh.instance_count
		_check(count == total, "Placed and rendered counts differ for %s" % model)
	print("Industry failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/industry/%s.glb" % model
	if not ResourceLoader.exists(path):
		_check(false, "Missing %s" % path)
		return
	var scene: Node = load(path).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	var names := []
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_material(i).resource_name.get_slice(".", 0))
	for title in ["snow", "brick", "glass", "rust", "lamp", "furnace" if model.begins_with("boiler") else "concrete"]:
		_check(title in names, "%s lacks %s" % [model, title])
	var triangles := mesh.get_faces().size() / 3
	print(model, " triangles ", triangles)
	_check(triangles > 0 and triangles <= limit, "%s falls outside its triangle budget" % model)
	scene.free()


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
