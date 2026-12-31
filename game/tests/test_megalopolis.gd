extends SceneTree
## Checks the silhouette and waterfront visible beyond the closed perimeter.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var city := world.get_node("Megalopolis") as Node3D
	_check(city.get_node("CityGlow").mesh.size == Vector2(2, 2), "Cloud layer fails to cover the viewport")
	_check(world._spire_beacon.global_position.is_equal_approx(city.global_position + Vector3.UP * 688), "Beacon misses the needle")
	_check(city.find_children("Shaft*", "MeshInstance3D", false, false).size() in range(8, 11), "Missing searchlight fan")
	_check(city.find_children("Steam*", "MeshInstance3D", false, false).size() >= 4, "Industrial district lacks steam")
	_check(city.has_node("Lamps"), "Quays lack lamps")
	for slot in ["spire", "tower_step", "tower_wedge", "tower_slab", "tower_twin", "tower_curve", "hall_curve", "block_a", "block_b", "block_c", "cooling_pair", "chimneys", "isaac", "admiralty", "narva_gate", "peter_paul", "embankment_a", "embankment_b", "embankment_c", "palace_bridge"]:
		_check(city.has_node(slot), "Missing city model " + slot)
	for row in ["embankment", "palace_bridge"]:
		var points: Array[float] = []
		for part: Node3D in city.find_children(row + "*", "Node3D", false, false):
			points.append(part.position.z)
		points.sort()
		var step := 120 if row == "embankment" else 60
		_check(_joined(points, step), "Broken waterfront along " + row)
	var perimeter := CityPerimeter.new()
	root.add_child(perimeter)
	perimeter.build(world)
	_check(perimeter.find_children("Searchlight", "MeshInstance3D", true, false).size() >= 12, "Watchtowers lack soft searchlights")
	_check(world.has_node("Waterfront/StrelnaViaduct/Lamps"), "Viaduct lacks distant lamps")
	for model in ["wall_panel", "wall_beacon", "guard_tower", "city_gate", "barrier_arm", "radar_booth", "pass_sign", "rusty_sign"]:
		_check(_triangles(model + "_far") * 3 < _triangles(model), "Far twin of " + model + " is heavy")
	var towers := perimeter.find_children("Watchtower*", "Node3D", false, false)
	_check(towers.size() >= 12 and towers.all(func(tower: Node3D) -> bool: return world.city.covers(tower.position)), "Watchtowers left the city")
	_check(city.get_node("spire").mesh.get_surface_count() == 1, "Buildings split into many draws")
	var block := city.get_node("block_a") as MeshInstance3D
	var windows := block.get_active_material(0).get_shader_parameter("windows") as Texture2D
	_check(windows != null and windows.get_image().has_mipmaps(), "Windows lack a filtered distant view")
	var ice := world.get_node("FrozenBayIce").mesh.material as ShaderMaterial
	_check(ice.get_shader_parameter("shore") == Vector2(city.position.x - 635, city.position.z), "Reflections miss the quay")
	world.update_time_of_day(7.5)
	var dawn: float = ice.get_shader_parameter("day")
	_check(dawn > 0.0 and dawn < 1.0, "City dawn lacks a transition")
	world.update_time_of_day(12.0)
	world.winter_fog(0.81)
	for surface: ShaderMaterial in [ice, city.get_node("CityGlow").material_override, city.get_node("Lamps").material_override]:
		_check(is_equal_approx(surface.get_shader_parameter("day"), 1.0), "City misses daylight")
		_check(is_equal_approx(surface.get_shader_parameter("storm"), 0.81), "City misses a storm")
	print("Megalopolis failures ", _failures)
	quit(1 if _failures else 0)


func _triangles(model: String) -> int:
	var count := 0
	var mesh := PropBatch.shape("perimeter", model)
	for i in mesh.get_surface_count():
		count += mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	return count


func _joined(points: Array[float], step: int) -> bool:
	for i in range(1, points.size()):
		if not is_equal_approx(points[i] - points[i - 1], step):
			return false
	return points.size() >= 10


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)
