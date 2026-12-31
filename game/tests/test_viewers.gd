extends SceneTree
## Проверяет жителей в эфире: команды, защиту, голосование и настройку.

const Viewers := preload("res://scripts/viewers.gd")

var failures := 0
var game: Node
var viewers: Node


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_audience_is_off_until_chosen()
	_choice_is_remembered()
	_menu_selects_the_audience()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.process_mode = Node.PROCESS_MODE_DISABLED
	_off_lets_nothing_in()
	_off_opens_no_vote()
	_radio_command_reaches_channel_fifteen()
	_chatter_stays_out_and_is_counted()
	_author_waits_half_a_minute()
	_author_may_speak_again_later()
	_radio_keeps_six_seconds_between_residents()
	_long_queue_drops_the_oldest()
	_rude_line_is_dropped_silently()
	_quiet_mode_silences_residents()
	_rutube_joins_the_radio()
	_portraits_follow_the_author()
	_rutube_vote_reaches_the_ballot()
	_one_vote_per_author_is_applied_to_weather()
	_vote_opens_by_itself()
	_surprise_never_touches_cargo()
	_cargo_command_offers_one_order()
	_offer_survives_a_save()
	_police_report_names_a_post()
	_police_report_is_sometimes_wrong()
	_donation_feeds_oborbot()
	_donation_is_capped()
	_vote_panel_stays_clear()
	print("Viewers failures ", failures)
	quit(1 if failures else 0)


func _audience_is_off_until_chosen() -> void:
	_check(GraphicsSettings.new().audience == 0, "Audience is not off by default")


func _choice_is_remembered() -> void:
	var chosen := GraphicsSettings.new()
	chosen.audience = 2
	chosen.store()
	var restored := GraphicsSettings.new()
	restored.restore()
	_check(restored.audience == 2, "Choice was not remembered")
	chosen.audience = 0
	chosen.store()


func _menu_selects_the_audience() -> void:
	var settings := GraphicsSettings.new()
	var menu := GameMenu.new(settings)
	root.add_child(menu)
	menu.open(false, false)
	for button: Button in menu._items.get_children():
		if button.text.begins_with("Чат зрителей"):
			button.pressed.emit()
			break
	menu._link.text = "https://rutube.ru/channel/42"
	menu._connect_chat()
	_check(settings.audience == 0, "Invalid link changed the chat source")
	menu._link.text = "https://rutube.ru/live/video/a41c35d3e2beee77beb1064c666124d7/?test=1"
	menu._connect_chat()
	_check(settings.audience == 3 and settings.stream_id == "a41c35d3e2beee77beb1064c666124d7", "RUTUBE was not selected")
	for child in menu._items.get_children():
		if child is Button and child.text == "Имитация":
			child.pressed.emit()
			break
	paused = false
	_check(settings.audience == 1, "Menu did not switch the audience on")
	menu.free()


func _fresh(audience := 1) -> void:
	if viewers != null:
		viewers.free()
	var settings := GraphicsSettings.new()
	settings.audience = audience
	viewers = Viewers.new(game, settings)
	root.add_child(viewers)
	viewers.process_mode = Node.PROCESS_MODE_DISABLED
	game.hud._chat_messages.clear()


func _say(text: String, author := "UC-1", kind := "text", amount := 0.0) -> void:
	viewers.receive({"id": author, "name": "Вася", "text": text, "kind": kind, "amount": amount, "currency": "RUB"})


func _heard() -> Array:
	return game.hud._chat_messages.map(func(message: Dictionary) -> String: return message.text)


func _off_lets_nothing_in() -> void:
	_fresh(0)
	_say("!рация привет")
	_say("!груз", "UC-2")
	viewers.step(10.0)
	_check(_heard().is_empty() and viewers.messages == 0, "Switched off audience did not stay out")


func _off_opens_no_vote() -> void:
	_fresh(0)
	viewers.open_vote()
	_check(not viewers.vote.is_open(), "Switched off audience did not stay without a vote")


