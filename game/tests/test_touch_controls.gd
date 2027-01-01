extends SceneTree
## Plays the phone layout with fingers through the running game and an isolated profile.

const Touch := preload("res://scripts/touch_controls.gd")
const Preferences := preload("res://scripts/graphics_settings.gd")

var failures := 0
var game: Node


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_choice()
	_settings()
	game = load("res://scenes/main.tscn").instantiate()
	game.touch_mode = true
	root.add_child(game)
	current_scene = game
	game._build_menu()
	game.menu.get_node("Ignition").free()
	_check(game.menu._handbook._scroll != null and game.menu._handbook._scroll.custom_minimum_size.y > 400, "The phone handbook has no room for its text")
	game.menu.close()
	await _ticks(2)
	_layout()
	_hold()
	await _taps()
	await _camera()
	await _modals()
	_words()
	await _back()
	_save()
	await _map()
	await _lists()
	await _workshop()
	await _races()
	print("Touch failures ", failures)
	quit(1 if failures else 0)


func _choice() -> void:
	_check(not Touch.available(false, true, PackedStringArray()), "A Windows touchscreen enabled the phone layout")
	_check(not Touch.available(true, false, PackedStringArray()), "A mobile device without touch enabled the phone layout")
	_check(Touch.available(true, true, PackedStringArray()), "A phone with touch left the controls disabled")
	_check(Touch.available(false, false, PackedStringArray(["--touch"])), "The desktop touch override failed")


func _settings() -> void:
	var fresh := Preferences.new(true)
	fresh.restore()
	_check(fresh.quality == 0, "Fresh mobile settings did not use low quality")
	fresh.quality = 1
	fresh.store()
	var stored := Preferences.new(true)
	stored.restore()
	_check(stored.quality == 1, "Mobile defaults overwrote stored quality")
	_check(Preferences.new(false).quality == 2, "Desktop lost its original quality default")
	_check(not Preferences.MOBILE_RUTUBE.ends_with("."), "The RUTUBE message ends with a period")


func _layout() -> void:
	var view = game.hud._view
	var size: Vector2 = view.size
	view.set_anchors_preset(Control.PRESET_TOP_LEFT)
	for index in 3:
		game.hud.add_chat_message("Галина", "Проверка рации номер %d" % index)
	game.hud.show_notice("ПРОВЕРКА", "Длинное уведомление о дороге впереди и погоде над заливом")
	game.hud.show_quote("Миха", "Длинная реплика Михи, чтобы субтитры заняли всю свою ширину на экране")
	game.hud.interaction_hint = "Нажмите E, чтобы открыть мастерскую"
	for width in [1200.0, 1600.0, 2000.0]:
		for area: Rect2 in [Rect2(0, 0, width, 900), Rect2(24, 12, width - 56, 868)]:
			view.size = Vector2(width, 900)
			game.hud.touch_bottom = 900 - area.end.y
			var boxes := {"telemetry": view.telemetry_rect(view.telemetry_lines()), "speedometer": view.speedometer_rect(), "minimap": view.minimap_rect(), "subtitle": view.subtitle_rect(), "prompt": view.interaction_rect(), "notice": view.notice_rect(), "chat": view.chat_rect(), "scammer": view.scammer_rect()}
			for tray in [false, true]:
				game.touch.tray = tray
				_spread(game.touch.layout(area), area, boxes)
	view.size = size
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	game.touch.tray = false
	game.touch.sync()


func _spread(keys: Dictionary, area: Rect2, boxes: Dictionary) -> void:
	var spots: Array[Rect2] = []
	for action in keys:
		var box: Rect2 = keys[action].box
		_check(area.encloses(box), "The %s button leaves the safe area at %s" % [action, area])
		_check(box.size.x >= 72 and box.size.y >= 72, "The %s button is too small for a finger" % action)
		for title in boxes:
			_check(not box.intersects(boxes[title]), "The %s button covers the %s at %s" % [action, title, area])
		_check(not spots.any(func(spot: Rect2) -> bool: return spot.intersects(box)), "The %s button covers another button at %s" % [action, area])
		spots.append(box)
	for action in [&"steer_left", &"steer_right", &"throttle", &"brake_reverse"]:
		_check(keys[action].box.size.x >= 90 and keys[action].box.size.y >= 90, "The %s button is too small for driving" % action)


