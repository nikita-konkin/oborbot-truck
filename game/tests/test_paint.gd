extends SceneTree
## Проверяет покраску по частям: модели, цены, сохранение и пост покраски.

const Paint := preload("res://scripts/paint.gd")
const Visuals := preload("res://scripts/tuning_visuals.gd")
const Workshop := preload("res://scripts/workshop.gd")
const RED := {"color": "b8130b", "finish": "gloss"}
const PEARL := {"color": "e8e4d6", "finish": "pearl"}

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for index in TruckController.VEHICLES.size():
		_cab_of_every_vehicle_takes_paint(index)
		_frosted_tops_of_every_vehicle_take_paint(index)
	_only_the_chosen_part_is_painted()
	_factory_finish_returns_the_original_surface()
	_wing_arches_are_painted_with_the_bonnet()
	_wooden_bed_is_not_offered()
	_painted_box_is_offered()
	_van_box_roofs_take_paint()
	_dirt_and_snow_texture_stays_under_the_paint()
	_frosted_roof_takes_the_same_enamel_as_the_doors()
	_old_colour_number_covers_all_parts()
	_damaged_save_data_falls_back_to_factory()
	_damaged_part_does_not_spoil_the_others()
	_each_painted_part_is_charged()
	_metallic_costs_more_than_gloss()
	_returning_to_factory_is_free()
	_repaint_takes_the_money()
	_repaint_without_money_is_refused()
	_paint_survives_a_save()
	_old_save_paint_becomes_gloss_on_all_parts()
	_parked_vehicle_keeps_its_paint()
	await _workshop_previews_paint_before_payment()
	await _workshop_sells_the_shown_paint()
	print("Paint failures ", failures)
	quit(1 if failures else 0)


func _model(index: int) -> Node3D:
	return load(TruckController.VEHICLES[index].path).instantiate()


func _overrides(model: Node3D, node: String) -> int:
	var mesh := model.get_node(node) as MeshInstance3D
	var count := 0
	for surface in mesh.mesh.get_surface_count():
		if mesh.get_surface_override_material(surface) != null:
			count += 1
	return count


func _cab_of_every_vehicle_takes_paint(index: int) -> void:
	var model := _model(index)
	Paint.apply(model, index, {"cab": RED})
	var count := _overrides(model, "Cab")
	model.free()
	_check(count > 0, "Cab of vehicle %d does not take paint" % index)


func _only_the_chosen_part_is_painted() -> void:
	var model := _model(0)
	Paint.apply(model, 0, {"cab": RED})
	var count := _overrides(model, "Bonnet")
	model.free()
	_check(count == 0, "Cab paint leaks to the bonnet")


func _factory_finish_returns_the_original_surface() -> void:
	var model := _model(0)
	Paint.apply(model, 0, {"cab": RED})
	Paint.apply(model, 0, {})
	var count := _overrides(model, "Cab")
	model.free()
	_check(count == 0, "Factory finish does not return")


func _wing_arches_are_painted_with_the_bonnet() -> void:
	var model := _model(0)
	Paint.apply(model, 0, {"bonnet": RED})
	var painted := _painted(model, "Bonnet", "Arch")
	model.free()
	_check(painted, "Wing arches do not follow the bonnet")


func _wooden_bed_is_not_offered() -> void:
	var model := _model(7)
	var parts := Paint.parts(model, 7)
	model.free()
	_check(parts == ["cab", "bonnet"], "Wooden bed is offered for paint")


func _painted_box_is_offered() -> void:
	var model := _model(2)
	var parts := Paint.parts(model, 2)
	model.free()
	_check("cargo" in parts, "Box body is not offered for paint")


func _van_box_roofs_take_paint() -> void:
	var painted := [9, 11].all(func(index: int) -> bool:
		var model := _model(index)
		Paint.apply(model, index, {"cargo": RED})
		var done := _painted(model, "Cargo", "White")
		model.free()
		return done)
	_check(painted, "Roof of the van box keeps the factory white")


func _dirt_and_snow_texture_stays_under_the_paint() -> void:
	var model := _model(0)
	Paint.apply(model, 0, {"cab": PEARL})
	var cab := model.get_node("Cab") as MeshInstance3D
	var textured := true
	for surface in cab.mesh.get_surface_count():
		var enamel := cab.get_surface_override_material(surface) as ShaderMaterial
		if enamel != null and cab.mesh.surface_get_material(surface).resource_name != "Frost":
			textured = textured and enamel.get_shader_parameter("finish") == (cab.mesh.surface_get_material(surface) as StandardMaterial3D).albedo_texture
	model.free()
	_check(textured, "Paint drops the dirt and snow texture")


func _painted(model: Node3D, node: String, material: String) -> bool:
	var mesh := model.get_node_or_null(node) as MeshInstance3D
	if mesh == null:
		return true
	return range(mesh.mesh.get_surface_count()).all(func(surface: int) -> bool:
		return mesh.mesh.surface_get_material(surface).resource_name != material or mesh.get_surface_override_material(surface) != null)


func _finish_of(model: Node3D, material: String) -> Texture2D:
	var cab := model.get_node("Cab") as MeshInstance3D
	for surface in cab.mesh.get_surface_count():
		if cab.mesh.surface_get_material(surface).resource_name == material:
			return (cab.get_surface_override_material(surface) as ShaderMaterial).get_shader_parameter("finish")
	return null


