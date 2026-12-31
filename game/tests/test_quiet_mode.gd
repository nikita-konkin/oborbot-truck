extends SceneTree
## Проверяет тихий режим: Оборбот работает, но сам не заговаривает.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_quiet_oborbot_keeps_his_sarcasm_to_himself()
	_quiet_oborbot_still_reports_an_empty_tank()
	_quiet_oborbot_stays_switched_off()
	_oborbot_switched_off_wakes_again_after_quiet_mode()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _key_nine_turns_quiet_mode_on(game)
	await _quiet_mode_lets_no_scammer_in(game)
	_quiet_mikha_says_nothing_about_the_horn(game)
	_quiet_low_fuel_is_written_without_a_voice(game)
	_quiet_story_scene_keeps_the_answer_of_oborbot_as_text(game)
	_quiet_mode_survives_a_save(game)
	_damaged_quiet_field_loads_as_off(game)
	_menu_offers_a_quiet_switch()
	print("Quiet mode failures ", failures)
	quit(1 if failures else 0)


func _quiet_oborbot_keeps_his_sarcasm_to_himself() -> void:
	var bot := _bot()
	var heard: Array[String] = []
	bot.event_spoken.connect(func(key: String) -> void: heard.append(key))
	bot.set_quiet(true)
	bot.say("idle_sarcasm")
	_check(heard.is_empty(), "Quiet Oborbot did not keep silent")
	bot.get_parent().free()


func _quiet_oborbot_still_reports_an_empty_tank() -> void:
	var bot := _bot()
	var heard: Array[String] = []
	bot.event_spoken.connect(func(key: String) -> void: heard.append(key))
	bot.set_quiet(true)
	bot.say("fuel_empty")
	_check(heard == ["fuel_empty"], "Quiet Oborbot did not report the empty tank")
	bot.get_parent().free()


func _quiet_oborbot_stays_switched_off() -> void:
	var bot := _bot()
	bot.set_quiet(true)
	bot.toggle_power()
	_check(bot.export_state().watchdog_left == 0.0, "Watchdog was not stopped in quiet mode")
	bot.get_parent().free()


func _oborbot_switched_off_wakes_again_after_quiet_mode() -> void:
	var bot := _bot()
	bot.set_quiet(true)
	bot.toggle_power()
	bot.set_quiet(false)
	_check(bot.export_state().watchdog_left > 0.0, "Watchdog was not armed again")
	bot.get_parent().free()


func _key_nine_turns_quiet_mode_on(game: Node) -> void:
	Input.action_press("toggle_quiet")
	await physics_frame
	await physics_frame
	Input.action_release("toggle_quiet")
	_check(game.truck.oborbot.quiet, "Key did not turn quiet mode on")


func _quiet_mode_lets_no_scammer_in(game: Node) -> void:
	game._set_quiet(true)
	game.scam.wait = 0.0
	await physics_frame
	await physics_frame
	_check(game.scam.duel == null, "Scammer was not kept out")


func _quiet_mikha_says_nothing_about_the_horn(game: Node) -> void:
	game._set_quiet(true)
	game.audio.last_voice_key = ""
	game._mikha_say("horn", 0.0)
	_check(game.audio.last_voice_key == "", "Mikha did not stay silent")


func _quiet_low_fuel_is_written_without_a_voice(game: Node) -> void:
	game._set_quiet(true)
	game.audio.last_voice_key = ""
	game.hud._chat_messages.clear()
	game._mikha_say("fuel_low", 0.0)
	_check(game.audio.last_voice_key == "" and game.hud.chat_message_count() == 1, "Low fuel was not written silently")


func _quiet_story_scene_keeps_the_answer_of_oborbot_as_text(game: Node) -> void:
	game._set_quiet(true)
	var clip: String = StoryDirector.MISSIONS[0].id + "_done"
	game.hud._chat_messages.clear()
	game._on_story_voice_clip("mikha", clip, "Миха", "")
	_check(game.hud._chat_messages.any(func(message: Dictionary) -> bool: return message.text == MikhaDialogue.EXCHANGES[clip].oborbot_auth), "Answer of Oborbot was not written")


func _quiet_mode_survives_a_save(game: Node) -> void:
	var path := "user://quiet-%d.json" % randi()
	game.truck.oborbot.set_quiet(true)
	game.save_progress(path)
	game.truck.oborbot.set_quiet(false)
	game.load_progress(path)
	_check(game.truck.oborbot.quiet, "Quiet mode was not restored")


func _damaged_quiet_field_loads_as_off(game: Node) -> void:
	var path := "user://quiet-%d.json" % randi()
	game.save_manager.save_game({"economy": {}, "quiet_mode": "мусор"}, path)
	game.truck.oborbot.set_quiet(true)
	game.load_progress(path)
	_check(not game.truck.oborbot.quiet, "Damaged field did not fall back to off")


func _menu_offers_a_quiet_switch() -> void:
	var menu := GameMenu.new(GraphicsSettings.new())
	root.add_child(menu)
	var heard: Array[bool] = []
	menu.quiet_requested.connect(func() -> void: heard.append(true))
	menu.open(false, false)
	for button: Button in menu._items.get_children():
		if button.text.begins_with("Тихий режим"):
			button.pressed.emit()
	paused = false
	_check(heard.size() == 1, "Menu has no working quiet switch")
	menu.free()


func _bot() -> OborbotController:
	var host := Node3D.new()
	var bot := OborbotController.new()
	host.add_child(bot)
	root.add_child(host)
	return bot


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