func _hold() -> void:
	_check(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED, "Touch driving captured the mouse")
	_finger(0, _spot(&"throttle"), true)
	_finger(1, _spot(&"steer_left"), true)
	_check(Input.is_action_pressed("throttle") and Input.is_action_pressed("steer_left"), "Two fingers did not hold gas and steering together")
	_finger(2, _spot(&"honk_horn"), true)
	_check(Input.is_action_pressed("honk_horn"), "The horn stayed silent under a finger")
	_finger(2, _spot(&"honk_horn"), false)
	_check(Input.is_action_pressed("throttle") and Input.is_action_pressed("steer_left"), "Tapping the horn dropped a held driving action")
	_finger(1, _spot(&"steer_left"), false)
	_check(Input.is_action_pressed("throttle") and not Input.is_action_pressed("steer_left"), "Lifting the steering finger did not release only the steering")
	game.map_overlay.set_open(true)
	_check(not game.touch.visible and not Input.is_action_pressed("throttle"), "Opening the map kept touch controls or held actions active")
	game.map_overlay.set_open(false)
	_finger(0, _spot(&"throttle"), false)
	_finger(3, _spot(&"throttle"), true)
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	_check(not Input.is_action_pressed("throttle"), "Focus loss left the throttle pressed")
	_finger(3, _spot(&"throttle"), false)
	_finger(0, _spot(&"steer_left"), true)
	_drag(0, _spot(&"steer_right"), Vector2(124, 0))
	_check(Input.is_action_pressed("steer_right") and not Input.is_action_pressed("steer_left"), "Sliding across the arrows did not change the turn")
	_drag(0, Vector2(700, 420), Vector2(400, 0))
	_check(not Input.is_action_pressed("steer_right"), "Sliding off the arrows kept the wheel turned")
	_drag(0, _spot(&"steer_left"), Vector2(-400, 0))
	_check(Input.is_action_pressed("steer_left"), "Sliding back to the arrow did not turn the wheel")
	_drag(0, _spot(&"steer_left") - Vector2(75, 0), Vector2(-75, 0))
	_check(Input.is_action_pressed("steer_left"), "A thumb just past the edge dropped the wheel")
	_finger(0, _spot(&"steer_left"), false)
	_check(not Input.is_action_pressed("steer_left"), "Lifting a sliding finger kept the wheel turned")


func _taps() -> void:
	var before: int = game.truck.camera_mode
	_tap(&"tray")
	_tap(&"toggle_camera")
	await _ticks(4)
	_check(game.truck.camera_mode == 1 - before, "One tap did not change the camera once")
	_check(not game.touch.tray, "The tray stayed open over the road after a choice")
	_tap(&"tray")
	_tap(&"toggle_camera")
	await _ticks(4)
	_check(game.truck.camera_mode == before, "A second tap did not return the camera")
	var tray: Dictionary = Touch.TRAY
	for action: StringName in tray:
		_check(InputMap.has_action(action), "The tray offers an unknown action %s" % action)


func _camera() -> void:
	var yaw: float = game.truck._cam_yaw
	_finger(4, _spot(&"throttle"), true)
	_drag(4, _spot(&"throttle"), Vector2(80, 0))
	_check(game.truck._cam_yaw == yaw, "A finger on the pedal turned the camera")
	_finger(5, Vector2(700, 420), true)
	_drag(5, Vector2(780, 420), Vector2(80, 0))
	_check(game.truck._cam_yaw != yaw and Input.is_action_pressed("throttle"), "Dragging the road did not turn the chase camera beside a held pedal")
	var distance: float = game.truck._cam_dist
	_finger(6, Vector2(900, 420), true)
	_drag(6, Vector2(1100, 420), Vector2(200, 0))
	_check(game.truck._cam_dist < distance, "Spreading two fingers did not bring the chase camera closer")
	for index in [4, 5, 6]:
		_finger(index, Vector2(700, 420), false)
	_check(not game.truck._cam_rotating, "Lifting the fingers kept the camera turning")
	game.truck.camera_mode = 1
	var aim: Vector2 = game.truck._view._aim
	_finger(5, Vector2(700, 420), true)
	_drag(5, Vector2(780, 420), Vector2(80, 0))
	_check(game.truck._view._aim != aim, "Dragging the windscreen did not turn the head in the cab")
	_finger(5, Vector2(780, 420), false)
	game.truck.camera_mode = 0
	await _ticks(1)


func _modals() -> void:
	for panel in [game.map_overlay, game.dispatch_ui, game.journal_ui]:
		panel.set_open(true)
		_check(not game.touch.visible and not game.truck.controls_enabled, "Driving buttons stayed over %s" % panel.name)
		await _leave()
		_check(not panel.is_open() and not game.menu.is_open(), "Android Back did not close only %s" % panel.name)
		_check(game.touch.visible and game.truck.controls_enabled, "Driving did not return after %s" % panel.name)


