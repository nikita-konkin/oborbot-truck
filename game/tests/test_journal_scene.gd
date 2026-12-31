extends SceneTree
## Проверяет журнал в основной сцене: окно, фильтры, прокрутку, счётчик, сохранение и горячие клавиши.

const JournalScript := preload("res://scripts/journal.gd")
const SCREENS: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080)]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	change_scene_to_file("res://scenes/main.tscn")
	for index in 5:
		await process_frame
	var game = current_scene
	if game.menu != null and game.menu.is_open():
		game.menu.close()
	await _frames(3)
	game.hud.journal.clear()
	await _sources_enter_journal(game)
	await _window_opens_filters_and_scrolls(game)
	await _menu_button_and_modal_rules(game)
	await _unread_badge_and_hint(game)
	_save_and_old_load(game)
	game.queue_free()
	await process_frame
	print("Journal scene failures ", failures)
	quit(1 if failures else 0)


func _sources_enter_journal(game: Node) -> void:
	var journal: Journal = game.hud.journal
	game.hud.show_notice("СОБЫТИЕ", "Уведомление в журнале", 4.0)
	game.hud.show_notice("СОБЫТИЕ", "Уведомление в журнале", 4.0)
	game.hud.show_quote("Миха", "Реплика Михи", 6.0)
	game.hud.add_chat_message("Радист", "Реплика рации")
	var once: bool = journal.entries.size() == 3 and journal.entries[0].kind == JournalScript.NOTICE and journal.entries[1].kind == JournalScript.VOICE and journal.entries[2].kind == JournalScript.RADIO and int(journal.entries[0].count) == 2
	var repeated := once
	game.scam.cancel()
	journal.clear()
	game.scam.ring()
	var prompt: String = String(game.scam.duel.prompt)
	var offer: bool = journal.entries.size() == 1 and journal.entries[0].who == "Радио-скаммер" and journal.entries[0].text == prompt and journal.entries[0].kind == JournalScript.RADIO
	var before := journal.entries.size()
	game.scam.duel.press()
	var outcome: bool = journal.entries.size() > before and journal.entries.any(func(entry: Dictionary) -> bool: return entry.kind == JournalScript.NOTICE and entry.who == "АНТИ-СКАМ")
	game.scam.cancel()
	_check(once and repeated and offer and outcome, "HUD or scammer messages did not enter the journal once")


