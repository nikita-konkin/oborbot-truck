extends SceneTree
## Проверяет смену деталей на реальных моделях с завода.

const Visuals := preload("res://scripts/tuning_visuals.gd")
const FULL := {"paint": 2, "body": 2, "wheels": 2, "roof_lightbar": 1, "heavy_winch": 1}
var failed := 0

func _init() -> void:
	for index in TruckController.VEHICLES.size():
		var model: Node3D = load(TruckController.VEHICLES[index].path).instantiate()
		var cab := model.get_node("Cab") as MeshInstance3D
		var lamps := preload("res://scripts/vehicle_lights.gd").new(model, TruckController.VEHICLES[index].path)
		var stock := []
		for i in cab.mesh.get_surface_count():
			stock.append(cab.get_active_material(i))
		Visuals.apply(model, index, FULL)
		var count := model.find_children("*", "MeshInstance3D", true, false).size()
		Visuals.apply(model, index, FULL)
		check(count == model.find_children("*", "MeshInstance3D", true, false).size(), index, "Parts accumulate")
		var changed := 0
		for i in stock.size():
			if stock[i] != cab.get_active_material(i):
				changed += 1
				check(stock[i].resource_name in ["Enamel", "Arch", "Frost", "Skirt", "White"], index, "Paint affected trim")
		check(changed > 0, index, "Cab colour did not change")
		for n in model.get_children():
			if n.name.begins_with("Wheel_"):
				check(n.has_node("TuningWheelDetails/Chain"), index, "Missing snow chain")
		check(model.has_node("TuningVisuals/WinchBase"), index, "Missing winch")
		for side: float in [-1, 1]:
			var lamp := lamps.head_transform(side)
			for guard in model.get_node("TuningVisuals").get_children():
				if guard is MeshInstance3D:
					var box: AABB = (guard.transform * guard.get_aabb()).grow(0.10)
					check(box.intersects_segment(lamp.origin, lamp.origin - lamp.basis.z) == null, index, "Guard masks a headlight")
		Visuals.lights(model, false)
		var lens: MeshInstance3D = model.get_node("TuningVisuals/RoofLightbar/Lenses")
		check(not lens.material_override.emission_enabled, index, "Roof light stayed on")
		Visuals.apply(model, index, {})
		for i in stock.size():
			check(stock[i] == cab.get_active_material(i), index, "Stock paint did not return")
		check(model.get_node("TuningVisuals").get_child_count() == 0, index, "Detached kit remains visible")
		model.free()
	print("Visual failures ", failed)
	quit(failed)

func check(ok: bool, index: int, message: String) -> void:
	if not ok:
		failed += 1
		push_error("%d: %s" % [index, message])