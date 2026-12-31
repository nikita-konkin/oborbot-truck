extends SceneTree
## Проверяет, что Chevrolet появляется в объявлении американского деда после четвёртого рейса и продаётся только в ГСК.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	var model: int = CareerManager.AD_MODEL
	var career: CareerManager = game.career
	game.economy.rubles = 60000.0
	_check(TruckController.VEHICLES[model].name == "Chevrolet COE", "Advertised model is not the Chevrolet")
	_visit("gsk_u_deda")
	_check(not _shown("АМЕРИКАНСКИЙ ДЕД") and not _shown("Chevrolet"), "Advert spoils the surprise before the fourth race")
	game.dispatch_ui._select_vehicle(model)
	_check(not career.is_vehicle_unlocked(model), "Chevrolet is sold before the advert")
	_finish(3)
	_check(not career.ad_open and not game._yard.parked.has("ad"), "Advert is posted after the third race")
	_finish(4)
	_visit("sestroretsk_garage")
	_check(_shown("АМЕРИКАНСКИЙ ДЕД") and _button("МАРШРУТ К ДЕДУ") != null, "Garage does not show the way to the advertised truck")
	_check(_order("АМЕРИКАНСКИЙ ДЕД", "АВТОПАРК"), "Featured ad is not moved near the top of the garage")
	_check(_shown("Привод  %s" % TruckController.VEHICLES[model].drive), "Featured ad hides the drive type")
	_check(_shown("%d км/ч" % int(TruckController.VEHICLES[model].max_kmh)), "Featured ad hides the top speed")
	_check(_shown("Грузоподъёмность  %d кг" % CareerManager.PAYLOAD_KG[model]), "Featured ad hides the payload")
	_check(_shown("Масса  %d кг" % int(TruckController.VEHICLES[model].mass)), "Featured ad hides the mass")
	_check(_shown("Двигатель  ДВС"), "Featured ad hides the fuel type")
	_check(_shown("Кузов  %d%%" % int(CareerManager.DELIVERY["hull"])) and _shown("Шины  %d%%" % int(CareerManager.DELIVERY["tires"])), "Featured ad does not state the delivered hull and tire condition")
	_check(_photo_count() == 1, "Catalog preloads every photo instead of one featured image")
	_check(_has_photo(model), "The advert does not show the Chevrolet")
	game.career.hull_health_pct = 67.0
	var toggle := _collapsed_toggle()
	_check(toggle != null, "Catalog cards have no expandable photo")
	if toggle != null:
		toggle.pressed.emit()
		await process_frame
	_check(_photo_count() == 2, "Expanding a catalog card does not lazy-load its photo")
	_check(_has_photo(0), "The first catalog card shows another model")
	_check(_shown("Кузов  67%"), "The starter card hides current wear")
	_check(_shown("Кузов  100%"), "The advert uses the current truck's wear")
	game.truck.global_position = Vector3(6000.0, 0.0, 6000.0)
	game.truck.linear_velocity = Vector3.ZERO
	game.truck.speed_kmh = 0.0
	game.dispatch_ui._select_tab(1)
	var away := _collapsed_toggle()
	_check(away != null and not away.disabled, "Catalog photo is locked away from the workshop")
	if away != null:
		var before := _photo_count()
		away.pressed.emit()
		await process_frame
		_check(_photo_count() == before + 1, "Catalog photo cannot be opened away from the workshop")
		_check(_has_photo(1), "The second catalog card shows another model")
	_visit("sestroretsk_garage")
	game.dispatch_ui._select_vehicle(model)
	_check(not career.is_vehicle_unlocked(model), "Chevrolet is handed over away from the GSK")
	_check(game._yard.parked.has("ad"), "Advertised truck does not stand in the GSK yard")
	game.save_progress("user://ad.json")
	career.ad_open = false
	game.load_progress("user://ad.json")
	_check(career.ad_open, "Advert is lost after loading")
	_visit("gsk_u_deda")
	var before: float = game.economy.rubles
	var buy := _button("КУПИТЬ У ДЕДА")
	_check(buy != null and not buy.disabled, "Advertised truck cannot be bought in the GSK")
	if buy != null:
		buy.pressed.emit()
	await process_frame
	_check(game.truck.current_vehicle_index == model and before - game.economy.rubles == career.vehicle_price(model), "Purchase does not put Mikha into the Chevrolet")
	game._garage_changed()
	_check(not game._yard.parked.has("ad") and not _shown("АМЕРИКАНСКИЙ ДЕД"), "Advert stays after the sale")
	_check(_button("В АВТОПАРКЕ") != null, "Catalog offers a second unique Chevrolet")
	_check(range(game.traffic._vehicles.size()).all(func(i: int) -> bool: return not "chevrolet" in _path(i)), "Unique Chevrolet drives in the traffic")
	print("Advert failures %d" % failures)
	quit(1 if failures else 0)


func _finish(index: int) -> void:
	game.story.current_mission_idx = index
	game._on_story_completed(StoryDirector.MISSIONS[index - 1], 0)


func _visit(site: String) -> void:
	game.truck.global_position = game.world.poi_position(site)
	game.truck.linear_velocity = Vector3.ZERO
	game.truck.speed_kmh = 0.0
	game.dispatch_ui.set_open(true)
	game.dispatch_ui._select_tab(1)


func _shown(text: String) -> bool:
	return game.dispatch_ui._rows.find_children("*", "Label", true, false).any(func(label: Label) -> bool: return not label.is_queued_for_deletion() and text in label.text)


func _button(text: String) -> Button:
	for button: Button in game.dispatch_ui._rows.find_children("*", "Button", true, false):
		if button.text.begins_with(text) and not button.is_queued_for_deletion():
			return button
	return null


func _path(index: int) -> String:
	return TrafficManager.TRAFFIC_MODELS[game.traffic._vehicles[index].model_index].path


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)


func _order(first: String, second: String) -> bool:
	var labels: Array = game.dispatch_ui._rows.find_children("*", "Label", true, false)
	var a := -1
	var b := -1
	for i in labels.size():
		var label: Label = labels[i]
		if a < 0 and first in label.text:
			a = i
		if b < 0 and second in label.text:
			b = i
	return a >= 0 and b >= 0 and a < b


func _photo_count() -> int:
	return game.dispatch_ui._rows.find_children("*", "TextureRect", true, false).size()


func _has_photo(index: int) -> bool:
	var photo := DispatchUI.UiArt.load_texture("res://assets/ui/vehicles/%d.jpg" % index)
	return photo != null and game.dispatch_ui._rows.find_children("*", "TextureRect", true, false).any(func(rect: TextureRect) -> bool: return rect.texture == photo)


func _collapsed_toggle() -> LinkButton:
	for button: LinkButton in game.dispatch_ui._rows.find_children("*", "LinkButton", true, false):
		if button.text == "▸ ФОТО" and not button.is_queued_for_deletion():
			return button
	return null