func _window_opens_filters_and_scrolls(game: Node) -> void:
	var journal: Journal = game.hud.journal
	journal.clear()
	game.hud.show_notice("СОБЫТИЕ", "Уведомление в журнале", 4.0)
	game.hud.show_quote("Миха", "Реплика Михи", 6.0)
	game.hud.add_chat_message("Радист", "Реплика рации")
	game.hud.add_chat_message("Зритель-Тест", "Сообщение зрителя", 18.0, JournalScript.VIEWERS)
	for index in 24:
		game.hud.add_chat_message("Радист", "Прокрутка %d" % index)
	var before_unread := journal.unread
	await _tap("toggle_journal")
	_check(game.journal_ui != null and game.journal_ui.is_open() and game.is_modal_open(), "Key 8 did not open the journal")
	_check(before_unread == 28 and journal.unread == 0, "Opening the journal did not read the entries")
	_check(not game.truck.controls_enabled, "Journal did not block truck controls")
	var hour: float = game.economy.hour
	await _frames(4)
	_check(is_equal_approx(game.economy.hour, hour), "Game time did not pause in the journal")
	var rows: VBoxContainer = game.journal_ui._rows
	_check(rows.get_child_count() == 28 and _row_text(rows.get_child(27)).contains("Прокрутка 23"), "Journal rows are missing or not newest at the bottom")
	await _press_filter(game.journal_ui, "Зрители")
	_check(rows.get_child_count() == 1 and _row_text(rows.get_child(0)).contains("Сообщение зрителя"), "Viewer filter did not keep only viewer messages")
	await _press_filter(game.journal_ui, "Уведомления")
	_check(rows.get_child_count() == 1 and _row_text(rows.get_child(0)).contains("Уведомление в журнале"), "Notice filter did not keep only notices")
	await _press_filter(game.journal_ui, "Рация")
	_check(rows.get_child_count() == 26, "Radio filter did not keep radio and voice messages")
	await _press_filter(game.journal_ui, "Все")
	await _frames(2)
	var scroll: ScrollContainer = game.journal_ui._scroll
	var bar := scroll.get_v_scroll_bar()
	var start: int = scroll.scroll_vertical
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	root.push_input(wheel)
	await process_frame
	var after_wheel: int = scroll.scroll_vertical
	var up := InputEventKey.new()
	up.keycode = KEY_UP
	up.physical_keycode = KEY_UP
	up.pressed = true
	root.push_input(up)
	await process_frame
	var after_up: int = scroll.scroll_vertical
	var page := InputEventKey.new()
	page.keycode = KEY_PAGEDOWN
	page.physical_keycode = KEY_PAGEDOWN
	page.pressed = true
	root.push_input(page)
	await process_frame
	var after_page: int = scroll.scroll_vertical
	_check(bar.max_value > 0.0 and start > 0.0, "Journal did not become scrollable or did not open at the bottom")
	_check(after_wheel < start and after_up <= after_wheel and after_page > after_up, "Mouse wheel, arrows or PageDown did not scroll the journal")
	await _tap("toggle_journal")
	_check(not game.journal_ui.is_open() and not game.is_modal_open() and game.truck.controls_enabled, "Key 8 did not close the journal and restore controls")
	await _tap("toggle_journal")
	await _frames(2)
	await _tap("ui_cancel")
	_check(not game.journal_ui.is_open() and not game.is_modal_open(), "Esc did not close the journal")


func _menu_button_and_modal_rules(game: Node) -> void:
	game.dispatch_ui.set_open(true)
	game._sync_modal_state()
	await _tap("toggle_journal")
	var blocked_dispatch: bool = not game.journal_ui.is_open()
	game.dispatch_ui.set_open(false)
	game.map_overlay.set_open(true)
	game._sync_modal_state()
	await _tap("toggle_journal")
	var blocked_map: bool = not game.journal_ui.is_open()
	game.map_overlay.set_open(false)
	game._sync_modal_state()
	await _tap("toggle_journal")
	await _tap("toggle_dispatch")
	await _tap("toggle_map")
	var stays_open: bool = game.journal_ui.is_open() and not game.dispatch_ui.is_open() and not game.map_overlay.is_open()
	await _tap("toggle_journal")
	await process_frame
	game.menu.open(false, game.save_manager.has_save())
	await process_frame
	await process_frame
	var button := _find_button(game.menu, "Журнал сообщений")
	_check(button != null, "Esc menu has no journal button")
	if button != null:
		button.pressed.emit()
	await _frames(3)
	var from_menu: bool = game.journal_ui.is_open() and not game.menu.is_open() and game.is_modal_open()
	await _tap("toggle_journal")
	_check(blocked_dispatch and blocked_map and stays_open and from_menu, "Journal modal rules or Esc-menu button failed")


func _unread_badge_and_hint(game: Node) -> void:
	var journal: Journal = game.hud.journal
	journal.clear()
	for index in 3:
		game.hud.show_notice("СЧЁТЧИК", "Новое %d" % index, 4.0)
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	await process_frame
	var text := view.journal_badge_text()
	var visible_now := view.journal_badge_visible()
	var clashes: Array[String] = []
	for screen: Vector2 in SCREENS:
		view.size = screen
		var badge := view.journal_badge_rect()
		if not Rect2(Vector2.ZERO, screen).encloses(badge):
			clashes.append("badge outside screen at %dx%d" % [int(screen.x), int(screen.y)])
		for pair in _hud_rects(view, screen):
			if badge.intersects(pair[1] as Rect2):
				clashes.append("%s at %dx%d" % [pair[0], int(screen.x), int(screen.y)])
	_check(text == "[8] ЖУРНАЛ · 3" and visible_now and clashes.is_empty(), "Journal badge text, visibility or layout is wrong: %s" % [clashes])
	journal.mark_read()
	_check(not view.journal_badge_visible(), "Journal badge stayed visible at zero unread")
	view.size = Vector2(1280, 720)
	var hint := view.controls_hint_rect()
	_check(HudController.CONTROLS_HINT.contains("8 журнал") and hint.position.x >= 0.0 and hint.end.x <= 1280.0, "Bottom controls hint with 8 журнал does not fit 1280x720")
	view.free()