func _radio_command_reaches_channel_fifteen() -> void:
	_fresh()
	_say("!рация на дамбе метёт")
	viewers.step(0.1)
	_check(game.hud._chat_messages[0].speaker == Resident.new("UC-1", "Вася").label and _heard() == ["на дамбе метёт"], "Resident did not speak on the radio")


func _chatter_stays_out_and_is_counted() -> void:
	_fresh()
	_say("просто болтаю")
	viewers.step(0.1)
	_check(_heard().is_empty() and viewers.messages == 1, "Chatter was not only counted")


func _author_waits_half_a_minute() -> void:
	_fresh()
	_say("!рация раз")
	viewers.step(10.0)
	_say("!рация два")
	viewers.step(10.0)
	_check(_heard() == ["раз"], "Cooldown did not hold the author")


func _author_may_speak_again_later() -> void:
	_fresh()
	_say("!рация раз")
	viewers.step(31.0)
	_say("!рация два")
	viewers.step(10.0)
	_check(_heard() == ["раз", "два"], "Cooldown did not end")


func _radio_keeps_six_seconds_between_residents() -> void:
	_fresh()
	_say("!рация раз", "a")
	_say("!рация два", "b")
	viewers.step(0.1)
	viewers.step(5.0)
	_check(_heard() == ["раз"], "Radio did not keep the pause")


func _long_queue_drops_the_oldest() -> void:
	_fresh()
	for i in 9:
		_say("!рация номер %d" % i, str(i))
	viewers.step(0.1)
	_check(_heard() == ["номер %d" % (9 - Viewers.QUEUE_LIMIT)], "Oldest line was not dropped")


func _rude_line_is_dropped_silently() -> void:
	_fresh()
	_say("!рация х у й")
	viewers.step(0.1)
	_check(_heard().is_empty(), "Rude line was not dropped")


func _quiet_mode_silences_residents() -> void:
	_fresh()
	game.truck.oborbot.set_quiet(true)
	_say("!рация тсс")
	viewers.step(0.1)
	game.truck.oborbot.set_quiet(false)
	_check(_heard().is_empty(), "Residents did not stay silent")


func _rutube_joins_the_radio() -> void:
	_fresh()
	var chat := preload("res://scripts/rutube_chat.gd").new("")
	viewers.source = chat
	game.hud.add_chat_message("Миха", "Приём")
	var row := {"sent":Time.get_unix_time_from_system(), "id":"65", "author":"44", "name":"Вера", "text":"Слышу"}
	for line in chat.read([row, row]):
		viewers.receive(line)
	viewers.step(0.1)
	viewers.step(7.0)
	viewers.source = null
	chat.free()
	_check(_heard() == ["Приём", "Слышу"], "RUTUBE did not join the radio exactly once")


func _portraits_follow_the_author() -> void:
	_fresh()
	var photo := {"texture": GradientTexture1D.new()}
	var url := "https://pic.rtbcdn.ru/user/42/portrait.jpg"
	game.hud._portraits[url] = photo
	game.hud.add_chat_message("RUTUBE · ЭФИР · Вера", "Привет", 12.0, Journal.VIEWERS, {"author":"17", "url":url})
	game.hud.add_chat_message("RUTUBE · ЭФИР · Вера", "Привет", 12.0, Journal.VIEWERS, {"author":"29", "url":""})
	var cards: Array = game.hud._chat_messages
	_check(cards.size() == 2 and cards[0].photo.texture == photo.texture and cards[1].photo.is_empty(), "Different viewers with the same name did not keep separate portraits")


func _rutube_vote_reaches_the_ballot() -> void:
	_fresh()
	var chat := preload("res://scripts/rutube_chat.gd").new("")
	viewers.open_vote()
	var row := {"sent":Time.get_unix_time_from_system(), "id":"45", "author":"32", "name":"Миша", "text":"!голос 2"}
	for line in chat.read([row, row]):
		viewers.receive(line)
	chat.free()
	_check(viewers.vote.count(2) == 1 and viewers.messages == 1, "RUTUBE did not deliver exactly one vote")


