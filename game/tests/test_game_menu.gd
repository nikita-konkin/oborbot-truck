extends SceneTree
## Проверяет стартовое меню, паузу, новую игру и выход в основной сцене.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	await _launch()
	_check(current_scene.menu._title.get_theme_font("font") == preload("res://assets/fonts/digits.tres"), "The menu title lost Tektur")
	_check(current_scene.menu._items.get_child(0).get_theme_font("font") == preload("res://assets/fonts/ibmplexmono.ttf"), "The menu buttons lost IBM Plex Mono")
	_check(ProjectSettings.get_setting("application/config/name").begins_with("2033"), "The application still uses the old title")
	_check(OS.get_user_data_dir().ends_with("/app_userdata/Оборбот • Заказ ЕЛ-000007"), "The title change lost the previous profile directory")
	_check(current_scene.menu.is_open() and paused, "Game did not start with a stopped menu")
	_check(current_scene.menu.has_node("Ignition"), "Startup did not show the title")
	_escape()
	await process_frame
	_check(not current_scene.menu.has_node("Ignition") and paused and current_scene.menu.is_open(), "Skipping the title escaped the menu")
	_check(root.gui_get_focus_owner() == current_scene.menu._items.get_child(0), "Skipping the title lost the first menu button")
	_press("Авторы и лицензии")
	await process_frame
	var credits = current_scene.menu.find_child("Licenses", true, false)
	_check(credits != null and credits.is_visible_in_tree() and "OpenStreetMap" in credits.text and "Godot Engine" in credits.text, "License notices missing")
	var download = current_scene.menu.find_child("Geodata", true, false)
	_check(download != null and download.visible, "Geodata download missing")
	current_scene.menu._save_geodata(OS.get_user_data_dir())
	var archive := ZIPReader.new()
	_check(archive.open("user://2033-NevaBay.zip") == OK, "Geodata ZIP failed to open")
	for key in preload("res://scripts/geodata.gd").SOURCES:
		var source: String = preload("res://scripts/geodata.gd").SOURCES[key]
		_check(archive.read_file(key) == FileAccess.get_file_as_bytes(source), "Different data in " + key)
	archive.close()
	var sections = current_scene.menu.find_child("Sections", true, false)
	for index in [1, 2, 3]:
		sections.item_selected.emit(index)
		_check(["", "freesound.org", "SIL OPEN FONT LICENSE", "Permission is hereby granted"][index] in credits.text, "License section missing " + str(index))
	_escape()
	await process_frame
	_check(current_scene.menu._main_page and paused, "Licenses failed to return to the menu")
	_press("Глоссарий")
	var guide = current_scene.menu.find_child("Handbook", true, false)
	_check(guide.is_visible_in_tree() and guide._tabs.get_child_count() == 5, "Glossary did not show all sections")
	guide._tabs.get_child(2).button_pressed = true
	_escape()
	_press("Глоссарий")
	_check(guide._tabs.get_child(0).button_pressed and not guide._tabs.get_child(2).button_pressed, "Glossary reopened with conflicting tabs")
	_escape()
	_check(paused and current_scene.menu.is_open(), "Glossary escaped the title menu")
	_press("Графика")
	_escape()
	_check(current_scene.menu._main_page and paused, "Escape did not return from graphics to the title menu")
	_press("Начать игру")
	_check(not paused, "Start button left the game stopped")
	if DisplayServer.get_name() != "headless":
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Driving left the cursor free")
		current_scene._open_workshop()
		_check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Workshop did not release the cursor")
		current_scene.workshop.close()
		_check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "Leaving the workshop lost mouse look")
	await _street()
	current_scene._brief(12.0)
	var count: int = current_scene.hud.journal.entries.size()
	_check("АЗС" in current_scene.hud.journal.entries.back().text, "First message does not explain where to deliver")
	current_scene.save_progress()
	current_scene.load_progress()
	current_scene._brief(12.0)
	_check(current_scene.hud.journal.entries.size() > count and current_scene.hud.journal.entries.back().who != "Оборбот", "A reload repeated the briefing")
	current_scene.dispatch_ui._toggle_debug_fleet()
	_check(not current_scene._debug_fleet_unlocked, "Garage bypassed access code")
	current_scene._on_debug_fleet_toggled(false)
	_escape()
	_press("Графика")
	_type("731203")
	_check(not current_scene._service, "Graphics menu unlocked test mode")
	_press("Назад")
	_type("731204")
	_check(not current_scene._debug_fleet_unlocked, "Wrong code activated test mode")
	_type("731203")
	_check(current_scene._debug_fleet_unlocked, "Correct code did not enable the test fleet")
	_type("731203")
	_check(not current_scene._service and not current_scene._debug_fleet_unlocked, "Repeated code left test mode enabled")
	_type("731203")
	current_scene.save_progress()
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.DEFAULT_PATH))
	_check(not saved.has("debug_fleet_unlocked"), "Test access leaked into the save")
	saved.debug_fleet_unlocked = true
	current_scene.save_manager.save_game(saved)
	current_scene.load_progress()
	_check(not current_scene._debug_fleet_unlocked, "Legacy save restored test mode")
	_escape()
	_escape()
	_check(current_scene.menu.is_open() and paused, "Escape did not pause the game")
	_check(not current_scene.menu.has_node("Ignition"), "Pausing replayed the title")
	_escape()
	_check(not paused, "Second Escape did not resume the game")
	current_scene.dispatch_ui.set_open(true)
	_escape()
	_check(not current_scene.menu.is_open() and not current_scene.dispatch_ui.is_open(), "Escape opened the menu instead of closing dispatch")
	current_scene.economy.rubles = 77123.0
	_escape()
	_press("Сохранить")
	_check(int(JSON.parse_string(FileAccess.get_file_as_string(SaveManager.DEFAULT_PATH)).economy.rubles) == 77123, "Menu did not save the game")
	_press("Графика")
	_press("Качество: Высокое")
	_check(is_equal_approx(root.scaling_3d_scale, 0.65), "Quality choice was not applied")
	_press("Назад")
	_press("Новая игра")
	_press("Начать заново")
	_check(current_scene.menu._items.get_child_count() == 0 and "ЗАГРУЖАЕМ" in current_scene.menu._title.text, "New game left its question on the screen while loading")
	await _settle()
	await _settle()
	_check(int(current_scene.economy.rubles) == 4200 and not paused, "New game kept the old progress")
	_check(Array(DirAccess.get_files_at(SaveManager.DIRECTORY)).any(func(file: String): return file.begins_with("save-")), "New game destroyed the old save")
	print("Menu failures ", failures)
	quit(1 if failures else 0)


