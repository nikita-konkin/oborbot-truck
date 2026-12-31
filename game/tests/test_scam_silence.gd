extends SceneTree
## Проверяет «Режим тишины» радио-скаммеров: звонят реже, висят в углу,
## остаются интерактивными, игнорирование бесплатно и режим переживает сейв.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_scammer_calls_less_often()
	_silence_is_off_by_default()
	_silence_survives_a_radio_save()
	_damaged_silence_loads_as_off()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await _silent_scammer_still_calls(game)
	await _silent_offer_stays_interactive(game)
	await _silent_offer_is_free_when_ignored(game)
	await _silent_offer_does_not_block_controls(game)
	await _silent_offer_uses_the_corner(game)
	await _silent_offer_uses_a_small_corner_rect(game)
	await _silence_survives_a_full_save(game)
	_menu_offers_a_silence_switch()
	print("Scam silence failures ", failures)
	quit(1 if failures else 0)


func _scammer_calls_less_often() -> void:
	_check(ScamRadio.FIRST_S == 140.0 and ScamRadio.INTERVAL_S == 170.0, "Scammer call spacing was not reduced")


func _silence_is_off_by_default() -> void:
	_check(not ScamRadio.new().silence, "Silence mode did not default to off")


func _silence_survives_a_radio_save() -> void:
	var radio := ScamRadio.new()
	radio.silence = true
	var restored := ScamRadio.new()
	restored.from_save_dict(JSON.parse_string(JSON.stringify(radio.to_save_dict())))
	_check(restored.silence, "Silence mode was not restored")


func _damaged_silence_loads_as_off() -> void:
	var radio := ScamRadio.new()
	radio.silence = true
	radio.from_save_dict({"banned": 2, "silence": "мусор"})
	_check(not radio.silence, "Damaged silence field did not fall back to off")


func _silent_scammer_still_calls(game: Node) -> void:
	_quietly(game)
	game.scam.wait = 0.0
	await _frames()
	_check(game.scam.duel != null, "Silent scammer did not call")


func _silent_offer_stays_interactive(game: Node) -> void:
	_ring(game, true)
	await _tap("radio_yes")
	_check(game.scam.duel != null and game.scam.duel.phase == ScamDuel.Phase.PLAY, "Silent offer was not interactive")


func _silent_offer_is_free_when_ignored(game: Node) -> void:
	_ring(game, true)
	var before: Array[float] = [game.economy.rubles, game.economy.tokens_pct]
	game.scam.step(ScamDuel.OFFER_S + 0.1, true, true, true)
	await _frames()
	_check(game.scam.duel == null and game.economy.rubles == before[0] and before[1] - game.economy.tokens_pct < 0.1, "Ignoring the silent offer was not free")


func _silent_offer_does_not_block_controls(game: Node) -> void:
	_ring(game, true)
	_check(not game.is_modal_open() and not paused and game.truck.controls_enabled, "Silent offer blocked the controls")


func _silent_offer_uses_the_corner(game: Node) -> void:
	_ring(game, true)
	_check(game.hud.scammer_is_quiet(), "Silent offer did not switch to the corner")
	game.scam.duel.press()
	_check(not game.hud.scammer_is_quiet(), "Engaged duel did not leave the corner")


func _silent_offer_uses_a_small_corner_rect(game: Node) -> void:
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	view.size = Vector2(1920, 1080)
	var corner := view.scammer_corner_rect()
	var full := view.scammer_rect()
	_check(corner.position.y < view.size.y * 0.5 and corner.position.x > view.size.x * 0.5, "Silent corner was not in a top corner")
	_check(corner.size.y <= 52.0 and corner.size.y < full.size.y, "Silent corner was not small")
	_check(not corner.intersects(Rect2(1688, 256, 214, 38)), "Silent offer hid the mission distance")
	_check(not corner.intersects(view.chat_rect()), "Silent corner overlapped the chat feed")
	view.free()


func _silence_survives_a_full_save(game: Node) -> void:
	var path := "user://scam-silence-%d.json" % randi()
	game.scam.silence = true
	game.save_progress(path)
	game.scam.silence = false
	game.load_progress(path)
	_check(game.scam.silence, "Silence mode did not survive a full save")


func _menu_offers_a_silence_switch() -> void:
	var menu := GameMenu.new(GraphicsSettings.new())
	root.add_child(menu)
	var heard: Array[bool] = []
	menu.silence_requested.connect(func() -> void: heard.append(true))
	menu.open(false, false)
	for button: Button in menu._items.get_children():
		if button.text.begins_with("Режим тишины"):
			button.pressed.emit()
	paused = false
	_check(heard.size() == 1, "Menu has no working silence switch")
	menu.free()


func _quietly(game: Node) -> void:
	game.scam.cancel()
	game.scam.wait = 1000.0
	game._set_vr_visor(true, false)
	game.economy.tokens_pct = 60.0
	game.scam.silence = true


func _ring(game: Node, antiscam: bool = true) -> void:
	_quietly(game)
	_set_antiscam(game, antiscam)
	game.scam.ring(antiscam)


func _set_antiscam(game: Node, owned: bool) -> void:
	if owned and not game.career.has_upgrade("antiscam"):
		game.career.owned_upgrades.append("antiscam")
	elif not owned:
		game.career.owned_upgrades.erase("antiscam")


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames()
	Input.action_release(action)


func _frames() -> void:
	await physics_frame
	await physics_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
