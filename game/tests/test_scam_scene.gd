extends SceneTree
## Проверяет пеленг скаммера в основной сцене: клавиши, награду, штраф и раскладку.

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
	await _scammer_calls_a_free_driver(game)
	await _call_takes_antiscam_from_career(game)
	await _key_y_takes_the_fight(game)
	await _key_y_without_antiscam_decides_at_once(game)
	await _blind_loss_hints_at_konkin(game)
	await _win_pays_rubles(game)
	await _win_earns_reputation_of_konkin(game)
	await _loss_takes_tokens(game)
	await _loss_is_told_in_a_notice(game)
	await _loss_never_goes_below_zero(game)
	await _antiscam_sold_only_on_bronka(game)
	await _key_z_costs_nothing(game)
	await _no_call_without_the_visor(game)
	await _visor_off_cancels_the_fight(game)
	await _crash_cancels_the_fight(game)
	await _menu_postpones_the_call(game)
	await _fine_postpones_the_call(game)
	await _tenth_ban_earns_a_medal(game)
	await _ban_count_survives_a_save(game)
	_offer_line_follows_antiscam_and_width(game)
	_nothing_at_the_bottom_intersects(game)
	print("Scam scene failures ", failures)
	quit(1 if failures else 0)


func _scammer_calls_a_free_driver(game: Node) -> void:
	_quietly(game)
	game.scam.wait = 0.0
	await _frames()
	_check(game.scam.duel != null, "Scammer did not call")


func _call_takes_antiscam_from_career(game: Node) -> void:
	_quietly(game)
	_set_antiscam(game, false)
	game.scam.wait = 0.0
	await _frames()
	var blind_ok: bool = game.scam.duel != null and not game.scam.duel.antiscam
	game.scam.cancel()
	_set_antiscam(game, true)
	game.scam.wait = 0.0
	await _frames()
	_check(blind_ok and game.scam.duel != null and game.scam.duel.antiscam, "Call did not take the antiscam flag from career")


func _key_y_takes_the_fight(game: Node) -> void:
	_ring(game, true)
	await _tap("radio_yes")
	_check(game.scam.duel.phase == ScamDuel.Phase.PLAY, "Key did not start the fight")


func _key_y_without_antiscam_decides_at_once(game: Node) -> void:
	_ring(game, false)
	await _tap("radio_yes")
	_check(game.scam.duel.phase in [ScamDuel.Phase.WON, ScamDuel.Phase.LOST], "Key without antiscam did not decide at once")


func _blind_loss_hints_at_konkin(game: Node) -> void:
	var lost := false
	for attempt in 64:
		_ring(game, false)
		game.economy.tokens_pct = 50.0
		game.scam.duel.press()
		if game.scam.duel.phase == ScamDuel.Phase.LOST:
			lost = true
			break
	_check(lost and "Антискамер продаёт Никита на Бронке" in game.hud._notice_text, "Blind loss did not hint at Nikita on Bronka")


func _antiscam_sold_only_on_bronka(game: Node) -> void:
	_quietly(game)
	game.truck.freeze = true
	game.career.owned_upgrades.erase("antiscam")
	game.economy.rubles = 5000.0
	await _visit_workshop(game, "sestroretsk_garage")
	var foreign := _upgrade_button(game, "У НИКИТЫ · БРОНКА")
	_check(foreign != null and foreign.disabled, "Antiscam button is offered away from Bronka")
	game.dispatch_ui._buy_upgrade("antiscam")
	_check(not game.career.has_upgrade("antiscam") and is_equal_approx(game.economy.rubles, 5000.0), "Antiscam was bought away from Bronka")
	await _visit_workshop(game, "bronka")
	var buy := _upgrade_button(game, "КУПИТЬ · 2200 ₽")
	_check(buy != null and not buy.disabled, "Antiscam cannot be bought on Bronka")
	if buy != null:
		buy.pressed.emit()
	await process_frame
	_check(game.career.has_upgrade("antiscam") and is_equal_approx(game.economy.rubles, 2800.0), "Antiscam purchase on Bronka failed")
	game.career.owned_upgrades.erase("antiscam")
	game.economy.rubles = 5000.0
	await _visit_workshop(game, "sestroretsk_garage")
	game.dispatch_ui.debug_fleet_unlocked = true
	game.dispatch_ui._refresh()
	await process_frame
	var debug_buy := _upgrade_button(game, "КУПИТЬ · 2200 ₽")
	_check(debug_buy != null and not debug_buy.disabled, "Debug mode does not lift the Bronka restriction")
	game.dispatch_ui._buy_upgrade("antiscam")
	_check(game.career.has_upgrade("antiscam") and is_equal_approx(game.economy.rubles, 2800.0), "Debug mode cannot buy Antiscam elsewhere")
	game.dispatch_ui.debug_fleet_unlocked = false
	game.dispatch_ui.set_open(false)
	game.truck.freeze = false
	var career := CareerManager.new()
	var money := EconomyState.new()
	money.rubles = 5000.0
	var wrong: bool = not career.buy_upgrade("antiscam", money, "gsk_u_deda")
	var right: bool = career.buy_upgrade("antiscam", money, "bronka") and career.has_upgrade("antiscam")
	_check(wrong and right and career.upgrade_site("antiscam") == "bronka", "Career purchase does not enforce Bronka")
	career.free()


