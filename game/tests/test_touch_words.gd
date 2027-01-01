extends SceneTree
## Checks that a phone player never reads the name of a keyboard key.

const Handbook := preload("res://scripts/handbook.gd")
const FILES := ["main", "viewers", "career_manager", "parts", "achievements", "race_course", "race_session", "rover_agent", "story_director", "ending", "rival_events", "oborbot_controller", "dispatch_ui"]

var failures := 0
var _keys := RegEx.create_from_string("(?<![\\p{L}\\d-])(W|A|S|D|E|R|T|G|V|H|J|U|L|X|O|I|M|N|P|Q|K|Y|Z|C|F|Tab|Shift|Esc|F5|F9)(?![\\p{L}\\d-])|[Кк]лавиш|[Пп]робел|мыши|ПКМ|ЛКМ")


func _init() -> void:
	var script = load("res://scripts/touch_words.gd")
	if script == null:
		printerr("Phone wording is missing")
		quit(1)
		return
	var words = script.new()
	for line: Array in Handbook.INTRO:
		_clean(words.phrase(line[1]))
	for topic: String in Handbook.SECTIONS:
		for item: Array in Handbook.SECTIONS[topic]:
			_clean(" ".join(words.lesson(item)))
	_check(words.lesson(["Рейтинг", "18:00", "Вечером"]) == ["Рейтинг", "18:00", "Вечером"], "A lesson without keys was rewritten")
	_check(words.phrase("ТЯГАЧ С ПОЛУПРИЦЕПОМ · Конкин Eltex") == "ТЯГАЧ С ПОЛУПРИЦЕПОМ · Конкин Eltex", "A phrase without keys was rewritten")
	_check(words.phrase("РУЧНИК · ПРОБЕЛ") == "РУЧНИК", "The parking brake still names a key on a phone")
	_check("9" not in words.phrase("Оборбот всё делает молча · 9 вернёт голос"), "Quiet mode still names a key on a phone")
	for line in FileAccess.get_file_as_string("res://data/dialogue_takes.json").split("\n"):
		_check(RegEx.create_from_string("(?<!\\p{L})Е(?!\\p{L})").search(words.phrase(line)) == null, "A radio call still names a key: " + line.strip_edges())
	_sources(words)
	print("Touch words failures ", failures)
	quit(1 if failures else 0)


func _sources(words: RefCounted) -> void:
	var literal := RegEx.create_from_string("\"([^\"]*[а-яА-Я][^\"]*)\"")
	for file: String in FILES:
		for line in FileAccess.get_file_as_string("res://scripts/%s.gd" % file).split("\n"):
			if "touch_mode" in line or "tooltip_text" in line or "_service else" in line or line.strip_edges().begins_with("#"):
				continue
			for found in literal.search_all(line):
				_clean(words.phrase(found.get_string(1)))


func _clean(text: String) -> void:
	var key := _keys.search(text)
	_check(key == null, "A phone still reads a key in «%s»" % text)


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
