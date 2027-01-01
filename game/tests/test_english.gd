extends SceneTree
## Проверяет, что Миха изредка шутит по-английски и не делает этого не вовремя.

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
	_check(_spoken(40.0, false), "Mikha does not joke in English on the road")
	_check(game._english_timer > 200.0, "The next English joke does not wait for minutes")
	_check(not _spoken(0.0, false), "Mikha does not stay silent in a parked truck")
	_check(not _spoken(40.0, true), "Quiet mode does not stop the English jokes")
	_solo_joke_is_heard()
	_rude_joke_is_softened_on_a_stream()
	print("English failures ", failures)
	quit(1 if failures else 0)


func _spoken(speed: float, quiet: bool) -> bool:
	game.truck.oborbot.is_powered = true
	game.truck.oborbot.set_quiet(quiet)
	game.truck.speed_kmh = speed
	game.audio._voice_queue.clear()
	game.audio._voice_cooldowns.clear()
	game.audio.last_voice_key = ""
	game._english_timer = 0.0
	game._step_english(0.1)
	return game.audio.last_voice_key == "english"


func _solo_joke_is_heard() -> void:
	_spoken(0.0, false)
	game.truck.oborbot.is_powered = false
	game.truck.speed_kmh = 40.0
	game._step_english(0.1)
	_check(game.audio.last_voice_key == "solo_english", "Mikha does not joke alone without Oborbot")


func _rude_joke_is_softened_on_a_stream() -> void:
	var takes: Array = JSON.parse_string(FileAccess.get_file_as_string(LineDeck.PATH))["mikha/english"]
	_check(takes.all(func(take: Dictionary) -> bool: return "shit" not in take.get("safe", take.text)), "A rude English joke is not softened on a stream")


func _check(passed: bool, message: String) -> void:
	if not passed:
		failures += 1
		push_error(message)