func _win_pays_rubles(game: Node) -> void:
	_ring(game, true)
	var before: float = game.economy.rubles
	_win(game.scam.duel)
	_check(game.economy.rubles - before >= 250.0, "Win did not pay")


func _win_earns_reputation_of_konkin(game: Node) -> void:
	_ring(game, true)
	var before: int = game.story.get_reputation("konkin")
	_win(game.scam.duel)
	_check(game.story.get_reputation("konkin") == before + 5, "Win did not earn reputation")


func _loss_takes_tokens(game: Node) -> void:
	_ring(game, true)
	game.economy.tokens_pct = 50.0
	game.scam.duel.press()
	game.scam.duel.step(ScamDuel.PLAY_S + 0.1)
	_check(game.economy.tokens_pct < 45.0 and game.economy.tokens_pct > 39.0, "Loss did not take tokens, left %.1f" % game.economy.tokens_pct)


func _loss_is_told_in_a_notice(game: Node) -> void:
	_ring(game, true)
	game.economy.tokens_pct = 50.0
	game.scam.duel.press()
	game.scam.duel.step(ScamDuel.PLAY_S + 0.1)
	_check(game.hud._notice_text.begins_with("Скаммер выманил у Оборбота ") and "Никита на Бронке" not in game.hud._notice_text, "Loss was not announced")


func _loss_never_goes_below_zero(game: Node) -> void:
	_ring(game, true)
	game.economy.tokens_pct = 2.0
	game.scam.duel.press()
	game.scam.duel.step(ScamDuel.PLAY_S + 0.1)
	_check(game.economy.tokens_pct == 0.0, "Tokens did not stop at zero")


func _key_z_costs_nothing(game: Node) -> void:
	_ring(game, true)
	var before: Array[float] = [game.economy.rubles, game.economy.tokens_pct]
	await _tap("radio_no")
	_check(game.scam.duel == null and game.economy.rubles == before[0] and before[1] - game.economy.tokens_pct < 0.1, "Ignoring was not free")


func _no_call_without_the_visor(game: Node) -> void:
	_quietly(game)
	game._set_vr_visor(false, false)
	game.scam.wait = 0.0
	await _frames()
	_check(game.scam.duel == null, "Scammer called a bare head")


func _visor_off_cancels_the_fight(game: Node) -> void:
	_ring(game, true)
	game.scam.duel.press()
	var before: float = game.economy.tokens_pct
	await _tap("toggle_vr_visor")
	_check(game.scam.duel == null and before - game.economy.tokens_pct < EconomyState.LINE_TOKENS + 0.1, "Visor off did not cancel the fight for free")


func _crash_cancels_the_fight(game: Node) -> void:
	_ring(game, true)
	game.scam.duel.press()
	game._on_crash(TruckController.CRASH_JOLT + 1.0)
	_check(game.scam.duel == null, "Crash did not cancel the fight")


func _menu_postpones_the_call(game: Node) -> void:
	_quietly(game)
	game.dispatch_ui.set_open(true)
	game.scam.wait = 0.0
	await _frames()
	_check(game.scam.duel == null, "Scammer called into the dispatch screen")
	game.dispatch_ui.set_open(false)


func _fine_postpones_the_call(game: Node) -> void:
	_quietly(game)
	game.scam.wait = 0.0
	game._on_speeding_ticket("Пост", 90.0, 350)
	await _frames()
	_check(game.scam.duel == null, "Scammer called during a fine")


