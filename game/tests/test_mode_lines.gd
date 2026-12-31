extends SceneTree
## Проверяет, что Оборбот отзывается, когда водитель переключает его режимы.

var failures := 0
var heard := ""
var game: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.truck.oborbot.event_spoken.connect(func(key: String) -> void: heard = key)
	game._stream_mode = false
	_check(await _press("toggle_oborbot") == "power_off", "Switching off did not draw a farewell")
	_check(await _press("toggle_oborbot") == "power_on", "Switching on did not draw a greeting")
	_check(await _press("toggle_quiet") == "quiet_on", "Quiet mode did not draw a last word")
	_check(game.hud._chat_messages.any(func(message: Dictionary) -> bool: return message.text == OborbotController.QUOTES.get("quiet_on", {}).get("authentic")), "Last word before silence was not written")
	_check(await _press("toggle_quiet") == "quiet_off", "Return of the voice did not draw a line")
	_check(await _press("toggle_stream_mode") == "stream_on", "Start of a stream did not draw a line")
	_check(game.hud._notice_title == "РЕЖИМ СТРИМА", "Start of a stream did not show a notice")
	_check(await _press("toggle_stream_mode") == "stream_off", "End of a stream did not draw a line")
	print("Mode line failures ", failures)
	quit(1 if failures else 0)


func _press(action: String) -> String:
	heard = ""
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
	await physics_frame
	await process_frame
	return heard


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
