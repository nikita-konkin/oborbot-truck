extends SceneTree
## Проверяет имитацию чата: умеренный поток правдоподобных сообщений.

var failures := 0


func _init() -> void:
	var chat := preload("res://scripts/imitation_chat.gd").new()
	var heard: Array[Dictionary] = []
	for i in 60000:
		heard.append_array(chat.poll(0.1))
	_check(heard.size() > 800 and heard.size() < 4000, "Pace was not moderate: %d in a hundred minutes" % heard.size())
	for prefix: String in ["!рация ", "!голос ", "!груз", "!дпс"]:
		_check(heard.any(func(line: Dictionary) -> bool: return line.text.begins_with(prefix)), "Command never came: " + prefix)
	_check(heard.any(func(line: Dictionary) -> bool: return line.kind == "donation" and line.amount > 0.0), "Donation never came")
	var filter := ChatFilter.new()
	_check(heard.all(func(line: Dictionary) -> bool: return not filter.clean(line.text).is_empty()), "Imitation did not stay polite")
	chat.free()
	print("Imitation chat failures ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
