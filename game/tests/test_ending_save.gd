extends SceneTree
## Проверяет, что ожидающий вызов мэрии переживает сохранение и звучит ровно
## один раз с оставшейся задержкой, а уже прозвучавший вызов не повторяется.

var failures := 0
var plays := 0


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
	game._stream_mode = true
	game.story.reputation["galina"] = 40
	game.story.current_mission_idx = StoryDirector.MISSIONS.size() - 1
	game.story.active_mission = StoryDirector.MISSIONS[-1]
	game.story.mission_stage = "LOADED"
	game.story._finish_delivery(game.economy, game.career)
	_check(game.ending.pending(), "City Hall call was not scheduled")
	_check(game.story.ending_call_left > 0.0, "Pending call was not persisted to the story")

	# Save and reload the story mid-countdown.
	var snapshot: Dictionary = JSON.parse_string(JSON.stringify(game.story.to_save_dict()))
	var restored := StoryDirector.new()
	restored.from_save_dict(snapshot)
	_check(restored.mission_stage == "TO_LAKHTA" and restored.ending_call_left > 0.0, "Reload lost the pending call")
	_check(is_equal_approx(restored.ending_call_left, game.story.ending_call_left), "Reload changed the remaining delay")

	# A fresh ending against the restored story must resume the countdown and fire once.
	var remaining := restored.ending_call_left
	var revived = load("res://scripts/ending.gd").new(game.menu, restored, game.world, game.hud)
	restored.announcement.connect(_count_play)
	game.add_child(revived)
	_check(revived.pending(), "Fresh ending did not resume the countdown")
	revived._process(remaining - 0.01)
	_check(plays == 0 and revived.pending(), "Restored call fired before its remaining delay")
	revived._process(0.02)
	_check(plays == 1, "Restored call did not play exactly once after the remaining delay")
	_check(restored.ending_call_left == 0.0, "Restored call stayed pending after playing")
	revived._process(10.0)
	_check(plays == 1, "Restored call played twice")
	revived.free()
	restored.free()

	# The live call must still fire once, and a save afterwards must not resurrect it.
	game.ending._process(20.0)
	_check(game.audio.last_voice_key == "invitation", "Live invitation was silent on the reef")
	_check(game.story.ending_call_left == 0.0, "Fired call is still marked pending")
	var fired := StoryDirector.new()
	fired.from_save_dict(JSON.parse_string(JSON.stringify(game.story.to_save_dict())))
	_check(fired.ending_call_left == 0.0, "Fired call is resurrected after a save")
	fired.free()

	print("Ending save failures ", failures)
	quit(1 if failures else 0)


func _count_play(_speaker_id: String, _clip: String, _speaker: String, _text: String) -> void:
	plays += 1


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