func _words() -> void:
	game.hud._chat_messages.clear()
	game.hud.add_chat_message("Оборбот", "Коротко")
	var short: float = game.hud._view.chat_rect().size.y
	game.hud._chat_messages.clear()
	game.hud.add_chat_message("Оборбот", "Миха, ящики уже в кузове. Везём на АЗС №14. Руль под левой рукой, педали под правой.")
	_check(game.hud._view.chat_rect().size.y > short + 10, "The first driving lesson is cut after two lines on a phone")
	game.hud.touch_mode = false
	_check(game.hud._view.chat_rect().size.y == short, "The desktop radio changed its height")
	game.hud.touch_mode = true
	game.hud.interaction_hint = "Нажмите E, чтобы открыть мастерскую"
	_check("E" not in game.hud.interaction_hint, "The prompt still names a key on a phone")
	game.hud.show_notice("МАГНИТОЛА (I)", "Маяк")
	_check(game.hud._notice_title == "МАГНИТОЛА", "The notice still names a key on a phone")
	game.economy.fuel_pct = 2.0
	_check(game.hud._view.telemetry_lines()[-1].txt.ends_with("Ещё → Помощь"), "The empty tank warning still names a key on a phone")
	game.economy.fuel_pct = 77.0
	game.dispatch_ui.set_open(true)
	game.dispatch_ui._refresh()
	_check("(N)" not in game.dispatch_ui._budget.text, "The dispatch budget still names a key on a phone")
	game.dispatch_ui.set_open(false)
	game.hud.touch_mode = false
	game.hud.interaction_hint = "Нажмите E, чтобы открыть мастерскую"
	_check(game.hud.interaction_hint == "Нажмите E, чтобы открыть мастерскую", "The desktop prompt changed")
	_check(game.hud._view.speedometer_rect().end.y == game.hud._view.size.y - 38, "The desktop speedometer moved")
	game.hud.touch_mode = true


func _back() -> void:
	await _leave()
	_check(game.menu.is_open() and paused, "Android Back failed to open pause while driving")
	game.menu._open_handbook()
	await _leave()
	_check(game.menu.is_open() and not game.menu._handbook.visible, "Android Back did not return from the handbook to the menu")
	await _leave()
	_check(not game.menu.is_open() and not paused, "Android Back failed to close pause")
	_check(not ProjectSettings.get_setting("application/config/quit_on_go_back", true), "Android Back can still exit the game")


func _save() -> void:
	game.economy.rubles = 77051.0
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.DEFAULT_PATH))
	_check(int(saved.economy.rubles) == 77051, "Pausing the app did not save progress")
	game.economy.rubles = 77052.0
	game._capture_mode = true
	game.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	game._capture_mode = false
	saved = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.DEFAULT_PATH))
	_check(int(saved.economy.rubles) == 77051, "Pausing ignored the rules of closing the window")


func _map() -> void:
	game.map_overlay.set_open(true)
	await _ticks(3)
	var view = game.map_overlay._view
	var centre: Vector2 = view._map_rect().get_center()
	_finger(0, centre, true)
	_finger(0, centre, false)
	_check(game.map_overlay.has_waypoint, "Tapping the map did not set a mark")
	game.map_overlay.clear_waypoint()
	view.zoom(3.0)
	_finger(0, centre, true)
	_drag(0, centre + Vector2(60, 0), Vector2(60, 0))
	_finger(0, centre + Vector2(60, 0), false)
	_check(game.map_overlay._pan_offset.x > 0 and not game.map_overlay.has_waypoint, "Dragging the zoomed map did not only slide it")
	for id in game.map_overlay.layers.buttons(view._legend_rect(view._map_rect())):
		_check(game.map_overlay.layers.buttons(view._legend_rect(view._map_rect()))[id].size.y >= 40, "The %s layer row is too thin for a finger" % id)
	game.map_overlay.set_open(false)


func _lists() -> void:
	for index in 60:
		game.hud.log_message(Journal.RADIO, "Галина", "Строка номер %d" % index)
	game.journal_ui.set_open(true)
	await _frames(4)
	await _swipe(game.journal_ui, 30)
	game.journal_ui.set_open(false)
	game.dispatch_ui.set_open(true)
	for tab in 5:
		game.dispatch_ui._select_tab(tab)
		await _frames(4)
		await _swipe(game.dispatch_ui, -30)
	game.dispatch_ui.set_open(false)