func _frosted_tops_of_every_vehicle_take_paint(index: int) -> void:
	var model := _model(index)
	Paint.apply(model, index, {"cab": RED, "bonnet": RED, "cargo": RED})
	var painted := ["Cab", "Bonnet", "Cargo"].all(func(node: String) -> bool: return _painted(model, node, "Frost"))
	model.free()
	_check(painted, "Frosted top of vehicle %d keeps the factory colour" % index)


func _frosted_roof_takes_the_same_enamel_as_the_doors() -> void:
	var model := _model(0)
	Paint.apply(model, 0, {"cab": RED})
	var same := _finish_of(model, "Frost") == _finish_of(model, "Enamel")
	model.free()
	_check(same, "Frost stays as pale blotches on the repainted roof")


func _old_colour_number_covers_all_parts() -> void:
	_check(Paint.read(1.0) == {"cab": RED, "bonnet": RED, "cargo": RED}, "Old colour number does not cover all parts")


func _damaged_save_data_falls_back_to_factory() -> void:
	_check([Paint.read("red"), Paint.read(7), Paint.read(null), Paint.read({"cab": 5})] == [{}, {}, {}, {}], "Damaged paint does not fall back to factory")


func _damaged_part_does_not_spoil_the_others() -> void:
	_check(Paint.read({"cab": RED, "bonnet": {"color": "zz", "finish": "gloss"}, "cargo": {"color": "000000", "finish": "gold"}}) == {"cab": RED}, "Damaged part spoils the others")


func _each_painted_part_is_charged() -> void:
	_check(Paint.price({}, {"cab": RED, "bonnet": RED}) == 700, "Parts are not charged one by one")


func _metallic_costs_more_than_gloss() -> void:
	_check(Paint.price({}, {"cab": {"color": "b8130b", "finish": "metallic"}, "cargo": PEARL}) == 1200, "Metallic and pearl are not dearer")


func _returning_to_factory_is_free() -> void:
	_check(Paint.price({"cab": RED, "bonnet": RED}, {"bonnet": RED}) == 0, "Return to factory is not free")


func _money(rubles: int) -> EconomyState:
	var money := EconomyState.new()
	money.rubles = rubles
	return money


func _repaint_takes_the_money() -> void:
	var career := CareerManager.new()
	var money := _money(1000)
	career.repaint({"cab": RED}, money)
	career.free()
	_check(money.rubles == 650, "Repaint does not take the money")


func _repaint_without_money_is_refused() -> void:
	var career := CareerManager.new()
	var bought := career.repaint({"cab": PEARL}, _money(500))
	var paint: Dictionary = career.fitted().get("paint", {})
	career.free()
	_check(not bought and paint.is_empty(), "Repaint is given away")


func _reloaded(career: CareerManager) -> CareerManager:
	var copy := CareerManager.new()
	copy.from_save_dict(JSON.parse_string(JSON.stringify(career.to_save_dict())))
	career.free()
	return copy


func _paint_survives_a_save() -> void:
	var career := CareerManager.new()
	career.repaint({"cab": PEARL}, _money(1000))
	var loaded := _reloaded(career)
	var paint: Variant = loaded.fitted().get("paint")
	loaded.free()
	_check(paint == {"cab": PEARL}, "Paint is lost on reload")


func _old_save_paint_becomes_gloss_on_all_parts() -> void:
	var career := CareerManager.new()
	career.from_save_dict({"part_stock": {"0": {"paint": [2.0]}}, "equipment": {"0": {"paint": 2.0}}})
	var paint: Dictionary = career.fitted().get("paint", {})
	career.free()
	_check(paint.get("cargo") == {"color": "097a78", "finish": "gloss"} and paint.size() == 3, "Old save loses its colour")


func _parked_vehicle_keeps_its_paint() -> void:
	var career := CareerManager.new()
	career.repaint({"cab": RED}, _money(1000))
	var paint: Variant = career.parked_parts("0").get("paint")
	career.free()
	_check(paint == {"cab": RED}, "Parked vehicle loses its paint")


func _shop(career: CareerManager, money: EconomyState) -> Workshop:
	var shop := Workshop.new(career, money)
	root.add_child(shop)
	await process_frame
	shop._select("paint")
	shop._booth.offer({"cab": RED})
	return shop


func _workshop_previews_paint_before_payment() -> void:
	var career := CareerManager.new()
	var money := _money(1000)
	var shop: Workshop = await _shop(career, money)
	var shown: bool = _overrides(shop._car, "Cab") > 0 and money.rubles == 1000 and not career.fitted().has("paint")
	shop.close()
	await process_frame
	career.free()
	_check(shown, "Workshop does not preview paint before payment")


func _workshop_sells_the_shown_paint() -> void:
	var career := CareerManager.new()
	var money := _money(1000)
	var shop: Workshop = await _shop(career, money)
	shop._order.pressed.emit()
	var sold: bool = career.fitted().get("paint") == {"cab": RED} and money.rubles == 650
	shop.close()
	await process_frame
	career.free()
	_check(sold, "Workshop does not sell the shown paint")


func _check(passed: bool, failure: String) -> void:
	if not passed:
		failures += 1
		push_error(failure)