func _tenth_ban_earns_a_medal(game: Node) -> void:
	_ring(game, true)
	game.scam.banned = ScamRadio.MEDAL_BANS - 1
	_win(game.scam.duel)
	_check(game.achievements.is_unlocked("white_hat"), "Tenth ban did not earn the medal")


func _ban_count_survives_a_save(game: Node) -> void:
	var path := "user://scam-%d.json" % randi()
	game.scam.banned = 4
	game.save_progress(path)
	game.scam.banned = 0
	game.load_progress(path)
	_check(game.scam.banned == 4, "Ban count was not restored")
	var legacy := CareerManager.new()
	legacy.from_save_dict(JSON.parse_string(JSON.stringify({"owned_upgrades": ["ram_8gb"]})))
	_check(not legacy.has_upgrade("antiscam") and legacy.has_upgrade("ram_8gb"), "Old save without antiscam did not load")
	legacy.free()


func _offer_line_follows_antiscam_and_width(game: Node) -> void:
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	var rng := RandomNumberGenerator.new()
	var blind := ScamDuel.new(0, rng, "«Тест»", false)
	var armed := ScamDuel.new(0, rng, "«Тест»", true)
	var blind_panel := ScamPanel.new(view, blind)
	var armed_panel := ScamPanel.new(view, armed)
	var full := blind_panel._offer_line(600.0)
	var tight := blind_panel._offer_line(308.0)
	_check(full == "[Y] Ответить наугад · 50 на 50  ·  [Z] Не связываться", "Blind offer text differs")
	_check(not tight.is_empty() and view.body_font.get_string_size(tight, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x <= 308.0, "Blind offer does not fit a narrow panel")
	_check(armed_panel._offer_line(308.0) == "[Y] Принять бой  ·  [Z] Не связываться", "Antiscam offer text differs")
	view.free()


func _nothing_at_the_bottom_intersects(game: Node) -> void:
	game.hud.show_quote("Миха", "Вот же ж радар на дамбе, Оборбот! Где твоё предупреждение было, пока я разгонялся под горку?!")
	for index in 4:
		game.hud.add_chat_message("Никита Конкин", "Связь на канале, слышу тебя через раз %d" % index)
	game.hud.interaction_hint = "ТЗК «Нева-Ойл» · Нажмите E, чтобы зарядить электромобиль"
	game.hud.webcam = true
	_ring(game)
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	var clashes: Array[String] = []
	for screen: Vector2 in SCREENS:
		view.size = screen
		var places := {
			"scam": view.scammer_rect(), "hint": view.interaction_rect(), "subtitles": view.subtitle_rect(),
			"chat": view.chat_rect(), "webcam": view.webcam_rect(), "speedometer": view.speedometer_rect(),
		}
		var names := places.keys()
		for first in names.size():
			for second in range(first + 1, names.size()):
				if [names[first], names[second]] != ["subtitles", "speedometer"] and places[names[first]].intersects(places[names[second]]):
					clashes.append("%s/%s at %d" % [names[first], names[second], screen.x])
	_check(clashes.is_empty(), "Layout did not stay apart: %s" % [clashes])


func _quietly(game: Node) -> void:
	game.scam.cancel()
	game.scam.wait = 1000.0
	game._set_vr_visor(true, false)
	game.economy.tokens_pct = 60.0


func _ring(game: Node, antiscam: bool = true) -> void:
	_quietly(game)
	_set_antiscam(game, antiscam)
	game.scam.ring(antiscam)


func _set_antiscam(game: Node, owned: bool) -> void:
	if owned and not game.career.has_upgrade("antiscam"):
		game.career.owned_upgrades.append("antiscam")
	elif not owned:
		game.career.owned_upgrades.erase("antiscam")


func _visit_workshop(game: Node, site: String) -> void:
	game.truck.global_position = game.world.poi_position(site)
	game.truck.linear_velocity = Vector3.ZERO
	game.truck.speed_kmh = 0.0
	game.dispatch_ui.set_open(true)
	game.dispatch_ui._select_tab(1)
	game.dispatch_ui._refresh()
	await process_frame
	await process_frame


func _upgrade_button(game: Node, caption: String) -> Button:
	for button: Button in game.dispatch_ui._rows.find_children("*", "Button", true, false):
		if button.text == caption and not button.is_queued_for_deletion():
			return button
	return null


func _win(duel: ScamDuel) -> void:
	duel.press()
	for turn in 3:
		for tick in 4000:
			if duel.marker() >= duel.band().x and duel.marker() <= duel.band().y:
				break
			duel.step(0.001)
		duel.press()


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
