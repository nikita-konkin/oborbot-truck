extends SceneTree

func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var errors := []
	var ui: DispatchUI = game.dispatch_ui
	game.story.from_save_dict({"campaign_version": 2, "current_mission_idx": 12, "mission_stage": "TO_LAKHTA"})
	game.truck.setup_vehicle(5)
	game.cargo.clear_cargo(game.truck)
	game.relocate_truck(game.world.above_ground(game.world.poi_position("pesochny"), 0.4), 0.0)
	ui.set_open(true)
	ui._select_tab(0)
	_press(ui, "ПОВТОРИТЬ РЕЙС")
	_press(ui, "ПОВТОРИТЬ")
	if ui.is_open() or game.story.active_mission.get("index") != 11 or not game.cargo.is_loaded():
		errors.append("loading")
	game.save_progress()
	game.load_progress()
	if not game.story.replaying() or not game.cargo.is_loaded() or game.story.active_target_poi() != "sertolovo":
		errors.append("reload")
	ui.set_open(true)
	_press(ui, "ОТМЕНИТЬ ПОВТОР")
	if game.story.active_target_poi() != "kpp_lakhta" or game.cargo.is_loaded() or ui.is_open():
		errors.append("cancel")
	var heard := []
	game.truck.setup_vehicle(0)
	game.audio.speech_started.connect(func(who: String, line: String, _time: float) -> void:
		if who == "Оборбот" and "Миха, ручник!" in line:
			heard.append(game.truck.global_position)
	)
	var slope := Vector2(385.4656, -1106.699)
	game.truck.set_test_controls(0.0, 0.0, true)
	game.truck.teleport(Vector3(slope.x, game.world.sample_height(slope.x, slope.y) + 0.4, slope.y), atan2(-0.7419, -0.6614))
	for i in 180:
		await physics_frame
	var parked: Vector3 = game.truck.global_position
	if not heard.is_empty():
		errors.append("parked")
	game.truck.set_test_controls(0.0, 0.0)
	for i in 240:
		await physics_frame
	if heard.size() != 1 or parked.distance_to(heard[0]) > 0.75:
		errors.append("warning")
	if not game.hud.journal.entries.any(func(entry: Dictionary) -> bool: return "Миха, ручник!" in entry.text):
		errors.append("radio")
	print("Terminal replay failures ", errors)
	quit(0 if errors.is_empty() else 1)


func _press(ui: DispatchUI, caption: String) -> void:
	for button: Button in ui._rows.find_children("*", "Button", true, false):
		if button.text == caption and not button.disabled:
			button.pressed.emit()
			return
	printerr("No enabled button ", caption)