func _one_vote_per_author_is_applied_to_weather() -> void:
	_fresh()
	game.weather.set_blizzard(false)
	viewers.open_vote()
	_say("!голос 2", "a")
	_say("!голос 1", "a")
	_say("!голос 1", "b")
	viewers.step(46.0)
	_check(game.weather.is_blizzard(), "Winning choice did not bring the blizzard")


func _vote_opens_by_itself() -> void:
	_fresh()
	viewers.step(Viewers.VOTE_PAUSE_S.y + 1.0)
	_check(viewers.vote.is_open(), "Vote did not open in time")


func _surprise_never_touches_cargo() -> void:
	_fresh()
	game.career.cargo_integrity = 80.0
	var rubles: float = game.economy.rubles
	for i in 30:
		viewers.surprise()
	_check(game.career.cargo_integrity == 80.0 and game.economy.rubles >= rubles, "Surprise did not spare the cargo and money")


func _cargo_command_offers_one_order() -> void:
	_fresh()
	_say("!груз", "a")
	_say("!груз", "b")
	var offers: Array = game.career.generated_contracts.filter(func(job: Dictionary) -> bool: return job.get("viewer", false))
	_check(offers.size() == 1 and offers[0].title.contains(Resident.new("a", "Вася").call_sign), "Exactly one named order was not offered")


func _offer_survives_a_save() -> void:
	var restored := CareerManager.new()
	restored.from_save_dict(JSON.parse_string(JSON.stringify(game.career.to_save_dict())))
	_check(restored.generated_contracts.any(func(job: Dictionary) -> bool: return job.get("viewer", false)), "Order did not survive a save")
	restored.free()


func _police_report_names_a_post() -> void:
	_fresh()
	game.truck.global_position = game.world.poi_position("dam_dps_post")
	var truthful: String = viewers.police_report(1.0)
	_check(truthful.contains("Пост ДПС"), "Nearby patrol was not named")


func _police_report_is_sometimes_wrong() -> void:
	_fresh()
	game.truck.global_position = game.world.poi_position("dam_dps_post")
	_check(not viewers.police_report(0.0).contains("Пост ДПС"), "Mistaken report was not possible")


func _donation_feeds_oborbot() -> void:
	_fresh()
	game.economy.tokens_pct = 10.0
	_say("держи", "a", "donation", 100.0)
	viewers.step(0.1)
	_check(is_equal_approx(game.economy.tokens_pct, 15.0) and _heard().size() == 1, "Donation did not feed Oborbot with thanks")


func _donation_is_capped() -> void:
	_fresh()
	game.economy.tokens_pct = 10.0
	_say("", "a", "donation", 1000000.0)
	_check(is_equal_approx(game.economy.tokens_pct, 10.0 + Viewers.DONATION_CAP), "Donation was not capped")


func _vote_panel_stays_clear() -> void:
	_fresh()
	var view := HudController.HudView.new()
	view.hud = game.hud
	root.add_child(view)
	game.hud.webcam = true
	var hits := [Vector2(1920, 1080), Vector2(1600, 900), Vector2(1280, 720)].filter(func(screen: Vector2) -> bool:
		view.size = screen
		var panel: Rect2 = viewers.panel.rect(screen)
		var minimap := Rect2(screen.x - 232.0, 14.0, 214.0, 282.0)
		var chat := Rect2(screen.x - 420.0, screen.y - 300.0, 402.0, 264.0)
		return [minimap, chat, view.webcam_rect(), view.scammer_rect()].any(panel.intersects) or not Rect2(Vector2.ZERO, screen).encloses(panel))
	_check(hits.is_empty(), "Panel did not stay clear at %s" % [hits])
	view.free()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