func _swipe(panel: CanvasLayer, step: float) -> void:
	var scroll: ScrollContainer = panel._scroll
	var bar := scroll.get_v_scroll_bar()
	if bar.max_value <= bar.page:
		return
	var rows := scroll.find_children("*", "PanelContainer", true, false).filter(func(row: Control) -> bool: return scroll.get_global_rect().grow(-60).has_point(row.get_global_rect().get_center()))
	if rows.is_empty():
		return
	var spot: Vector2 = rows[0].get_global_rect().position + Vector2(12, 6)
	var before := scroll.scroll_vertical
	_finger(0, spot, true)
	await _frames(3)
	for index in 8:
		_drag(0, spot + Vector2(0, step * (index + 1)), Vector2(0, step))
		await _frames(1)
	_finger(0, spot + Vector2(0, step * 8), false)
	await _frames(1)
	_check(absf(scroll.scroll_vertical - before) > 40, "Swiping a row did not scroll %s, it moved from %d to %d" % [panel.name, before, scroll.scroll_vertical])


func _workshop() -> void:
	game._debug_fleet_unlocked = true
	game._open_workshop()
	await _frames(3)
	var workshop: Node = game.workshop
	_check(not game.touch.visible, "Driving buttons stayed over the workshop")
	var height: float = workshop._repair_button.get_parent().get_parent().get_combined_minimum_size().y
	_check(height <= 900, "The workshop needs %d px and hides the repair button" % height)
	var angle: float = workshop._angle
	var spot: Vector2 = workshop._frame.get_global_rect().get_center()
	_finger(0, spot, true)
	_drag(0, spot + Vector2(80, 0), Vector2(80, 0))
	_finger(0, spot + Vector2(80, 0), false)
	_check(workshop._angle != angle, "Dragging did not turn the truck in the workshop")
	await _leave()
	await _frames(2)
	_check(not is_instance_valid(game.workshop) and not game.menu.is_open() and game.touch.visible, "Android Back did not leave only the workshop")


func _races() -> void:
	game.cargo.clear_cargo(game.truck)
	game.story.mission_stage = "IDLE"
	game.truck.linear_velocity = Vector3.ZERO
	game.truck.speed_kmh = 0.0
	var course = game.races.available[0]
	game.races.offer(course)
	_check(game.races.refusal.is_empty(), "The race refused the test truck")
	_tap(&"ui_cancel")
	_check(game.races.phase == "", "The race offer did not cancel by touch")
	game.races.offer(course)
	_tap(&"ui_accept")
	_check(game.races.phase == "drive", "The race offer did not start by touch")
	game.races.heat.countdown = 0.0
	await _ticks(60)
	_finger(0, _spot(&"throttle"), true)
	_check(Input.is_action_pressed("throttle"), "The pedal is dead in a race")
	_tap(&"ui_cancel")
	_check(game.races.phase == "quit" and not Input.is_action_pressed("throttle"), "Leaving the race kept the pedal pressed")
	var height: float = game.truck.global_position.y
	await _ticks(90)
	_tap(&"ui_cancel")
	await _ticks(30)
	_check(absf(game.truck.global_position.y - height) < 1.0, "Continuing the race threw the truck %.1f m" % (game.truck.global_position.y - height))
	_check(game.races.phase == "drive", "The race did not continue by touch")
	game.races.heat.progress = 1.0
	_tap(&"race_reset")
	_check(game.races.notice == "Возврат к воротам  +6 с", "The race did not return the truck to the gate by touch")
	game.races.phase = "result"
	game.races.cases.seal(course, false)
	_tap(&"ui_accept")
	_check(game.races.phase == "cases", "The result did not lead to the cases by touch")
	_tap(&"case_1")
	_check(game.races.cases.chosen == 1, "The second case did not open by touch")
	_tap(&"ui_accept")
	_check(game.races.phase == "" and game.touch.visible, "The race did not end by touch")
	await _ticks(1)


func _spot(action: StringName) -> Vector2:
	if not game.touch.keys.has(action):
		_check(false, "The touch button is missing for %s" % action)
		return Vector2(-9, -9)
	return game.touch.keys[action].box.get_center()


func _tap(action: StringName) -> void:
	var spot := _spot(action)
	_finger(9, spot, true)
	_finger(9, spot, false)


func _finger(index: int, spot: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.position = spot
	event.pressed = pressed
	root.push_input(event, true)


func _drag(index: int, spot: Vector2, motion: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = spot
	event.relative = motion
	root.push_input(event, true)


func _ticks(count: int) -> void:
	for index in count:
		await physics_frame


func _leave() -> void:
	for copy in 2:
		game.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await _frames(3)


func _frames(count: int) -> void:
	for index in count:
		await process_frame


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr(message)