func _street() -> void:
	var start: Vector3 = current_scene.truck.global_position
	var trucks := {}
	var couriers := {}
	for carrier in current_scene.haulage.carriers:
		var body: Node3D = carrier.unit.body
		if carrier.loaded and body.position.distance_to(start) < 60 and carrier.to == "sestroretsk_azs":
			trucks[body] = body.position
	for agent in current_scene.world.couriers:
		var body: Node3D = agent.get_parent()
		if body.position.distance_to(start) < 40:
			couriers[body] = body.position
	for i in 100:
		await physics_frame
	_check(trucks.keys().any(func(body): return body.position.distance_to(trucks[body]) > 3.0), "No loaded truck left for the first fuel station")
	_check(couriers.keys().any(func(body): return body.position.distance_to(couriers[body]) > 1.0), "No courier moving near the garage")


func _launch() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _settle()


func _settle() -> void:
	for i in 4:
		await process_frame


func _type(code: String) -> void:
	for digit in code:
		var event := InputEventKey.new()
		event.keycode = digit.unicode_at(0)
		event.pressed = true
		root.push_input(event)
		event = event.duplicate()
		event.pressed = false
		root.push_input(event)


func _escape() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ESCAPE
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event)


func _press(caption: String) -> void:
	for button: Button in current_scene.menu._items.get_children():
		if button.text == caption:
			button.pressed.emit()
			return
	_check(false, "Menu has no button " + caption)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
