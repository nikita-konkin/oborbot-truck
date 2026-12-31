extends SceneTree
## Проверяет вызов с мыса Риф, выбор в Лахте и страницу звука в меню паузы.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	for i in 4:
		await process_frame
	var game := current_scene
	game.menu.close()
	_check(game.audio.last_voice_key == "visor_quota", "Opening did not explain the visor quota")
	game._stream_mode = true
	game.story.reputation["galina"] = 40
	game.story.current_mission_idx = StoryDirector.MISSIONS.size() - 1
	game.story.active_mission = StoryDirector.MISSIONS[-1]
	game.story.mission_stage = "LOADED"
	game.story._finish_delivery(game.economy, game.career)
	_check(game.audio.last_voice_key == "reef_early", "Early delivery did not play the calendar line")
	game.ending._process(20.0)
	_check(game.audio.last_voice_key == "invitation" and game.audio.last_voice_speaker == "ending", "City Hall invitation was silent")
	_check(not game.menu.is_open() and not game.story.choice_due(), "Choice appeared on the reef")
	_check(game.story.active_target_poi() == "kpp_lakhta", "City Hall gave no directions")
	_check(not game._travel_obstacle().is_empty(), "Fast travel skipped the last drive")
	game.story.step(0.1, game.world.above_ground(game.world.poi_position("kpp_lakhta"), 0.6), 0.0, game.world, game.economy, game.career)
	_check(game.menu.is_open() and paused, "Finished campaign offers no choice")
	_press("Решить позже (клавиша U)")
	_check(not paused and game.story.choice_due(), "Postponed choice was lost")
	game.ending.offer()
	_press("Взять пропуск и въехать в город")
	_check(root.get_camera_3d() == game.ending._view, "City ending does not show the city")
	_check(game.achievements.is_unlocked("lights_behind_the_gate"), "Choice brings no medal")
	_press("Вернуться к развилке")
	_check(root.get_camera_3d() != game.ending._view, "City view outlived its page")
	_press("Порвать пропуск и остаться на кольце")
	_check("Галина" in game.menu._notice.text, "Friend is missing at the crystal")
	_press("Кататься дальше")
	_check(not paused and not game.story.choice_due(), "Free ride did not start after the choice")
	var restored := StoryDirector.new()
	restored.from_save_dict(JSON.parse_string(JSON.stringify(game.story.to_save_dict())))
	_check(not restored.choice_due(), "Saved choice is asked again")
	_check(restored.ending_call_left == 0.0, "Finished call is still pending after a save")
	restored.free()
	game.menu.open(false, true)
	_press("Звук")
	game.menu._items.find_children("*", "HSlider", true, false)[0].value = 35.0
	_check(is_equal_approx(game.audio.get_channel_volume("master"), 0.35), "Pause menu does not change the volume")
	print("Ending failures ", failures)
	quit(1 if failures else 0)


func _press(caption: String) -> void:
	for button in current_scene.menu._items.get_children():
		if button is Button and button.text == caption:
			button.pressed.emit()
			return
	_check(false, "Menu has no button " + caption)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
