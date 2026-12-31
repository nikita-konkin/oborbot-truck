extends SceneTree
## Checks settlement meshes and the land occupied by both levels of detail.

const PARTS := ["porch", "balcony", "loggia", "veranda"]
const MODELS := {
	"stalinka_corner": ["plaster", "snow", "window", "steel", "stone"],
	"stalinka_row": ["plaster", "snow", "window", "steel", "stone"],
	"kitchen": ["snow", "plaster", "window", "concrete", "glass", "steel", "furnace"],
	"commune": ["plaster", "stair", "glass", "snow", "steel"],
	"nine_storey": ["concrete", "steel", "glass", "snow", "stair"],
	"abandoned": ["planks", "snow", "dark", "rust"],
	"cottage": ["plaster", "planks", "steel", "snow", "window", "glass"],
}

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for model in MODELS:
		_mesh(model, 25000)
		_mesh(model + "_far", 1000)
	for part in PARTS:
		_mesh(part, 600)
		_mesh(part + "_far", 600)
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
	for model in MODELS:
		var count := 0
		for site in world._houses:
			if site.model != model:
				continue
			count += 1
			var radius := Vector2(site.w, site.d).length() * 0.5
			var road := world.road_clearance_info(site.x, site.z)
			var front: Vector2 = road.nearest - Vector2(site.x, site.z)
			_check(Vector2(sin(site.yaw), cos(site.yaw)).dot(front.normalized()) > (0.995 if model == "stalinka_row" else 0.999), "A facade faces away from the road at %s" % site)
			if model == "stalinka_corner":
				var end := Vector3(site.x, site.y, site.z) + Basis(Vector3.UP, site.yaw) * Vector3(24.5, 0, 6.5)
				_check(world._houses.any(func(row: Dictionary) -> bool: return row.model == "stalinka_row" and Vector3(row.x, row.y, row.z).distance_to(end) < 0.01), "A corner lacks a joined wing")
			print(model, " ", Vector2(site.x, site.z))
			var center := Vector3(site.x, site.y + site.h * 0.5, site.z)
			var size := Vector3(site.w, site.h, site.d)
			if model == "stalinka_corner":
				center = Vector3(site.x, site.y, site.z) + Basis(Vector3.UP, site.yaw) * Vector3(-6.5, 10, 0)
				size = Vector3(10, 20, 23)
			var box := solids.get(center) as BoxShape3D
			_check(box != null and box.size.is_equal_approx(size), "Missing collision at %s" % site)
			_check(woods.vacant(site.x, site.z, radius), "A tree crowds %s" % site)
			_check(road.edge_dist > radius + 2.0, "A road crosses %s" % site)
			_check(not world._near_any_poi(site.x, site.z, radius + 25.0), "A mission point crowds %s" % site)
			for i in world.snowdrift_centers.size():
				var drift := world.snowdrift_centers[i]
				_check(Vector2(drift.x - site.x, drift.z - site.z).length() > radius + world.snowdrift_radii[i], "Snow blocks %s" % site)
		_check(count >= 4 and count <= (9 if model.begins_with("stalinka") else 6), "Unexpected number of %s sites" % model)
		if model.begins_with("stalinka"):
			for hub in ["sestroretsk_garage", "kronstadt", "zelenogorsk"]:
				var poi: Dictionary = world.pois[hub]
				var pairs := world._houses.filter(func(site: Dictionary) -> bool: return site.model == model and Vector2(site.x - poi.x, site.z - poi.z).length() < 450)
				_check(pairs.size() >= 2, "Too few street fronts in " + hub)
			var mesh := PropBatch.shape("city", model)
			var finishes := []
			for i in mesh.get_surface_count():
				finishes.append(mesh.surface_get_material(i))
			_check(Surfaces.named("ochre") in finishes and Surfaces.named("window") in finishes and not Surfaces.named("plaster") in finishes, "Wrong finishes on " + model)
		var total := 0
		for near: MultiMeshInstance3D in low.find_children(model + "_near_*", "MultiMeshInstance3D", false, false):
			var far := low.get_node(near.name.replace("_near_", "_far_")) as MultiMeshInstance3D
			_check(near.visibility_range_end == far.visibility_range_begin, "Visibility ranges dont meet for %s" % model)
			_check(near.multimesh.buffer == far.multimesh.buffer, "Copies dont coincide for %s" % model)
			total += near.multimesh.instance_count
		_check(count == total, "Placed and rendered counts differ for %s" % model)
	var blocks := 0
	var expected := 0
	for site in world._houses:
		if site.archetype != "khrushchevka_panel" or not site.model.is_empty():
			continue
		_walls(site)
		blocks += 1
		var bays := maxi(1, roundi(site.w / 12.0))
		expected += bays * (1 + 4 * (site.levels - 1))
	var rendered := 0
	for part in PARTS:
		var copies := world.find_children(part + "_near_*", "MultiMeshInstance3D", true, false)
		_check(not copies.is_empty(), "Missing %s batches" % part)
		var before := rendered
		for batch: MultiMeshInstance3D in copies:
			var far := batch.get_node("../" + batch.name.replace("_near_", "_far_")) as MultiMeshInstance3D
			_check(batch.multimesh.buffer == far.multimesh.buffer and batch.visibility_range_end == far.visibility_range_begin, "Facade detail levels dont match")
			rendered += batch.multimesh.instance_count
		print(part, " copies ", rendered - before, " batches ", copies.size())
	print("Blocks ", blocks, " attachments ", rendered)
	_check(rendered == expected, "Facade pieces dont cover the occupied bays")
	print("City failures ", _failures)
	quit(1 if _failures else 0)


func _mesh(model: String, limit: int) -> void:
	var path := "res://assets/models/city/%s.glb" % model
	if not ResourceLoader.exists(path):
		_check(false, "Missing %s" % path)
		return
	var scene: Node = load(path).instantiate()
	var mesh: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	if model.trim_suffix("_far") in PARTS:
		var bounds := mesh.get_aabb()
		_check(bounds.position.z <= 0.01 and bounds.position.z >= -0.1 and bounds.end.z > 1.0, "A part floats off its mounting plane")
	var names := []
	for i in mesh.get_surface_count():
		names.append(mesh.surface_get_material(i).resource_name.get_slice(".", 0))
	if model == "commune":
		_check("window" in names, "Missing apartment windows")
	for title in MODELS.get(model.trim_suffix("_far"), ["snow", "steel"]):
		_check(title in names, "%s lacks %s" % [model, title])
	var triangles := mesh.get_faces().size() / 3
	print(model, " triangles ", triangles)
	_check(triangles > 0 and triangles <= limit, "%s falls outside its triangle budget" % model)
	scene.free()


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1


func _walls(site: Dictionary) -> void:
	var houses := {}
	Settlement.dress(site, houses)
	var inverse := Transform3D(Basis(Vector3.UP, site.yaw), Vector3(site.x, site.y, site.z)).inverse()
	var columns := 5 * maxi(1, roundi(site.w / 12.0))
	for model in houses:
		for poses: Array in houses[model].values():
			for pose: Transform3D in poses:
				var local := inverse * pose
				var at := local.origin
				var column: float = (at.x / site.w + 0.5) * columns - 0.5
				var level: float = at.y * site.levels / (0.94 * site.h)
				_check(absf(absf(at.z) - site.d * 0.5) < 0.002 and local.basis.z.z * at.z > 0, "A part misses its wall")
				_check(absf(column - roundf(column)) < 0.002 and absf(level - roundf(level)) < 0.002, "A part misses the window grid")
				_check((level < 0.1) == (model == "porch"), "A door or balcony sits on the wrong floor")
