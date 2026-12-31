extends SceneTree
## Проверяет, что место под вебку не накрывает приборы и надписи.

const SCREENS: Array[Vector2] = [Vector2(1920, 1080), Vector2(1600, 900), Vector2(1280, 720)]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var view := _crowded(game)
	_frame_stays_clear_of("telemetry", view, func() -> Rect2: return view.telemetry_rect(view.telemetry_lines()))
	_frame_stays_clear_of("speedometer", view, view.speedometer_rect)
	_frame_stays_clear_of("subtitles", view, view.subtitle_rect)
	_frame_stays_clear_of("notice", view, view.notice_rect)
	_frame_stays_clear_of("scammer banner", view, view.scammer_rect)
	_frame_stays_clear_of("interaction hint", view, view.interaction_rect)
	_frame_is_a_fifth_of_a_full_screen_wide(view)
	_frame_stays_wide_enough_to_hold_a_face(view)
	_slot_is_off_until_chosen()
	_choice_of_the_slot_is_remembered()
	_menu_switches_the_slot()
	print("Webcam slot failures ", failures)
	quit(1 if failures else 0)


func _crowded(game: Node) -> HudController.HudView:
	game.career.active_contract = {"title": "Очень длинный контракт на перевозку серверных шкафов через весь залив", "from_poi": "sestroretsk_azs", "to_poi": "kronstadt"}
	game.career.contract_stage = "DELIVERY"
	game.truck.trailer_coupled = true
	game.truck.winch_active = true
	game.truck.surface = "SNOWDRIFT"
	game.economy.fuel_pct = 0.0
	game.weather.thin_ice_sink_depth = 0.9
	game.drift_scorer.total_points = 90000
	game.truck.oborbot.set_stream_mode(true)
	game.truck.oborbot.set_quiet(true)
	game.rivals.trigger_sos(0)
	game.hud.show_notice("ПОДВОЗ ТОПЛИВА", "Платный эвакуатор «Нева-Сервис» · топливо +42% · −380 ₽")
	game.hud.show_quote("Миха", "Вот же ж радар на дамбе, Оборбот! Где твоё предупреждение было, пока я разгонялся под горку?!")
	game.hud.interaction_hint = "Нажмите E, чтобы открыть мастерскую  ·  J — автопарк"
	game.scam.ring()
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	return view


func _frame_stays_clear_of(element: String, view: HudController.HudView, rect: Callable) -> void:
	var hits := SCREENS.filter(func(screen: Vector2) -> bool:
		view.size = screen
		return view.webcam_rect().intersects(rect.call()))
	_check(hits.is_empty(), "Frame did not stay clear of the %s at %s" % [element, hits])


func _frame_is_a_fifth_of_a_full_screen_wide(view: HudController.HudView) -> void:
	view.size = Vector2(1920, 1080)
	_check(view.webcam_rect().size.is_equal_approx(Vector2(400, 225)), "Frame is not 400 by 225")


func _frame_stays_wide_enough_to_hold_a_face(view: HudController.HudView) -> void:
	var narrow := SCREENS.filter(func(screen: Vector2) -> bool:
		view.size = screen
		return view.webcam_rect().size.x < screen.x * 0.15)
	_check(narrow.is_empty(), "Frame did not stay wide enough at %s" % [narrow])


func _slot_is_off_until_chosen() -> void:
	_check(not GraphicsSettings.new().webcam, "Slot is not off by default")


func _choice_of_the_slot_is_remembered() -> void:
	var chosen := GraphicsSettings.new()
	chosen.webcam = true
	chosen.store()
	var restored := GraphicsSettings.new()
	restored.restore()
	_check(restored.webcam, "Choice was not remembered")


func _menu_switches_the_slot() -> void:
	var settings := GraphicsSettings.new()
	var menu := GameMenu.new(settings)
	root.add_child(menu)
	menu.open(false, false)
	for caption: String in ["Графика", "Место под вебку: выкл"]:
		for button: Button in menu._items.get_children():
			if button.text == caption:
				button.pressed.emit()
				break
	paused = false
	_check(settings.webcam, "Menu did not switch the slot on")
	menu.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