func _save_and_old_load(game: Node) -> void:
	var journal: Journal = game.hud.journal
	journal.clear()
	game.hud.add_chat_message("Радист", "РАДИО_СОХРАН_ТЕСТ")
	game.hud.add_chat_message("Зритель-Тест", "СЕКРЕТ_ЗРИТЕЛЯ_ТЕСТ", 18.0, JournalScript.VIEWERS)
	var path := "user://journal-%d.json" % randi()
	var saved: bool = game.save_progress(path)
	var raw := FileAccess.get_file_as_string(path) if saved else ""
	var clean: bool = saved and "РАДИО_СОХРАН_ТЕСТ" in raw and "СЕКРЕТ_ЗРИТЕЛЯ_ТЕСТ" not in raw and "Зритель-Тест" not in raw
	journal.clear()
	var loaded: bool = game.load_progress(path) and journal.entries.size() == 1 and journal.entries[0].text == "РАДИО_СОХРАН_ТЕСТ"
	var old_path := "user://journal-old-%d.json" % randi()
	game.save_manager.save_game({"economy": {"rubles": 1234.0}, "career": {"owned_upgrades": []}}, old_path)
	var old_ok: bool = game.load_progress(old_path) and journal.entries.is_empty()
	var bad_path := "user://journal-bad-%d.json" % randi()
	game.save_manager.save_game({"journal": "мусор", "economy": {"rubles": 1234.0}}, bad_path)
	var bad_ok: bool = game.load_progress(bad_path) and journal.entries.is_empty()
	_check(clean and loaded and old_ok and bad_ok, "Journal save, exclusion of viewers or old-save loading failed")


func _row_text(row: Node) -> String:
	var parts: Array[String] = []
	for label: Label in row.find_children("*", "Label", true, false):
		parts.append(label.text)
	return " ".join(parts)


func _press_filter(ui: Node, caption: String) -> void:
	var button := _find_button(ui, caption)
	if button == null:
		_check(false, "Journal filter button missing: " + caption)
		return
	button.pressed.emit()
	await _frames(2)


func _find_button(node: Node, caption: String) -> Button:
	for button: Button in node.find_children("*", "Button", true, false):
		if button.text == caption and not button.is_queued_for_deletion():
			return button
	return null


func _hud_rects(view: HudController.HudView, screen: Vector2) -> Array:
	var viewers_width := minf(402.0, screen.x * 0.32)
	return [
		["telemetry", view.telemetry_rect(view.telemetry_lines())],
		["notice", view.notice_rect()], ["medal", view.medal_rect()],
		["webcam", view.webcam_rect()], ["speedometer", view.speedometer_rect()],
		["chat", view.chat_rect()], ["scammer", view.scammer_rect()],
		["interaction", view.interaction_rect()], ["subtitle", view.subtitle_rect()],
		["controls", view.controls_hint_rect()],
		["minimap", Rect2(screen.x - 232.0, 14.0, 214.0, 282.0)],
		["viewers", Rect2(screen.x - viewers_width - 18.0, 304.0, viewers_width, 108.0)],
	]


func _tap(action: String) -> void:
	Input.action_press(action)
	await _frames(2)
	Input.action_release(action)
	await process_frame


func _frames(count: int) -> void:
	for index in count:
		await physics_frame


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
