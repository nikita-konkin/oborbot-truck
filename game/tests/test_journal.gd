extends SceneTree
## Проверяет журнал сообщений: предел записей, склейку повторов, фильтры, непрочитанные и сохранение.

const JournalScript := preload("res://scripts/journal.gd")

var failures := 0


func _init() -> void:
	_keeps_only_last_two_hundred()
	_repeats_count_without_new_rows()
	_filters_by_kind()
	_unread_tracks_new_entries()
	_saves_without_viewer_messages()
	_old_and_damaged_saves_load_quietly()
	_hud_messages_enter_exactly_once()
	print("Journal failures ", failures)
	quit(1 if failures else 0)


func _keeps_only_last_two_hundred() -> void:
	var journal := JournalScript.new()
	for index in 250:
		journal.push(JournalScript.RADIO, "Диктор", "Сообщение %d" % index, float(index) * 0.1)
	_check(journal.entries.size() == 200 and journal.entries[0].text == "Сообщение 50" and journal.entries[199].text == "Сообщение 249", "Journal did not keep the last two hundred entries")


func _repeats_count_without_new_rows() -> void:
	var journal := JournalScript.new()
	journal.push(JournalScript.RADIO, "Никита", "Одно и то же", 10.0)
	journal.push(JournalScript.RADIO, "Никита", "Одно и то же", 11.0)
	var same_doubled: bool = journal.entries.size() == 1 and int(journal.entries[0].count) == 2
	journal.push(JournalScript.RADIO, "Галина", "Одно и то же", 12.0)
	journal.push(JournalScript.RADIO, "Галина", "Другое", 13.0)
	_check(same_doubled and journal.entries.size() == 3, "Repeated line did not increment its counter or split by author")


func _filters_by_kind() -> void:
	var journal := JournalScript.new()
	journal.push(JournalScript.RADIO, "Радист", "Рация", 1.0)
	journal.push(JournalScript.VOICE, "Миха", "Голос", 2.0)
	journal.push(JournalScript.NOTICE, "ЗАГОЛОВОК", "Уведомление", 3.0)
	journal.push(JournalScript.VIEWERS, "Зритель", "Чат", 4.0)
	var all_ok: bool = journal.filtered("all").size() == 4
	var radio := journal.filtered("radio").map(func(entry: Dictionary) -> String: return entry.text)
	var notice := journal.filtered("notice").map(func(entry: Dictionary) -> String: return entry.text)
	var viewers := journal.filtered("viewers").map(func(entry: Dictionary) -> String: return entry.text)
	var filtered_ok: bool = radio == ["Рация", "Голос"] and notice == ["Уведомление"] and viewers == ["Чат"]
	_check(all_ok and filtered_ok, "Journal filters split kinds incorrectly: %s %s %s" % [radio, notice, viewers])


func _unread_tracks_new_entries() -> void:
	var journal := JournalScript.new()
	journal.push(JournalScript.RADIO, "А", "Первое", 1.0)
	journal.push(JournalScript.NOTICE, "Б", "Второе", 2.0)
	journal.push(JournalScript.NOTICE, "Б", "Второе", 3.0)
	var before: bool = journal.unread == 2
	journal.mark_read()
	var reset: bool = journal.unread == 0
	journal.push(JournalScript.RADIO, "В", "Третье", 4.0)
	_check(before and reset and journal.unread == 1, "Unread counter did not follow new entries")


func _saves_without_viewer_messages() -> void:
	var journal := JournalScript.new()
	journal.push(JournalScript.RADIO, "Никита", "Сохранить меня", 5.25)
	journal.push(JournalScript.NOTICE, "СОБЫТИЕ", "Тоже в сейв", 6.0)
	journal.push(JournalScript.VIEWERS, "Зритель-Тест", "Секрет зрителя", 7.0)
	var encoded := JSON.stringify(journal.to_save_dict())
	var hidden: bool = "Секрет зрителя" not in encoded and "Зритель-Тест" not in encoded
	var restored := JournalScript.new()
	restored.from_save_dict(JSON.parse_string(encoded))
	var kept: bool = restored.entries.size() == 2 and restored.entries[0].text == "Сохранить меня" and restored.entries[1].who == "СОБЫТИЕ" and is_equal_approx(float(restored.entries[0].time), 5.25)
	_check(hidden and kept, "Save lost entries or leaked viewer messages")


func _old_and_damaged_saves_load_quietly() -> void:
	var journal := JournalScript.new()
	journal.push(JournalScript.RADIO, "Старое", "Запись", 1.0)
	journal.from_save_dict(null)
	var old_ok: bool = journal.entries.is_empty() and journal.unread == 0
	journal.from_save_dict({"entries": "мусор", "unread": "мусор"})
	var damaged_ok: bool = journal.entries.is_empty() and journal.unread == 0
	var mixed := {"entries": [
		"строка", {"kind": 5, "text": 1},
		{"kind": JournalScript.RADIO, "who": "Автор", "text": "Целая", "time": 2.5, "count": 3},
		{"kind": JournalScript.VIEWERS, "who": "Зритель", "text": "Не грузить"},
	], "unread": "мусор"}
	journal.from_save_dict(mixed)
	var mixed_ok: bool = journal.entries.size() == 1 and journal.entries[0].text == "Целая" and int(journal.entries[0].count) == 3 and journal.unread == 0
	_check(old_ok and damaged_ok and mixed_ok, "Old or damaged journal save did not load cleanly")


func _hud_messages_enter_exactly_once() -> void:
	var hud := HudController.new()
	hud.economy = EconomyState.new()
	hud.economy.hour = 13.5
	hud.show_notice("ЗАГОЛОВОК", "Текст уведомления", 4.0)
	hud.show_notice("ЗАГОЛОВОК", "Текст уведомления", 4.0)
	hud.show_quote("Миха", "Реплика Михи", 6.0)
	hud.add_chat_message("Оборбот", "Реплика Оборбота")
	hud.show_quote("Радист", "Реплика рации", 4.0)
	var entries: Array = hud.journal.entries
	var kinds := entries.map(func(entry: Dictionary) -> String: return entry.kind)
	var texts := entries.map(func(entry: Dictionary) -> String: return entry.text)
	var once: bool = entries.size() == 4 and kinds == [JournalScript.NOTICE, JournalScript.VOICE, JournalScript.VOICE, JournalScript.RADIO] and texts == ["Текст уведомления", "Реплика Михи", "Реплика Оборбота", "Реплика рации"]
	var timeline: bool = is_equal_approx(float(entries[0].time), 13.5)
	var repeated: bool = entries.size() == 4 and int(entries[0].count) == 2
	hud.vr_visor_enabled = false
	if hud.oborbot == null:
		hud.oborbot = OborbotController.new()
	hud.oborbot.set_quiet(true)
	var before_quiet := hud.journal.entries.size()
	hud.show_notice("ТИХИЙ", "Виден только в журнале", 4.0)
	hud.show_quote("Оборбот", "Тихая реплика", 4.0)
	var hidden_ok: bool = hud.journal.entries.size() == before_quiet + 2
	hud.add_chat_message("Зритель-Тест", "Сообщение зрителя", 18.0, JournalScript.VIEWERS)
	var viewer_ok: bool = hud.journal.entries.back().kind == JournalScript.VIEWERS and hud.journal.entries.back().text == "Сообщение зрителя"
	_check(once and timeline and repeated and hidden_ok and viewer_ok, "HUD messages were duplicated, missed or classified wrongly")
	if hud.oborbot != null:
		hud.oborbot.free()
	hud.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
