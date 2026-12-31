extends SceneTree
## Проверяет в основной сцене, что заказ, сюжет и выход попадают в сохранение.

var failures := 0
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_write("{обрыв", "")
	_write("{обрыв", ".bak")
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	_damaged_save_is_kept()
	_damaged_save_is_announced()
	await _story_stage_is_saved()
	await _accepted_contract_is_saved()
	await _abandoned_contract_is_saved()
	await _empty_truck_restores()
	_closing_the_window_saves()
	game.queue_free()
	await process_frame
	print("Autosave failures ", failures)
	quit(1 if failures else 0)


func _damaged_save_is_kept() -> void:
	var kept := Array(DirAccess.get_files_at(SaveManager.DIRECTORY)).filter(func(file: String): return file.begins_with("save-") and FileAccess.get_file_as_string(SaveManager.DIRECTORY.path_join(file)) == "{обрыв")
	_check(kept.size() > 0, "Damaged save was overwritten")


func _damaged_save_is_announced() -> void:
	_check("поврежд" in game.save_notice, "Player was not told about the damaged save")


func _story_stage_is_saved() -> void:
	game.story.mission_stage = "TO_PICKUP"
	var spot: Vector3 = game.world.poi_position(game.story.active_mission.from_poi)
	spot.y = game.world.sample_height(spot.x, spot.z)
	game.story.step(0.1, spot, 0.0, game.world, game.economy, game.career)
	await process_frame
	_check(_saved().story.mission_stage == "LOADED", "Story stage was not saved")


func _accepted_contract_is_saved() -> void:
	game.story.mission_stage = "IDLE"
	game.story.active_mission = {}
	game.career.accept_contract("c_zelenogorsk")
	await process_frame
	_check(_saved().career.active_contract_id == "c_zelenogorsk", "Accepted contract was not saved")


func _abandoned_contract_is_saved() -> void:
	game.career.abandon_contract()
	await process_frame
	_check(_saved().career.active_contract_id == "", "Abandoned contract was not saved")


func _empty_truck_restores() -> void:
	game.queue_free()
	await process_frame
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	_check(not game.cargo.is_loaded() and game.cargo.get_parent() == game.truck, "Empty save leaves an orphaned cargo visual")


func _closing_the_window_saves() -> void:
	var sum := randi_range(50000, 90000)
	game.economy.rubles = sum
	game.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	_check(int(_saved().economy.rubles) == sum, "Closing the window lost the progress")


func _saved() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(SaveManager.DEFAULT_PATH))


func _write(text: String, suffix: String) -> void:
	var file := FileAccess.open("user://save.json" + suffix, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
