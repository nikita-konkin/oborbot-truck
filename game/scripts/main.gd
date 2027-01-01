extends Node3D
## main.gd wires the economy, full Neva Bay world, truck, detachable trailer,
## winch, procedural audio, career/contracts/18:00 City Hall, dispatch UI,
## AI traffic, DPS radar patrol, wheel snow effects, tactical map, Oborbot and HUD.

const Races := preload("res://scripts/race_session.gd")
const Touch := preload("res://scripts/touch_controls.gd")
var races: Races
var touch_mode := Touch.available()
var touch: Touch
var economy: EconomyState = null
var world: WorldBuilder = null
var truck: TruckController = null
var trailer: TrailerController = null
var winch: WinchController = null
var audio: AudioController = null
var career: CareerManager = null
var achievements: Achievements = null
var drift_scorer: DriftScorer = null
var story: StoryDirector = null
var _rollaway := preload("res://scripts/rollaway.gd").new()
var cargo: CargoVisualizer = null
var landmarks: LandmarkBuilder = null
var road_infra: RoadInfrastructure = null
var scenery: Scenery = null
var hell_shortcut: HellShortcut = null
var rivals: RivalEvents = null
var weather: WeatherSystem = null
var mikha: MikhaDialogue = null
var radio_contacts: RadioContacts = null
var route_planner: RoutePlanner = null
var save_manager: SaveManager = null
var traffic: TrafficManager = null
var haulage: Haulage = null
var dps: DpsPatrol = null
var wheel_effects: WheelEffects = null
var hud: HudController = null
var map_overlay: MapOverlay = null
const SNOW_FUEL := 1.5
const SNOW_WARNING_M := 0.5
const CITY_GRACE_S := 4.0
const CITY_GATE_M := 45.0
const ADVERT := "Продаю грузовик из Огайо. Объявление читай, торга нет"
const FINE_HOLD_S := 12.0
const Workshop := preload("res://scripts/workshop.gd")
const PhotoSession := preload("res://scripts/photo_session.gd")
const Haulage := preload("res://scripts/haulage.gd")
const FreightRouter := preload("res://scripts/freight_router.gd")
const GnssDisruptor := preload("res://scripts/gnss_disruptor.gd")
var _yard: Node3D
var workshop: Workshop
var _leaving_workshop := false
var dispatch_ui: DispatchUI = null
var journal_ui: JournalUI = null

var _stream_mode: bool = false
var _debug_fleet_unlocked: bool = false
var _service := false
const Handbook := preload("res://scripts/handbook.gd")
var _lesson := 0
var _delay := 2.0
var _vr_visor_enabled: bool = true
var _capture_mode: bool = false
var menu: GameMenu = null
var ending: Node = null
var save_notice := ""
var _save_locked := false
var _off_map := false
var _crash_cooldown := 0.0
var autopilot: Node = null
var fuel_stop: RefCounted = null
var boris: RefCounted = null
var passenger: RefCounted = null
var _blinded := false
var _tired := false
var _snow_warned := false
var _city_left := CITY_GRACE_S
var perimeter: CityPerimeter = null
static var _fresh_start := false
var _save_queued: bool = false
var _waypoint_source: String = "none"
var _tod_accum: float = 0.0
var _zsd_exited_gate: int = -1
var _zsd_gate_prompt_cooldown: float = 0.0
var _last_route_origin: Vector3 = Vector3(1e9, 0.0, 1e9)
var _last_route_zsd: bool = false
var _last_target_poi: String = ""
var _last_wp_active: bool = false
var _last_wp_pos: Vector3 = Vector3.ZERO
var scam := ScamRadio.new()
var gnss := GnssDisruptor.new()
var _signal_explained := false
var _backed := -2
var _rose_timer: float = 0.0
var _vladimir_radio_timer: float = 35.0
var _english_timer := randf_range(120.0, 240.0)
var _client_jolt_cooldown: float = 0.0
var _sanya_reply_done: bool = false
var _turbo_voiced: bool = false
var _vehicle_audio_initialized: bool = false

const WAKE_M := 230.0
const RELEASES := {
	"jammed": "Глушилка рядом, Оборбот не видит дороги · веди сам",
	"elsewhere": "Боря привёз не туда · руль у тебя, маршрут на карте прежний",
}
const SCAM_LOSSES: Array[String] = [
	"Виноват, Миха: поверил, что это проверка квоты. Больше такого в логах не будет",
	"Он сказал «срочно», и я отдал токены. Запиши: на «срочно» не отвечать",
	"Развели меня, как стажёра. Токены ушли, осадок в кэше остался",
]
const VIEWER_DONATIONS: Array[String] = [
	"ЗИЛ боком по заливу — легенда! Держи на токены Оборботу!",
	"Залетел с 8-й площадки, угол просто космос, не сбавляй!",
	"Миха, аккуратнее на льду — кидаю на солярку и квоту ЭЛТ!",
	"Лучший ночной стрим подсети 120.24, жми на все деньги!",
	"Оборбот, не падай в Q4 — зрители докинули токенов!",
]


func _ready() -> void:
	get_window().title = GameMenu.TITLE
	var drain := preload("res://scripts/gpu_drain.gd").new(get_tree())
	if OS.has_feature("mobile"):
		drain.open()
	economy = EconomyState.new()
	save_manager = SaveManager.new()
	mikha = MikhaDialogue.new()
	radio_contacts = RadioContacts.new()

	var paths := TrafficManager.TRAFFIC_MODELS.map(func(model: Dictionary) -> String: return model.path)
	var truck_path := String(TruckController.VEHICLES[0].path)
	if not (truck_path in paths):
		paths.append(truck_path)
	for path: String in paths:
		ResourceLoader.load_threaded_request(path)
	world = WorldBuilder.new()
	world.name = "World"
	add_child(world)
	var _models := paths.map(ResourceLoader.load_threaded_get)

	route_planner = RoutePlanner.new()
	route_planner.build_graph(world)
	world.raise_banks(route_planner.links())

	landmarks = LandmarkBuilder.new()
	landmarks.name = "Landmarks"
	add_child(landmarks)
	landmarks.build_all(world)

	road_infra = RoadInfrastructure.new()
	road_infra.name = "RoadInfrastructure"
	add_child(road_infra)
	road_infra.build_all(world)

	scenery = Scenery.new()
	add_child(scenery)
	scenery.build(world)

	perimeter = CityPerimeter.new()
	perimeter.name = "CityPerimeter"
	add_child(perimeter)
	perimeter.build(world)

	hell_shortcut = HellShortcut.new()
	hell_shortcut.name = "HellShortcut"
	add_child(hell_shortcut)
	hell_shortcut.build_all(world)

	rivals = RivalEvents.new()
	rivals.name = "RivalEvents"
	add_child(rivals)
	rivals.build_rivals(world)

	weather = WeatherSystem.new()
	weather.name = "WeatherSystem"
	add_child(weather)

	audio = AudioController.new()
	audio.name = "Audio"
	add_child(audio)
	audio.speech_started.connect(_on_speech_started)

	winch = WinchController.new()
	winch.name = "Winch"
	add_child(winch)

	career = CareerManager.new()
	career.name = "Career"
	add_child(career)
	career.road_distance = _road_distance

	achievements = Achievements.new()
	drift_scorer = DriftScorer.new()
	drift_scorer.recharge = economy.replenish

	story = StoryDirector.new()
	story.name = "Story"
	add_child(story)
	story.stranded = rivals.stranded_id
	story.refusal = func(mission: Dictionary) -> String: return career.refusal(mission, truck.current_vehicle_index, truck.trailer_coupled)
	story.cargo_refused.connect(func(reason: String) -> void: hud.show_notice("ГРУЗ НЕ ПОМЕСТИТСЯ", reason, 7.0))
	rivals.busy = story.busy_ids.bind(career)

	truck = TruckController.new()
	truck.name = "Truck"
	truck.world = world
	truck.economy = economy
	add_child(truck)
	truck.global_position = world.spawn_pos
	truck.global_rotation = Vector3(0.0, _yaw_toward(Vector3(83.0, 0.0, 133.0) - world.spawn_pos), 0.0)
	world.follow_target = truck

	cargo = CargoVisualizer.new()
	cargo.name = "CargoVisualizer"
	truck.add_child(cargo)

	traffic = TrafficManager.new()
	traffic.name = "Traffic"
	traffic.world = world
	traffic.player = truck
	add_child(traffic)

	haulage = Haulage.new(career, world.poi_position, FreightRouter.new(world))
	haulage.name = "Haulage"
	add_child(haulage)
	haulage.hire(rivals, traffic)

	dps = DpsPatrol.new()
	dps.name = "DpsPatrol"
	dps.world = world
	dps.player = truck
	dps.economy = economy
	add_child(dps)

	wheel_effects = WheelEffects.new()
	wheel_effects.name = "WheelEffects"
	wheel_effects.truck = truck
	wheel_effects.world = world
	add_child(wheel_effects)

	hud = HudController.new()
	hud.name = "HUD"
	hud.touch_mode = touch_mode
	hud.truck = truck
	hud.economy = economy
	hud.scam = scam
	scam.called.connect(_on_scam_called)
	scam.won.connect(_on_scam_won)
	scam.lost.connect(_on_scam_lost)
	hud.world = world
	hud.career = career
	hud.story = story
	hud.weather = weather
	hud.rivals = rivals
	hud.traffic = traffic
	hud.drift_scorer = drift_scorer
	add_child(hud)

	journal_ui = JournalUI.new()
	journal_ui.name = "JournalUI"
	journal_ui.touch_mode = touch_mode
	journal_ui.journal = hud.journal
	add_child(journal_ui)
	journal_ui.closed.connect(_sync_modal_state)

	map_overlay = MapOverlay.new()
	map_overlay.name = "MapOverlay"
	map_overlay.touch_mode = touch_mode
	map_overlay.autopilot_requested.connect(func():
		map_overlay.set_open(false)
		_sync_modal_state()
		_toggle_autopilot())
	rivals.player = truck
	map_overlay.world = world
	map_overlay.truck = truck
	map_overlay.traffic = traffic
	map_overlay.rivals = rivals
	map_overlay.hell_shortcut = hell_shortcut
	add_child(map_overlay)
	hud.map_overlay = map_overlay
	for courier in world.couriers:
		courier.claimed.connect(_stash)
	autopilot = preload("res://scripts/autopilot.gd").new(world, truck, route_planner, _other_vehicles, _boris_goal)
	autopilot.released.connect(_on_autopilot_released)
	add_child(autopilot)
	fuel_stop = preload("res://scripts/fuel_stop.gd").new(world, route_planner, economy)
	boris = preload("res://scripts/boris.gd").new(world, route_planner)
	passenger = preload("res://scripts/passenger.gd").new()

	dispatch_ui = DispatchUI.new()
	dispatch_ui.name = "DispatchUI"
	dispatch_ui.touch_mode = touch_mode
	dispatch_ui.career = career
	dispatch_ui.achievements = achievements
	dispatch_ui.story = story
	dispatch_ui.truck = truck
	dispatch_ui.economy = economy
	dispatch_ui.audio = audio
	dispatch_ui.audio_settings_changed.connect(_queue_save)
	add_child(dispatch_ui)

	truck.vehicle_select_guard = _prepare_switch
	truck.vehicle_changed.connect(_on_vehicle_changed)
	truck.vehicle_locked_attempted.connect(_on_vehicle_locked)
	truck.reset_requested.connect(_on_reset_requested)
	truck.horn_honked.connect(_on_horn_honked)
	truck.cab_switch_toggled.connect(_on_cab_switch_toggled)
	achievements.medal_unlocked.connect(_on_medal_unlocked)
	drift_scorer.stream_banked.connect(_on_stream_banked)
	drift_scorer.near_miss_scored.connect(_on_near_miss_scored)
	drift_scorer.drift_busted.connect(_on_drift_busted)
	career.contract_accepted.connect(_on_contract_accepted)
	career.contract_loaded.connect(_on_contract_loaded)
	career.contract_completed.connect(_on_contract_completed)
	career.contract_abandoned.connect(_on_contract_abandoned)
	career.contract_expired.connect(_on_contract_expired)
	career.rival_race_finished.connect(_on_rival_race_finished)
	career.daily_tally_announced.connect(_on_daily_tally)
	career.vehicle_purchased.connect(_on_vehicle_purchased)
	career.vehicle_repaired.connect(_on_vehicle_repaired)
	career.upgrade_purchased.connect(_on_upgrade_purchased)
	career.zsd_toll_charged.connect(_on_zsd_toll_charged)
	career.leader_dethroned.connect(_on_leader_dethroned)
	dispatch_ui.save_requested.connect(_on_manual_save)
	dispatch_ui.replay_requested.connect(_replay)
	dispatch_ui.replay_cancelled.connect(story.cancel_replay)
	dispatch_ui.workshop_requested.connect(_open_workshop)
	dispatch_ui.debug_fleet_toggled.connect(_on_debug_fleet_toggled)
	dispatch_ui.vehicle_selected.connect(_on_dispatch_vehicle_selected)
	dispatch_ui.garage_changed.connect(_garage_changed)
	dispatch_ui.depot_requested.connect(_route_to_depot)
	map_overlay.waypoint_changed.connect(_on_waypoint_changed)
	map_overlay.layers_changed.connect(_queue_save)
	map_overlay.restriction = _travel_obstacle
	map_overlay.travel_requested.connect(_travel)
	map_overlay.teleport_requested.connect(_on_map_teleport_requested)
	weather.weather_changed.connect(_on_weather_changed)
	weather.thin_ice_entered.connect(_on_thin_ice_entered)
	weather.thin_ice_breakthrough.connect(_on_thin_ice_breakthrough)
	rivals.sos_announced.connect(_on_rival_sos)
	rivals.sos_expired.connect(_recover_colleague)
	rivals.sos_completed.connect(_on_rival_helped)
	rivals.rival_rammed.connect(_on_rival_rammed)
	hell_shortcut.shortcut_entered.connect(_on_hell_shortcut_entered)
	traffic.traffic_bumped.connect(_on_traffic_bumped)
	story.mission_started.connect(_on_story_started)
	story.mission_stage_changed.connect(_on_story_stage_changed)
	story.mission_completed.connect(_on_story_completed)
	story.replay_finished.connect(_on_replay_finished)
	story.campaign_finished.connect(_on_campaign_finished)
	story.radio_message.connect(_on_quote)
	story.announcement.connect(_announce_story)
	story.transmission.connect(_on_story_voice_clip)
	story.tow_rescue_completed.connect(_on_tow_rescue)
	story.fuel_rescue_completed.connect(_on_fuel_rescue)
	dps.speeding_ticket.connect(_on_speeding_ticket)
	dps.sleeper_ticket.connect(_on_sleeper_ticket)
	dps.contraband_scanned.connect(_on_contraband_scanned)
	career.oborbot_learned.connect(_on_oborbot_learned)

	races = Races.new(self)
	add_child(races)
	var user_args := OS.get_cmdline_user_args()
	_capture_mode = PhotoSession.SESSIONS.keys().any(func(flag: String) -> bool: return flag in user_args)
	if touch_mode:
		touch = Touch.new(self)
		touch.name = "TouchControls"
		add_child(touch)
		for panel: CanvasLayer in [map_overlay, dispatch_ui, journal_ui]:
			panel.visibility_changed.connect(_sync_modal_state)
	_on_vehicle_changed(0)
	if not _capture_mode:
		_check_save()
	if _capture_mode or not load_progress():
		story.start_next_mission(truck.global_position, world, career.day_number)
	_vehicle_audio_initialized = true

	if not _capture_mode:
		_yard = preload("res://scripts/depot_yard.gd").new()
		add_child(_yard)
		_yard.setup(world, truck, career)

	if _capture_mode:
		var session := PhotoSession.new(self)
		add_child(session)
		session.shoot(user_args)
	elif get_tree().current_scene == self:
		_build_menu()
	else:
		call_deferred("_play_startup_voice")
	if not save_notice.is_empty():
		hud.show_notice("СОХРАНЕНИЕ", save_notice, 14.0)
	if OS.has_feature("mobile"):
		drain.close()


func _check_save() -> void:
	if not save_manager.prepare():
		_save_locked = true
		save_notice = "Не удалось перенести сохранение, исходный файл сохранён, запись отключена"
		return
	match save_manager.health():
		"newer":
			_save_locked = true
			save_notice = "Сохранение создано в более новой версии игры, запись отключена"
		"backup":
			save_notice = "Сохранение повреждено, загружена его резервная копия"
		"broken":
			var kept := save_manager.set_aside()
			_save_locked = kept.is_empty()
			save_notice = "Сохранение повреждено и недоступно, прогресс этой игры не запишется" if _save_locked else "Сохранение повреждено, начата новая игра. Старый файл оставлен как %s" % kept


func _build_menu() -> void:
	var settings := GraphicsSettings.new()
	settings.restore()
	settings.apply(get_viewport(), world)
	for channel: String in settings.volumes:
		audio.set_channel_volume(channel, settings.volumes[channel])
	menu = GameMenu.new(settings)
	menu.name = "GameMenu"
	menu.touch_mode = touch_mode
	menu.audio = audio
	menu.quiet = _quiet
	menu.quiet_requested.connect(_toggle_quiet)
	menu.silence = func() -> bool: return scam.silence
	menu.silence_requested.connect(_toggle_scam_silence)
	menu.journal_requested.connect(_on_menu_journal)
	menu.service_requested.connect(_toggle_service)
	add_child(menu)
	menu.visibility_changed.connect(_cursor)
	menu.save_requested.connect(_on_menu_save)
	menu.graphics_changed.connect(func(): settings.apply(get_viewport(), world))
	menu.graphics_changed.connect(func(): hud.webcam = settings.webcam)
	hud.webcam = settings.webcam
	menu.new_game_requested.connect(_on_new_game)
	menu.quit_requested.connect(_on_quit)
	var viewers := preload("res://scripts/viewers.gd").new(self, settings)
	add_child(viewers)
	menu.audience = viewers.status
	menu.audience_changed.connect(viewers.apply)
	ending = preload("res://scripts/ending.gd").new(menu, story, world, hud)
	ending.chosen.connect(_on_ending_chosen)
	if audio != null:
		ending.told.connect(audio.narrate)
	add_child(ending)
	if _fresh_start:
		_fresh_start = false
		call_deferred("_play_startup_voice")
		return
	menu.resumed.connect(_play_startup_voice, CONNECT_ONE_SHOT)
	menu.open(true, save_manager.has_save(), save_notice)
	var ignition := preload("res://scripts/ignition.gd").new()
	ignition.touch_mode = touch_mode
	menu.add_child(ignition)


func _on_menu_save() -> void:
	menu.announce("Прогресс сохранён" if save_progress() else "Сохранить не удалось")


func _on_menu_journal() -> void:
	if journal_ui != null:
		journal_ui.set_open(true)
	if menu != null:
		menu.close()
	_sync_modal_state()


func _on_new_game() -> void:
	if _save_locked:
		menu.announce(save_notice)
		return
	if save_manager.has_save() and save_manager.set_aside().is_empty():
		menu.announce("Не удалось отложить текущее сохранение, новая игра не начата")
		return
	_save_locked = true
	_fresh_start = true
	menu.loading()
	for frame in 2:
		await get_tree().process_frame
	get_tree().paused = false
	get_tree().reload_current_scene()


func _on_quit() -> void:
	if not _save_locked and not save_progress():
		menu.announce("Сохранить не удалось, игра не закрыта")
		return
	get_tree().quit()


func _cursor() -> void:
	if is_instance_valid(touch):
		touch.sync()
	if not is_inside_tree() or not is_instance_valid(menu) or not is_instance_valid(truck) or DisplayServer.get_name() == "headless":
		return
	var driving := get_window().has_focus() and not is_modal_open() and races.phase in ["", "drive"]
	if not driving:
		truck.release_look()
	var mode := Input.MOUSE_MODE_CAPTURED if driving and not touch_mode else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode


func _exit_tree() -> void:
	if is_instance_valid(menu) and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED] and is_instance_valid(touch):
		touch.release()
		truck.clear_inputs()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_instance_valid(menu) and is_instance_valid(truck):
		truck.release_look()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif what == NOTIFICATION_WM_WINDOW_FOCUS_IN:
		_cursor()
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED] and not _capture_mode:
		save_progress()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and touch_mode and is_inside_tree() and Engine.get_process_frames() - _backed > 1:
		_backed = Engine.get_process_frames()
		back()


func back() -> void:
	var event := InputEventAction.new()
	event.action = &"ui_cancel"
	event.pressed = true
	get_viewport().push_input(event, true)


func _unhandled_input(event: InputEvent) -> void:
	if touch_mode and event is InputEventAction and event.is_action_pressed("ui_cancel"):
		if races.phase != "":
			races.command(&"ui_cancel")
		elif journal_ui.is_open():
			journal_ui.set_open(false)
		elif dispatch_ui.is_open():
			dispatch_ui.set_open(false)
		elif map_overlay.is_open():
			map_overlay.set_open(false)
		elif menu != null:
			menu.open(false, save_manager.has_save())
		get_viewport().set_input_as_handled()
		return
	if races.phase == "" and menu != null and event.is_action_pressed("ui_cancel") and not is_modal_open():
		get_viewport().set_input_as_handled()
		menu.open(false, save_manager.has_save())


func _road_distance(from_id: String, to_id: String) -> float:
	return RoutePlanner.route_length_m(route_planner.compute_route(world.poi_position(from_id), world.poi_position(to_id)))


func _brief(delta: float) -> void:
	if _lesson >= Handbook.INTRO.size() or _quiet() or scam.duel != null or not truck.oborbot.is_powered:
		return
	_delay -= delta
	if _delay > 0.0:
		return
	var line: Array = Handbook.INTRO[_lesson]
	hud.add_chat_message(line[0], line[1], 12.0)
	_lesson += 1
	_delay = 10.0


func _play_startup_voice() -> void:
	if story.current_mission_idx == 0 and _vr_visor_enabled and not _quiet() and truck.oborbot != null and truck.oborbot.is_powered:
		var question := "Я ещё с места не тронулся, а ты уже тратишь токены. Ты там чего считаешь?"
		var answer := "А кто тебе карту на стекле рисует? Я. И каждый поворот за наши токены. Хочешь сэкономить — подними визор."
		if audio.enqueue_voice("mikha", "visor_quota", false, 0.0, "", "Миха", question, answer, true):
			return
	_mikha_say("startup", 0.0)


func _mikha_say(event_key: String, cooldown_s: float = 14.0) -> void:
	if mikha == null:
		return
	var oborbot_online := truck != null and truck.oborbot != null and truck.oborbot.is_powered
	var important := event_key in ["thin_ice_sink", "thin_ice_crack", "fuel_low", "dps_fine", "contract_completed"]
	if _quiet():
		if oborbot_online and event_key in OborbotController.URGENT:
			for line: Dictionary in mikha.pick_exchange(event_key, true, _stream_mode, cooldown_s).slice(1):
				_on_quote(line.speaker, line.text)
		return
	if not oborbot_online or audio == null:
		var exchange := mikha.pick_exchange(event_key, oborbot_online, _stream_mode, cooldown_s)
		if not exchange.is_empty():
			if audio == null or oborbot_online or audio.get_voice_stream("mikha", "solo_" + event_key, false) == null:
				_on_quote("Миха", exchange[0].text)
			else:
				audio.enqueue_voice("mikha", "solo_" + event_key, false, 0.0, "", "Миха", exchange[0].text, "", important)
		return
	audio.play_dialogue(event_key, _stream_mode, cooldown_s, important)


func _pay_for_line(speaker: String) -> void:
	if speaker == "Оборбот" and truck.oborbot != null and truck.oborbot.is_powered:
		economy.utter(truck.oborbot.ram_upgrade_installed)


func _contact_say(id: String, event: String, important: bool = false) -> void:
	var first := radio_contacts.line(id, event)
	if audio == null or _capture_mode:
		_on_quote(radio_contacts.label(id), first.text)
	else:
		audio.play_take(id, event, radio_contacts.label(id), first, _stream_mode, 14.0, "", important)


func _answer_sanya() -> void:
	if _sanya_reply_done or truck.oborbot == null or not truck.oborbot.is_powered:
		return
	_sanya_reply_done = true
	var text := radio_contacts.oborbot_reply()
	if _quiet() or audio == null or not audio.enqueue_voice("oborbot", "reply_accept", false, 12.0, "", "Оборбот", text, "", true):
		_on_quote("Оборбот", text)


func _step_radio_contacts(delta: float) -> void:
	if story == null or truck.oborbot == null:
		return
	_vladimir_radio_timer = maxf(0.0, _vladimir_radio_timer - delta)
	if _vladimir_radio_timer > 0.0 or not truck.oborbot.is_powered or _quiet() or truck.speed_kmh < 8.0:
		return
	if story.mission_stage != "IDLE" or (ending != null and ending.pending()) or is_modal_open() or scam.duel != null or _capture_mode:
		return
	_contact_say("vladimir", "debate")
	_vladimir_radio_timer = randf_range(240.0, 360.0)


func _step_english(delta: float) -> void:
	_english_timer = maxf(0.0, _english_timer - delta)
	if _english_timer > 0.0 or _quiet() or truck.speed_kmh < 8.0 or is_modal_open() or scam.duel != null or _capture_mode:
		return
	if audio == null or audio.speaking():
		return
	_mikha_say("english", 0.0)
	_english_timer = randf_range(300.0, 540.0)


func _step_client_jolt(delta: float) -> void:
	_client_jolt_cooldown = maxf(0.0, _client_jolt_cooldown - delta)
	if career.contract_stage != "DELIVERY" or career.active_contract.get("client_id", "") != "sanya" or truck.last_jolt < 9.5 or _client_jolt_cooldown > 0.0:
		return
	_client_jolt_cooldown = 18.0
	_contact_say("sanya", "jolt", true)


func _on_speech_started(speaker: String, text: String, duration: float) -> void:
	_pay_for_line(speaker)
	if speaker == "Оборбот" and truck != null and truck.oborbot != null:
		truck.oborbot.turn_to_driver(duration)
	if hud != null and not text.is_empty():
		var sos := rivals.get_active_sos_info() if rivals != null else {}
		if not sos.is_empty() and speaker == String(sos.driver):
			hud.add_chat_message(speaker, text, minf(duration + 0.45, 4.0))
		else:
			hud.show_quote(speaker, text, duration + 0.45)


func _on_waypoint_changed(active: bool, _pos: Vector3) -> void:
	_waypoint_source = "manual" if active else "none"
	_refresh_routes(true)


func _travel_obstacle() -> String:
	if not career.has_upgrade("autopilot"):
		return "Для быстрой поездки купите автопилот в гараже"
	if not career.active_contract.is_empty() or story.has_order() or cargo.is_loaded():
		return "Быстрая поездка доступна после завершения заказа"
	if races.phase != "":
		return "Сначала завершите заезд"
	return ""


func _travel(town: String) -> void:
	if not map_overlay.is_open() or not map_overlay.travelling or not MapOverlay.TOWNS.has(town) or not _travel_obstacle().is_empty():
		return
	var hub := world.poi_position(MapOverlay.TOWNS[town])
	var road := world.road_clearance_info(hub.x, hub.z)
	var at: Vector2 = road.nearest
	var spot := Vector3(at.x, world.sample_height(at.x, at.y) + 0.4, at.y)
	if world.is_city(spot) or not world.interior.has_point(at) or world.is_built(spot):
		return
	_arrive(spot, _yaw_toward(Vector3(road.tangent.x, 0, road.tangent.y)))
	hud.show_notice("БЫСТРАЯ ПОЕЗДКА", town, 3.5)
	_queue_save()


func _on_map_teleport_requested(pos: Vector3) -> void:
	if not _service or not map_overlay.is_open() or not map_overlay.test_teleport_mode or races.phase != "":
		return
	if not world.interior.has_point(Vector2(pos.x, pos.z)) or world.is_city(pos):
		map_overlay.reject("Телепорт недоступен за границей карты и в закрытом городе")
		return
	var spot := world.above_ground(pos, 0.4)
	if spot.y > 0.55 and pos not in races.starts:
		var road := world.nearest_road_point(pos)
		if Vector2(road.x - pos.x, road.z - pos.z).length() <= 75.0:
			spot = world.above_ground(road, 0.4)
	spot = world.free_spot(spot)
	if world.is_city(spot) or not world.interior.has_point(Vector2(spot.x, spot.z)) or world.is_built(spot):
		map_overlay.reject("Нет свободного места для машины · выберите точку рядом")
		return
	_arrive(spot, truck.global_rotation.y)
	hud.show_notice("ТЕСТОВЫЙ ТЕЛЕПОРТ", "%d, %d м" % [roundi(spot.x), roundi(spot.z)], 3.5)


func _arrive(spot: Vector3, yaw: float) -> void:
	relocate_truck(spot, yaw)
	map_overlay.set_open(false)
	_sync_modal_state()
	_refresh_routes(true)
	if audio != null:
		audio.play_switch_click()


func _route_access() -> bool:
	if story != null and story.crossing == "dam_dps_post":
		return false
	return world.is_zsd_open() or (career != null and career.can_use_zsd())


func _refresh_routes(force: bool = false) -> void:
	if route_planner == null or map_overlay == null or truck == null or world == null:
		return
	var origin := truck.global_position
	var allow_zsd := _route_access()
	var target_poi := ""
	var target_label := ""
	if career != null and not career.active_contract.is_empty():
		target_poi = career.active_target_poi()
		target_label = "ПОГРУЗКА" if career.contract_stage == "PICKUP" else "ВЫГРУЗКА"
	elif story != null and not story.active_target_poi().is_empty():
		target_poi = story.active_target_poi()
		target_label = "СЮЖЕТ · ПОГРУЗКА" if story.mission_stage == "TO_PICKUP" else "СЮЖЕТ · ЦЕЛЬ"
	var wp_active := map_overlay.has_waypoint
	var wp_pos := map_overlay.waypoint_pos

	var moved_far := Vector2(origin.x - _last_route_origin.x, origin.z - _last_route_origin.z).length() > 35.0
	if not force and not moved_far and allow_zsd == _last_route_zsd and target_poi == _last_target_poi and wp_active == _last_wp_active and wp_pos.is_equal_approx(_last_wp_pos):
		return
	_last_route_origin = origin
	_last_route_zsd = allow_zsd
	_last_target_poi = target_poi
	_last_wp_active = wp_active
	_last_wp_pos = wp_pos

	if not target_poi.is_empty() and world.pois.has(target_poi):
		if target_poi == "kronstadt":
			target_label += " · гараж .122"
		var t_pos := world.poi_position(target_poi)
		if target_poi == "zsd_span":
			t_pos.y = world.viaduct.deck()
			target_label = "ПРОЕЗД ПО ЗСД"
		elif story != null and story.mission_stage == "TO_LAKHTA":
			target_label = "МЭРИЯ · КПП ЛАХТА"
		elif story != null and story.mission_stage == "SIGNAL":
			target_label = "СИГНАЛ · " + String(world.pois[target_poi].name).get_slice(" · ", 0)
		var t_route := route_planner.compute_route(origin, t_pos, allow_zsd)
		map_overlay.set_target_route(true, t_pos, t_route, target_label)
	else:
		map_overlay.set_target_route(false, Vector3.ZERO, PackedVector2Array(), "")

	if wp_active:
		var s_route := route_planner.compute_route(origin, wp_pos, allow_zsd)
		map_overlay.set_selected_route(s_route)
	else:
		map_overlay.set_selected_route(PackedVector2Array())


func _apply_upgrades() -> void:
	if career == null:
		return
	if truck != null:
		career.tuning_vehicle = truck.current_vehicle_index
		truck.apply_tuning(career.fitted())
		truck.has_dflash_turbo = career.has_upgrade("dflash_turbo")
		truck.set_roof_lightbar(career.has_upgrade("roof_lightbar"))
		truck.wear_optics(_vr_visor_enabled, career.has_upgrade("vr_optics"))
		if truck.oborbot != null:
			truck.oborbot.ram_upgrade_installed = career.has_upgrade("ram_8gb")
	if winch != null:
		winch.set_heavy_upgrade(career.has_upgrade("heavy_winch"))


func _set_vr_visor(enabled: bool, announce: bool = true) -> void:
	_vr_visor_enabled = enabled
	if truck != null and career != null:
		truck.wear_optics(enabled, career.has_upgrade("vr_optics"))
	if hud != null:
		hud.vr_visor_enabled = enabled
		if enabled and announce:
			hud.trigger_visor_boot()
			hud.show_notice("ОРБИТА-ВР", "Визор тратит токены Оборбота · X — снять шлем", 4.0)
	if rivals != null:
		rivals.set_vr_ar_visible(enabled)
	if traffic != null:
		traffic.set_vr_ar_visible(enabled)
	if world != null:
		for rover in world.get_rover_agents():
			rover.set_vr_ar_visible(enabled)
	if announce:
		if audio != null:
			audio.play_switch_click()
		_mikha_say("vr_visor_on" if enabled else "vr_visor_off", 2.0)


func _on_vehicle_changed(_index: int) -> void:
	_rollaway = preload("res://scripts/rollaway.gd").new()
	if not _capture_mode and _vehicle_audio_initialized and audio != null:
		audio.play_cab_door()
	if audio != null:
		audio.set_vehicle(_index, not _capture_mode and _vehicle_audio_initialized)
	_apply_upgrades()
	if weather != null:
		weather.reset_hazards()
	if hud != null:
		hud.oborbot = truck.oborbot
	if truck.oborbot != null and not truck.oborbot.event_spoken.is_connected(_on_oborbot_event):
		truck.oborbot.event_spoken.connect(_on_oborbot_event)
	if winch != null and winch.is_attached:
		winch.detach(truck)
	if truck.has_fifth_wheel():
		_ensure_trailer()
		trailer.set_active(true)
		trailer.couple_to(truck)
	elif trailer != null:
		trailer.set_active(false)
	if cargo != null:
		cargo.refresh_for_vehicle(truck)


func _on_cab_switch_toggled(_kind: String) -> void:
	if audio != null:
		audio.play_switch_click()


func _on_reset_requested() -> void:
	if races.phase != "":
		races.reset()
		return
	if _service:
		var start_yaw := _yaw_toward(Vector3(83.0, 0.0, 133.0) - world.spawn_pos)
		relocate_truck(world.spawn_pos, start_yaw)


func relocate_truck(pos: Vector3, yaw: float) -> void:
	_rollaway = preload("res://scripts/rollaway.gd").new()
	if _off_map:
		_off_map = false
		truck.freeze = false
		hud.interaction_hint = ""
	if autopilot != null:
		autopilot.release()
	if audio != null:
		audio.reset_motion()
	if winch != null and winch.is_attached:
		winch.detach(truck)
	if weather != null:
		weather.reset_hazards()
	if wheel_effects != null:
		wheel_effects.clear_tracks()
	var was_coupled := trailer != null and trailer.is_coupled
	if was_coupled:
		trailer.uncouple()
	var berth: Transform3D = world.banks.berth(pos, yaw)
	truck.teleport(berth.origin, berth.basis.get_euler().y)
	if was_coupled and truck.has_fifth_wheel():
		trailer.couple_to(truck)


func _recover_to_road(location: Vector3) -> void:
	var road := world.nearest_road_point(location)
	var lane := world.road_clearance_info(road.x, road.z)
	var direction := Vector3(lane.tangent.x, 0, lane.tangent.y)
	if not world.interior.has_point(Vector2(road.x, road.z) + lane.tangent * 18):
		direction = -direction
	relocate_truck(road + Vector3.UP * 0.4, _yaw_toward(direction))


func _begin_map_edge_return() -> void:
	_off_map = true
	truck.freeze = true
	hud.interaction_hint = "Нажмите H, чтобы венуться"
	achievements.unlock("world_edge")


func _ensure_trailer() -> void:
	if trailer == null:
		trailer = TrailerController.new()
		trailer.name = "Trailer"
		add_child(trailer)
	_sync_trailer()
	if map_overlay != null:
		map_overlay.trailer = trailer


func _sync_trailer() -> void:
	if trailer != null:
		var kind = career.active_contract.get("trailer_kind", "curtain")
		trailer.fit(kind if kind in CareerManager.FREIGHT else "curtain")


func _quiet() -> bool:
	return truck != null and truck.oborbot != null and truck.oborbot.quiet


func _set_quiet(enabled: bool) -> void:
	if truck.oborbot == null:
		return
	truck.oborbot.set_quiet(enabled)
	_queue_save()


func _toggle_quiet() -> void:
	_set_quiet(not _quiet())
	if truck.oborbot != null:
		truck.oborbot.say("quiet_on" if _quiet() else "quiet_off")
	hud.show_notice("ТИХИЙ РЕЖИМ", "Оборбот всё делает молча · 9 вернёт голос" if _quiet() else "Выключен · Оборбот снова разговаривает", 4.0)


func _toggle_scam_silence() -> void:
	scam.silence = not scam.silence
	hud.show_notice("РЕЖИМ ТИШИНЫ", "Скаммеры тихо висят в углу · Y ответить, Z сброс" if scam.silence else "Выключен · скаммеры звонят как раньше", 4.0)
	_queue_save()


func _on_quote(speaker: String, text: String) -> void:
	if not _quiet():
		_pay_for_line(speaker)
	if hud != null:
		hud.show_quote(speaker, text)


func _on_oborbot_event(key: String) -> void:
	if key == "watchdog_reboot":
		_mikha_say(key, 12.0)
		return
	if key == "q4_glitch":
		_offend(["karpyza", "sharynin"].pick_random(), 3, "Оборбот в режиме Q4 съязвил в общей рации")
	var pair: Dictionary = OborbotController.QUOTES.get(key, {})
	var text := String(pair.get("stream" if _stream_mode else "authentic", ""))
	var suffix := "_low" if economy != null and economy.tokens_pct < 35.0 else ""
	if _quiet() or audio == null or audio.get_voice_stream("oborbot", key, _stream_mode, suffix) == null:
		_on_quote("Оборбот", text)
	else:
		var warning := key == "rollaway"
		var spoken := audio.play_take("oborbot", key, "Оборбот", {"text": pair.authentic, "safe": pair.stream}, _stream_mode, 0.0 if warning else 12.0, suffix, warning)
		if warning and not spoken:
			_on_quote("Оборбот", text)


func _on_contract_accepted(contract: Dictionary) -> void:
	_sync_trailer()
	_recover_colleague(String(contract.get("rival_race_id", "")))
	if cargo != null:
		cargo.clear_cargo(truck)
	if audio != null:
		audio.play_switch_click()
	hud.show_notice("РЕЙС ПРИНЯТ", "Поезжай на погрузку (< 15 км/ч) · %s" % String(contract.title))
	if contract.get("contested", false):
		hud.show_notice("ЗАКАЗ ПЕРЕХВАТЫВАЮТ", "%s едет за тем же грузом · второму достанется половина оплаты" % career.rival_name(contract.rival_race_id), 7.0)
	_queue_save()
	var client_id := String(contract.get("client_id", ""))
	if not client_id.is_empty():
		_contact_say(client_id, "accept", true)
		if client_id == "sanya":
			_answer_sanya()
	_mikha_say("contract_accepted", 4.0)
	_refresh_routes(true)


func _on_contract_loaded(contract: Dictionary, cargo_kind: String, weight_kg: float) -> void:
	if cargo != null:
		cargo.set_cargo(cargo_kind, weight_kg, truck)
	if audio != null:
		audio.play_switch_click()
	hud.show_notice("ГРУЗ ЗАГРУЖЕН", "%s · %d кг · вези на выгрузку" % [String(contract.title), int(weight_kg)])
	passenger.depart()
	_queue_save()
	_mikha_say("contract_loaded", 4.0)
	_refresh_routes(true)


func _on_horn_honked() -> void:
	if audio != null:
		audio.play_horn()
	if achievements != null:
		achievements.unlock("air_horn")
	_mikha_say("horn", 25.0)


func _on_medal_unlocked(id: String, title: String, desc: String) -> void:
	if hud != null:
		hud.show_medal(title, desc, id)
	if audio != null:
		audio.play_cash_payout()
	_queue_save()


func _on_stream_banked(points: int, rubles_bonus: int, tokens_bonus: float, combo: float, is_record: bool, peak_viewers: int) -> void:
	if economy != null:
		economy.rubles += float(rubles_bonus)
	if audio != null:
		audio.play_cash_payout()
	if truck != null and truck.oborbot != null and points >= 400:
		truck.oborbot.set_happy_burst(6.0)
	if points >= 1500 and achievements != null:
		achievements.unlock("drift_king")
	if points >= 450 or is_record:
		var rec_tag := " · РЕКОРД!" if is_record else ""
		var gain := " · %s токенов" % economy.bonus(tokens_bonus) if tokens_bonus > 0.0 else ""
		hud.show_notice("ЭФИР 8 ПЛОЩАДОК · %d зрит. (×%.1f)" % [peak_viewers, combo], "+%d хайп · +%d ₽%s%s" % [points, rubles_bonus, gain, rec_tag], 4.8)
		var plat := DriftScorer.PLATFORMS[points % DriftScorer.PLATFORMS.size()]
		var msg := VIEWER_DONATIONS[(points / 7) % VIEWER_DONATIONS.size()]
		hud.add_chat_message("%s · Донат +%d ₽" % [plat, rubles_bonus], msg, 15.0, Journal.VIEWERS)
		_mikha_say("drift_bank", 22.0)
	_queue_save()


func _on_near_miss_scored(_points: int, _combo: float) -> void:
	_mikha_say("near_miss_stream", 24.0)


func _on_drift_busted(lost_points: int) -> void:
	if lost_points >= 400:
		_mikha_say("drift_bust", 18.0)


func _on_contract_completed(contract: Dictionary, payout: int, rating_gain: float) -> void:
	_sync_trailer()
	if cargo != null:
		cargo.clear_cargo(truck)
	if audio != null:
		audio.play_cash_payout()
	hud.show_notice("РЕЙС ЗАКРЫТ", "%s · +%d ₽ · рейтинг +%.3f" % [String(contract.title), payout, rating_gain])
	if float(contract.get("speed_bonus_pct", 0.0)) > 0.0:
		hud.show_notice("РЕЙС ЗАКРЫТ", "+%d ₽ · доехали за %d с из %d, премия +%d%% · рейтинг +%.3f" % [payout, contract.time_used_s, contract.time_limit_s, roundi(contract.speed_bonus_pct * 100.0), rating_gain], 7.0)
	if truck.oborbot != null:
		truck.oborbot.set_happy_burst(12.0)
	if achievements != null and bool(contract.get("contraband", false)):
		achievements.unlock("contraband_diploma")
	var client_id := String(contract.get("client_id", ""))
	if not client_id.is_empty():
		_contact_say(client_id, "intact" if float(contract.get("cargo_integrity", 100.0)) >= RadioContacts.INTACT_PCT else "damaged", true)
	_reward_passenger()
	_mikha_say("contract_completed", 4.0)
	_refresh_routes(true)
	_queue_save()


func _on_contract_abandoned(_contract: Dictionary) -> void:
	_sync_trailer()
	if cargo != null:
		cargo.clear_cargo(truck)
	_refresh_routes(true)
	_queue_save()


func _on_contract_expired(contract: Dictionary) -> void:
	if cargo != null:
		cargo.clear_cargo(truck)
	hud.show_notice("РЕЙС ПРОСРОЧЕН", "%s — таймер истёк" % String(contract.title), 6.0)
	_refresh_routes(true)


func _on_rival_race_finished(contract: Dictionary, player_won: bool, rival_name: String) -> void:
	var msg := "Победа в гонке против %s! (+45%% бонус)" % rival_name if player_won else "%s пришёл к выгрузке раньше" % rival_name
	hud.show_notice("ГОНКА 4 ТК", msg, 6.5)
	_mikha_say("rival_race_win" if player_won else "rival_race_loss", 4.0)
	if player_won:
		_offend(String(contract.rival_race_id), 5, "проиграл гонку за заказ")


func _offend(id: String, amount: int, reason: String) -> void:
	story.add_reputation(id, -amount)
	hud.add_chat_message(career.rival_name(id), "%s · отношения −%d (сейчас %+d)" % [reason, amount, story.get_reputation(id)], 12.0)
	_queue_save()


func _on_rival_rammed(id: String, _driver: String) -> void:
	_offend(id, 10, "ты задел его машину" if id != "galina" else "ты задел её машину")


func _on_leader_dethroned(id: String) -> void:
	_offend(id, 10, "потерял первое место в сводке Мэрии")


func _on_contraband_scanned(post_name: String, passed_corridor: bool, fine: int) -> void:
	if audio != null and not passed_corridor:
		audio.play_dps_siren(dps.post_position())
	if passed_corridor:
		hud.show_notice("ЗЕЛЁНЫЙ КОРИДОР ТОП-1", "%s · пропуск без досмотра!" % post_name, 6.0)
		_mikha_say("contraband_corridor", 8.0)
	else:
		if career != null:
			career.confiscate_contraband_bonus()
		scam.defer(FINE_HOLD_S)
		hud.show_notice("ДОСМОТР ДПС", "%s · серый груз! −%d ₽ и штраф к премии" % [post_name, fine], 7.0)
		_mikha_say("contraband_caught", 8.0)
		_queue_save()


func _replay(index: int) -> void:
	if not career.active_contract.is_empty() or cargo.is_loaded() or races.phase != "":
		hud.show_notice("ПОВТОР НЕДОСТУПЕН", "Сначала заверши текущий рейс или гонку")
		return
	if story.replay(index, truck.global_position, world, career.day_number):
		dispatch_ui.set_open(false)
		_sync_modal_state()


func _on_replay_finished(mission: Dictionary, completed: bool) -> void:
	cargo.clear_cargo(truck)
	if autopilot.engaged:
		autopilot.release()
	if not completed:
		dispatch_ui.set_open(false)
		_sync_modal_state()
	var title := "ПОВТОР ЗАВЕРШЁН" if completed else "ПОВТОР ОТМЕНЁН"
	hud.show_notice(title, "Мэрия ждёт у КПП «Лахта»" if story.mission_stage == "TO_LAKHTA" else mission.title)
	_refresh_routes(true)
	_queue_save()


func _on_story_started(mission: Dictionary) -> void:
	if story.replaying():
		if autopilot.engaged:
			autopilot.release()
		map_overlay.clear_waypoint()
		_waypoint_source = "none"
	else:
		_recover_colleague(mission.contact_id)
	if story.mission_stage == "LOADED" and cargo != null:
		cargo.set_cargo(String(mission.cargo_kind), float(mission.weight_kg), truck)
		passenger.depart()
	hud.show_notice("ПОВТОР" if story.replaying() else "СЮЖЕТ %d/%d" % [mission.index, StoryDirector.MISSIONS.size()], String(mission.title))
	_refresh_routes(true)
	_queue_save()


func _on_story_stage_changed(mission: Dictionary, stage: String) -> void:
	if stage == "SIGNAL":
		if story.signal_stop == "chernaya_rechka":
			cargo.clear_cargo(truck)
			hud.show_notice("АНТЕННА В ЭФИРЕ", "Проверь приём на ходу в Чёрной Речке и Арфе", 10.0)
		else:
			hud.show_notice("ЧЁРНАЯ РЕЧКА · ПРИЁМ ЧИСТЫЙ", "За АЗС №42 сверни к Арфе. Ищи светящиеся струны", 10.0)
		_refresh_routes(true)
	if stage in ["CROSSING", "PASSED"]:
		var route := "Дальше к гаражу в Сестрорецке"
		if stage == "CROSSING":
			route = "Через шлюз ЗСД · " + career.zsd_pass_label() if story.crossing == "zsd_span" else "Объезд через Бронку, С-1 и пост ДПС на дамбе"
		hud.show_notice("СВЕТ ДЛЯ РИФА", route, 9.0)
		_refresh_routes(true)
	if stage == "LOADED":
		passenger.depart()
		if cargo != null:
			cargo.set_cargo(String(mission.cargo_kind), float(mission.weight_kg), truck)
		if audio != null:
			audio.play_switch_click()
		hud.show_notice("ГРУЗ ЗАГРУЖЕН", String(mission.title))
		_refresh_routes(true)
	_queue_save()


func _on_story_completed(mission: Dictionary, payout: int) -> void:
	if cargo != null:
		cargo.clear_cargo(truck)
	if audio != null:
		audio.play_cash_payout()
	if story.mission_stage == "TO_LAKHTA":
		hud.show_notice("ЕЛ-000007 ДОСТАВЛЕН · +%d ₽" % payout, "Вызов из мэрии · следуй к КПП «Лахта»", 11.0)
		if ending != null:
			ending.schedule()
	else:
		var next := StoryDirector.MISSIONS[story.current_mission_idx]
		var need := " · " + String(next.truck_class) + " класс" if next.has("truck_class") else ""
		hud.show_notice("СЮЖЕТ %d/%d · +%d ₽" % [mission.index, StoryDirector.MISSIONS.size(), payout], "U — %s%s" % [next.title, need], 8.0)
		if mission.get("id") == "m07_bronka_servers" and not career.has_upgrade("gnss_filter"):
			_announce_story.call_deferred("konkin", "gnss_shop", "Никита Конкин", "Глушат GPS и ГЛОНАСС. У меня в Бронке есть фильтр для Оборбота за 2 400 ₽.")
	races.refresh()
	_reward_passenger()
	if truck.oborbot != null:
		truck.oborbot.set_happy_burst(12.0)
	if career.post_ad(story.current_mission_idx):
		_yard.refresh()
		get_tree().create_timer(9.0).timeout.connect(_announce_ad)
	_refresh_routes(true)
	_queue_save()


func _reward_passenger() -> void:
	if passenger.rested():
		achievements.unlock("hands_off")


func _announce_ad() -> void:
	hud.show_notice("ОБЪЯВЛЕНИЕ · АМЕРИКАНСКИЙ ДЕД", "Chevrolet COE 1941 года, %d ₽ · J → Гараж" % career.vehicle_price(CareerManager.AD_MODEL), 9.0)
	if audio == null or not audio.enqueue_voice("grandfather", "advert", false, 0.0, "", "Американский дед", ADVERT, "", true):
		_on_quote("Американский дед", ADVERT)


func _on_campaign_finished(total_earnings: int) -> void:
	var result := "До курантов успели!" if story.delivery_day < StoryDirector.NEW_YEAR_DAY else "Доставлено после курантов"
	hud.show_notice("КПП «ЛАХТА»", "%s · За %d рейсов %d ₽" % [result, StoryDirector.MISSIONS.size(), total_earnings], 8.0)
	_refresh_routes(true)
	if ending != null:
		ending.offer()
	_queue_save()


func _on_ending_chosen(_kind: String) -> void:
	achievements.unlock("lights_behind_the_gate")
	_queue_save()


func _can_select_vehicle(index: int) -> bool:
	return _debug_fleet_unlocked or career == null or career.is_vehicle_unlocked(index)


func _prepare_switch(index: int) -> bool:
	if races.phase != "":
		return false
	if _debug_fleet_unlocked:
		return true
	for id in career.vehicles:
		if career.vehicles[id].model == index and dispatch_ui.prepare(id):
			_garage_changed()
			return true
	return false


func _route_to_depot(site: String) -> void:
	if site not in DispatchUI.WORKSHOP_SITES or not world.pois.has(site):
		return
	var destination := world.kronstadt_service_position() if site == "kronstadt" else world.poi_position(site)
	map_overlay.set_waypoint(destination)
	dispatch_ui.set_open(false)
	_sync_modal_state()
	hud.show_notice("МАРШРУТ", DispatchUI.POI_NAMES[site] + (" · на площадке нажми E" if site == "kronstadt" else " · у ворот нажми J"))


func _garage_changed() -> void:
	if _yard != null:
		_yard.refresh()
	_queue_save()


func _on_vehicle_locked(index: int) -> void:
	if career.is_vehicle_unlocked(index):
		hud.show_notice("СТОЯНКА", "Остановись у мастерской, где оставил машину · J → Гараж")
		return
	var title := String(TruckController.VEHICLES[index].name) if index >= 0 and index < TruckController.VEHICLES.size() else "Авто"
	var price := career.vehicle_price(index) if career != null else 0
	hud.show_notice("ГАРАЖ", "%s не куплен (%d ₽) · J → Гараж" % [title, price])


func _on_vehicle_purchased(_index: int, _price: int) -> void:
	_queue_save()


func _on_dispatch_vehicle_selected(_index: int) -> void:
	_garage_changed()


func _on_vehicle_repaired(_cost: int) -> void:
	_queue_save()


func _on_upgrade_purchased(id: String, _price: int) -> void:
	_apply_upgrades()
	if id == "kaspersky_2033":
		if achievements != null:
			achievements.unlock("kaspersky_2033")
		_mikha_say("kaspersky_2033", 4.0)
	else:
		_mikha_say("upgrade_bought", 3.0)
	_queue_save()


func _on_weather_changed(new_state: String, intensity: float) -> void:
	hud.show_notice("ПОГОДА", new_state)
	if intensity <= 0.1 and achievements != null:
		achievements.unlock("big_trouble")
	_mikha_say("blizzard_start" if intensity > 0.5 else "blizzard_clear", 10.0)


func _on_thin_ice_entered() -> void:
	if audio != null:
		audio.play_ice_crack(false)
	# A slow truck can sink within 1.5 s. Leave room for the rescue call.
	if truck.speed_kmh >= 42.0:
		_mikha_say("thin_ice_crack", 25.0)
	elif truck.oborbot != null:
		truck.oborbot.say_event("thin_ice", 25.0)


func _on_thin_ice_breakthrough(_severity: float) -> void:
	if audio != null:
		audio.play_ice_crack()
	hud.show_notice("ТОНКИЙ ЛЁД", "Машина проседает! Цепляй лебёдку (G/V) или зови тягач (H)")
	_mikha_say("thin_ice_sink", 10.0)


func _announce_story(speaker_id: String, clip: String, speaker: String, text: String) -> void:
	if _capture_mode or audio == null or (_quiet() and speaker_id == "oborbot") or not audio.enqueue_voice(speaker_id, clip, false, 0.0, "", speaker, text, "", true):
		_on_quote(speaker, text)


func _on_story_voice_clip(speaker_id: String, clip_id: String, speaker: String, text: String) -> void:
	if _capture_mode or audio == null:
		_on_quote(speaker, text)
		return
	var important := not clip_id.begins_with("chatter_")
	if speaker_id == "mikha" and truck.oborbot != null and truck.oborbot.is_powered:
		if not _quiet():
			audio.play_dialogue(clip_id, _stream_mode, 4.0, true)
			return
		var exchange := mikha.pick_exchange(clip_id, true, _stream_mode, 0.0)
		if not exchange.is_empty():
			text = exchange[0].text
			_on_quote(exchange[1].speaker, exchange[1].text)
	var suffix := "_low" if speaker_id == "oborbot" and economy.tokens_pct < 35.0 else ""
	if speaker_id == "oborbot" and _quiet() or audio.get_voice_stream(speaker_id, clip_id, _stream_mode, suffix) == null:
		_on_quote(speaker, text)
	else:
		audio.enqueue_voice(speaker_id, clip_id, _stream_mode, 4.0, suffix, speaker, text, "", important)


func _on_rival_sos(rival_id: String, driver_name: String, company: String, _pos: Vector3, prompt: String) -> void:
	if audio != null and not _capture_mode:
		audio.play_take(rival_id, "sos", driver_name, {"text": prompt, "safe": prompt}, _stream_mode, 4.0, "", true)
	else:
		hud.add_chat_message(driver_name, prompt, 4.0)
	hud.show_notice("SOS · %s" % driver_name, "%s просит помощи (подъедь и нажми E)" % company, 4.0)


func _on_rival_helped(_rival_id: String, driver_name: String, rep_gain: int, reward: int) -> void:
	if audio != null:
		audio.play_cash_payout()
	if map_overlay != null and _waypoint_source == "sos":
		map_overlay.clear_waypoint()
		_waypoint_source = "none"
	if achievements != null:
		achievements.unlock("brotherhood")
	hud.show_notice("ПОМОЩЬ НА ТРАССЕ", "%s снова в пути · +%d ₽ · репутация +%d" % [driver_name, reward, rep_gain], 4.0)
	_mikha_say("rival_helped", 4.0)
	_queue_save()


func _recover_colleague(id: String) -> void:
	if not rivals.recover(id):
		return
	if _waypoint_source == "sos":
		map_overlay.clear_waypoint()
		_waypoint_source = "none"
	hud.show_notice("SOS СНЯТ", "%s снова в пути · помог попутчик" % career.rival_name(id), 4.0)


func _on_hell_shortcut_entered() -> void:
	hud.show_notice("СРЕЗКА «ФИЛИАЛ АДА»", "Лесная просека Сестрорецк ↔ Зеленогорск · используй лебёдку G/V", 7.0)
	_mikha_say("hell_shortcut", 20.0)


func _on_traffic_bumped(jolt: float) -> void:
	if audio != null and jolt <= TruckController.CRASH_JOLT:
		audio.play_crash_bump(jolt)
	if drift_scorer != null:
		drift_scorer.bust_chain()
	_mikha_say("traffic_bump", 8.0)


func _on_crash(jolt: float) -> void:
	scam.cancel()
	if _crash_cooldown > 0.0:
		return
	_crash_cooldown = 1.0
	if audio != null:
		audio.play_crash_bump(jolt)
	var load_text := " · груз %d%%" % int(career.cargo_integrity) if career.contract_stage == "DELIVERY" else ""
	var pull_text := " · тяга %d%%" % roundi(career.hull_pull() * 100.0) if career.hull_pull() < 1.0 else ""
	hud.show_notice("УДАР", "Кузов %d%%%s%s" % [int(career.hull_health_pct), load_text, pull_text], 3.5)


func _on_zsd_toll_charged(fee: int, _tier: String) -> void:
	if audio != null:
		audio.play_switch_click()
	hud.show_notice("ШЛЮЗ ЗСД", "Проезд оплачен · −%d ₽ (шлагбаум открыт)" % fee)


func _on_manual_save() -> void:
	if save_progress():
		if audio != null:
			audio.play_switch_click()
		hud.show_notice("СОХРАНЕНИЕ", "Прогресс сохранён в " + SaveManager.DEFAULT_PATH)


func _toggle_service() -> void:
	_service = not _service
	map_overlay.testing_allowed = _service
	map_overlay.test_teleport_mode = false
	dispatch_ui.testing_allowed = _service
	_on_debug_fleet_toggled(_service)
	if menu != null:
		menu.announce("Тестовый режим включён  ·  F9 автопарк  ·  T на карте  ·  F6–F8 перенос  ·  F10 метель" if _service else "Тестовый режим выключен")


func _on_debug_fleet_toggled(enabled: bool) -> void:
	if enabled and not _service:
		return
	if not enabled and autopilot.engaged and not career.has_upgrade("autopilot"):
		autopilot.release()
	_debug_fleet_unlocked = enabled
	if dispatch_ui != null:
		dispatch_ui.debug_fleet_unlocked = enabled
	if not enabled and truck != null and career != null:
		var model := int(career.vehicles[career.active_id].model)
		if truck.current_vehicle_index != model:
			truck.setup_vehicle(model)
	if audio != null:
		audio.play_switch_click()
	hud.show_notice("АВТОПАРК", "Тест-режим всех машин: %s" % ("ВКЛ" if enabled else "ВЫКЛ"))


func _queue_save() -> void:
	if _capture_mode or _save_queued:
		return
	_save_queued = true
	call_deferred("_flush_save")


func _flush_save() -> void:
	_save_queued = false
	if not _capture_mode:
		save_progress()


func save_progress(path: String = SaveManager.DEFAULT_PATH) -> bool:
	if (_capture_mode or _save_locked) and path == SaveManager.DEFAULT_PATH:
		return false
	if save_manager == null or economy == null or career == null or story == null:
		return false
	career.vehicles[career.active_id].fuel = economy.fuel_pct
	var payload := {
		"economy": economy.to_save_dict(),
		"career": career.to_save_dict(),
		"story": story.to_save_dict(),
		"map_layers": map_overlay.layers.save(),
		"achievements": achievements.to_save_dict() if achievements != null else {},
		"drift": drift_scorer.to_save_dict() if drift_scorer != null else {},
		"audio": audio.to_save_dict() if audio != null else {},
		"vehicle_index": truck.current_vehicle_index if truck != null else 0,
		"truck_pos": [truck.global_position.x, truck.global_position.y, truck.global_position.z] if truck != null else [0.0, 0.0, 0.0],
		"truck_yaw": truck.global_rotation.y if truck != null else 0.0,
		"trailer_coupled": trailer != null and trailer.is_coupled,
		"oborbot_powered": truck.oborbot.is_powered if (truck != null and truck.oborbot != null) else true,
		"quiet_mode": _quiet(),
		"briefing": _lesson,
		"sanya_reply_done": _sanya_reply_done,
		"scam": scam.to_save_dict(),
		"journal": hud.journal.to_save_dict() if hud != null and hud.journal != null else {},
	}
	races.snapshot(payload)
	return save_manager.save_game(payload, path)


func load_progress(path: String = SaveManager.DEFAULT_PATH) -> bool:
	if save_manager == null:
		return false
	var data := save_manager.load_game(path)
	if data.is_empty():
		return false
	if data.has("economy") and data.economy is Dictionary:
		economy.from_save_dict(data.economy)
	if data.has("career") and data.career is Dictionary:
		career.from_save_dict(data.career)
	if data.has("story") and data.story is Dictionary:
		story.from_save_dict(data.story)
	_lesson = clampi(int(data.get("briefing", Handbook.INTRO.size())), 0, Handbook.INTRO.size())
	_delay = 6.0
	map_overlay.layers.restore(data.get("map_layers", {}))
	races.restore(data)
	career.post_ad(story.current_mission_idx)
	scam.from_save_dict(data.get("scam"))
	if hud != null and hud.journal != null:
		hud.journal.from_save_dict(data.get("journal"))
	if achievements != null and data.has("achievements") and data.achievements is Dictionary:
		achievements.from_save_dict(data.achievements)
	if drift_scorer != null and data.has("drift") and data.drift is Dictionary:
		drift_scorer.from_save_dict(data.drift)
	if audio != null and data.has("audio") and data.audio is Dictionary:
		audio.from_save_dict(data.audio)
	if story.has_order() and not career.active_contract.is_empty():
		career.abandon_contract()
	_stream_mode = story.stream_mode
	_sanya_reply_done = bool(data.get("sanya_reply_done", false))
	if _service:
		_toggle_service()
	_debug_fleet_unlocked = false
	if dispatch_ui != null:
		dispatch_ui.debug_fleet_unlocked = _debug_fleet_unlocked
	var saved_idx := int(data.get("vehicle_index", 0))
	if data.get("career") is Dictionary and not data.career.has("vehicles"):
		for id in career.vehicles:
			if career.vehicles[id].model == saved_idx:
				var hull := career.hull_health_pct
				var tires := career.tire_health_pct
				career.hull_health_pct = 100.0
				career.tire_health_pct = 100.0
				career.activate(id)
				career.hull_health_pct = hull
				career.tire_health_pct = tires
				break
	saved_idx = int(career.vehicles[career.active_id].model)
	if _yard != null:
		_yard.refresh()
	if truck != null:
		if saved_idx >= 0 and saved_idx < TruckController.VEHICLES.size() and _can_select_vehicle(saved_idx):
			truck.setup_vehicle(saved_idx)
		elif not _can_select_vehicle(truck.current_vehicle_index):
			truck.setup_vehicle(0)
		var pos_arr = data.get("truck_pos", [])
		if pos_arr is Array and pos_arr.size() == 3:
			var sp := Vector3(float(pos_arr[0]), float(pos_arr[1]), float(pos_arr[2]))
			if is_finite(sp.x) and is_finite(sp.y) and is_finite(sp.z):
				var sy := maxf(sp.y, world.sample_height(sp.x, sp.z) + 0.3) if world != null else sp.y
				relocate_truck(world.free_spot(Vector3(sp.x, sy, sp.z)), float(data.get("truck_yaw", 0.0)))
		if truck.has_fifth_wheel() and trailer != null:
			var want_coupled := bool(data.get("trailer_coupled", true))
			if want_coupled and not trailer.is_coupled:
				trailer.set_active(true)
				trailer.couple_to(truck)
			elif not want_coupled and trailer.is_coupled:
				trailer.uncouple()
		if truck.oborbot != null:
			truck.oborbot.set_quiet(data.get("quiet_mode") is bool and data.quiet_mode)
		if truck.oborbot != null and data.has("oborbot_powered"):
			var want_on := bool(data.get("oborbot_powered", true))
			if truck.oborbot.is_powered != want_on:
				truck.oborbot.toggle_power()
	if world != null:
		world.set_zsd_open(career.can_use_zsd())
	if landmarks != null:
		landmarks.set_zsd_gates_open(career.zsd_pass_tier == "FREE" or career.zsd_crossing_active)
	_apply_upgrades()
	if cargo != null and truck != null:
		cargo.clear_cargo(truck)
		if career.contract_stage == "DELIVERY" and not career.active_contract.is_empty():
			cargo.set_cargo(String(career.active_contract.get("cargo_kind", "crates")), float(career.active_contract.get("weight_kg", 1000.0)), truck)
		elif story.mission_stage == "LOADED" and not story.active_mission.is_empty():
			cargo.set_cargo(String(story.active_mission.get("cargo_kind", "crates")), float(story.active_mission.get("weight_kg", 1000.0)), truck)
	if map_overlay != null:
		map_overlay.clear_waypoint()
		_waypoint_source = "none"
	_refresh_routes(true)
	return true


func _on_tow_rescue(rescuer: String, cost: int, target_pos: Vector3) -> void:
	relocate_truck(target_pos, truck.global_rotation.y)
	if audio != null:
		audio.play_winch_click()
	var fee_text := "бесплатно (по-братски!)" if cost == 0 else "−%d ₽" % cost
	hud.show_notice("ЭВАКУАТОР", "%s · %s" % [rescuer, fee_text], 6.0)
	_queue_save()


func _on_fuel_rescue(rescuer: String, cost: int, restored_pct: float) -> void:
	if audio != null:
		audio.play_switch_click()
	if achievements != null:
		achievements.unlock("brake_test")
	var fee_text := "бесплатно (хороший рейтинг!)" if cost == 0 else "−%d ₽" % cost
	var kind := "заряд" if truck.is_electric else "топливо"
	hud.show_notice("ПОДВОЗ ТОПЛИВА", "%s · %s +%d%% · %s" % [rescuer, kind, int(restored_pct), fee_text], 6.5)
	if cost == 0 and (_stream_mode or rescuer != "Прекрасная Галина"):
		_mikha_say("fuel_rescue_free", 6.0)
	elif cost > 0 and not story.in_good_standing(career) and not story.friend_stranded():
		_mikha_say("fuel_rescue_paid", 6.0)
	_queue_save()


func _on_daily_tally(rank: int, _zsd_status: String, summary: String) -> void:
	if world != null:
		world.set_zsd_open(career.can_use_zsd())
	if landmarks != null:
		landmarks.set_zsd_gates_open(career.zsd_pass_tier == "FREE" or career.zsd_crossing_active)
	_apply_upgrades()
	if rank == 1 and achievements != null:
		achievements.unlock("king_of_bay")
	hud.show_notice("МЭРИЯ · 18:00", summary, 7.0)
	if career.can_use_zsd() and truck.oborbot != null:
		truck.oborbot.set_happy_burst(10.0)
		_mikha_say("zsd_open", 8.0)
	_refresh_routes(true)
	_queue_save()


func _camera_ticket() -> void:
	var speed := truck.speed_kmh
	var paid := dps.camera_fine(speed)
	if paid == 0:
		return
	var quip: String = ["Фото на память!", "Миха, улыбнись!", "Дорогой портрет, Миха!", "Снимок в семейный альбом!"].pick_random()
	hud.show_notice("КАМЕРА · −%d ₽" % paid, "%s  ·  %d км/ч при лимите %d" % [quip, ceili(speed), dps.speed_limit_kmh], 4.0)
	_queue_save()


func _on_speeding_ticket(post_name: String, speed_kmh: float, fine: int) -> void:
	if audio != null:
		audio.play_dps_siren(dps.post_position())
	scam.defer(FINE_HOLD_S)
	hud.show_notice("ШТРАФ ДПС", "%s · %.0f км/ч · −%d ₽" % [post_name, speed_kmh, fine])
	_mikha_say("dps_fine", 12.0)
	_queue_save()


func _on_sleeper_ticket(post_name: String, fine: int) -> void:
	passenger.ride(0.0, 0.0, true)
	scam.defer(FINE_HOLD_S)
	if audio != null:
		audio.play_dps_siren(dps.post_position())
	hud.show_notice("ШТРАФ ДПС", "%s · водитель спит, рулит телевизор · −%d ₽" % [post_name, fine], 6.0)
	truck.oborbot.say("dps_sleeper")
	_queue_save()


func is_modal_open() -> bool:
	return is_instance_valid(workshop) or (menu != null and menu.is_open()) or (map_overlay != null and map_overlay.is_open()) or (dispatch_ui != null and dispatch_ui.is_open()) or (journal_ui != null and journal_ui.is_open())


func _sync_modal_state() -> void:
	_cursor()
	var modal := is_modal_open()
	if truck != null:
		truck.controls_enabled = not modal
		if modal:
			truck.clear_inputs()


func _physics_process(delta: float) -> void:
	if truck == null or economy == null:
		return
	var location := truck.global_position
	if _off_map or truck.has_fallen_off_map():
		if not _off_map:
			_begin_map_edge_return()
		if Input.is_action_just_pressed("tow_rescue"):
			_recover_to_road(location)
			hud.show_notice("КРАЙ КАРТЫ", "Машина вернулась на дорогу", 3.0)
			_queue_save()
		return
	if not world.interior.has_point(Vector2(location.x, location.z)) or location.y < -4 and location.y < world.sample_height(location.x, location.z) - 4.0:
		_recover_to_road(location)
		hud.show_notice("ДОРОГА ЗАНЕСЕНА", "Миха вытащил машину на дорогу · груз на месте", 5.0)
		return
	var photographed := scenery.roadside.watch(delta, location + Vector3.UP * 1.4)
	if photographed and races.phase == "" and not _capture_mode and not is_modal_open():
		_camera_ticket()
	if races.phase != "":
		races.step(delta)
		_cursor()
		if races.phase == "drive":
			_guard_city(delta)
			_motion()
		return
	_sync_modal_state()
	if rivals != null:
		rivals.step(delta, _free_for_sos())
	if _leaving_workshop:
		_leaving_workshop = false
	else:
		_handle_main_input()
	if races.phase != "":
		return
	hud.interaction_hint = _interaction_hint()
	if is_instance_valid(workshop):
		return
	if is_modal_open():
		_step_autopilot(delta, true)
		if audio != null:
			audio.suspend_motion()
		return
	if menu != null and not _capture_mode:
		_brief(delta)
	var bumper := -truck.to_local(truck.get_front_bumper_global_position()).z
	for courier in world.couriers:
		if courier.hit(truck, bumper, economy):
			hud.show_notice("ШТРАФ", "Сбил Рыжика · −500 ₽", 5.0)
			truck.oborbot.say("rover_hit")
			_queue_save()
	_step_autopilot(delta, false)
	var driving: bool = (
		autopilot.engaged or winch.is_pulling or truck.is_handbraking or truck.is_burning_out
		or truck.throttle_load > 0.0 or Input.is_action_pressed("handbrake")
		or Input.is_action_pressed("brake_reverse") or Input.is_action_pressed("throttle")
		or Input.get_axis("steer_left", "steer_right") != 0.0
	)
	if _rollaway.step(delta, truck.global_position, truck.speed_kmh, driving) and truck.oborbot != null:
		truck.oborbot.say("rollaway")
	if _zsd_gate_prompt_cooldown > 0.0:
		_zsd_gate_prompt_cooldown = maxf(0.0, _zsd_gate_prompt_cooldown - delta)
	var oborbot_on := truck.oborbot != null and truck.oborbot.is_powered
	var has_ram := career != null and career.has_upgrade("ram_8gb")
	var ghost: bool = autopilot.detour != Vector3.INF
	economy.consume_tick(delta, truck.throttle_load, oborbot_on and not ghost, has_ram, 0.0 if ghost else 1.0 + SNOW_FUEL * truck.wading(), _vr_visor_enabled)
	_warn_about_snow(oborbot_on)
	_tod_accum += delta
	if _tod_accum >= 0.25:
		_tod_accum = 0.0
		world.invitation = story != null and (story.mission_stage == "TO_LAKHTA" or story.choice_due())
		world.update_time_of_day(economy.hour)
		_refresh_routes(false)
	if career != null:
		if not _debug_fleet_unlocked:
			career.vehicles[career.active_id].km += truck.speed_kmh * delta / 3600.0
		career.update_clock(economy.hour, delta)
		career.apply_wear_and_impact(delta, truck.speed_kmh, truck.surface, truck.last_jolt)
		_step_client_jolt(delta)
		truck.pull_modifier = career.hull_pull()
		_guard_city(delta)
		_crash_cooldown = maxf(0.0, _crash_cooldown - delta)
		if truck.last_jolt > TruckController.CRASH_JOLT:
			_on_crash(truck.last_jolt)
		var karpyza_rep := story.get_reputation("karpyza") if story != null else 0
		var progress := career.check_progress(truck.global_position, truck.speed_kmh, truck.surface, world, economy, truck.trailer_coupled, karpyza_rep)
		if progress == "NEED_TRAILER":
			hud.show_notice("НУЖНА ФУРА", "Выбери седельный тягач в гараже и прицепи полуприцеп (T)")
			_mikha_say("need_trailer", 12.0)
		elif progress == "TOO_HEAVY":
			hud.show_notice("ГРУЗ НЕ ПОМЕСТИТСЯ", career.refusal(career.active_contract, truck.current_vehicle_index, truck.trailer_coupled))
		_check_zsd_gates()
	if dps != null and career != null:
		dps.sharynin_rep = story.get_reputation("sharynin")
		dps.konkin_rep = story.get_reputation("konkin")
		dps.driver_asleep = passenger.asleep()
		dps.check_contraband(delta, career.is_active_contraband(), career.zsd_pass_tier == "FREE")
	if winch != null:
		winch.step(truck, Input.is_action_pressed("reel_winch"), delta)
	if weather != null:
		var has_aux := career != null and career.has_upgrade("aux_tank")
		var pulling := winch != null and winch.is_pulling
		weather.step(delta, world, truck, economy, has_aux, pulling)
		truck.grip_modifier = weather.grip_multiplier()
		if hud != null and weather.is_blizzard():
			hud.frost_level = minf(1.0, hud.frost_level + delta * 0.035)
	if achievements != null and truck.surface in ["OPEN_ICE", "THIN_ICE"] and truck.speed_kmh > 100.0:
		achievements.unlock("big_trouble")
	if drift_scorer != null:
		drift_scorer.step(delta, truck.is_drifting, truck.drift_angle_deg, truck.speed_kmh, truck.surface, truck.last_jolt, oborbot_on, _stream_mode)
		if traffic != null and drift_scorer.can_overtake(truck.speed_kmh):
			drift_scorer.check_near_miss(truck.global_position, truck.speed_kmh, traffic.get_vehicle_positions())
	if truck.turbo_active:
		if not _turbo_voiced:
			_turbo_voiced = true
			_mikha_say("dflash_turbo", 35.0)
	else:
		_turbo_voiced = false
	if hud != null and world != null and not _capture_mode:
		var near_jammer := false
		var jam_radius := 600.0 if story.get_reputation("konkin") <= CareerManager.HOSTILE_REP else 240.0
		for j_poi in ["tunnel_s1", "bronka"]:
			if world.pois.has(j_poi):
				var jp := world.poi_position(j_poi)
				if Vector2(jp.x - truck.global_position.x, jp.z - truck.global_position.z).length() < jam_radius:
					near_jammer = true
					break
		if near_jammer:
			if career != null and career.has_rf_antijammer():
				hud.rf_jammed = false
				_mikha_say("rf_filtered", 90.0)
			else:
				hud.rf_jammed = true
				_mikha_say("rf_jammer", 45.0)
		else:
			hud.rf_jammed = false
		_step_gnss(delta)
	if hell_shortcut != null:
		hell_shortcut.check_entry(truck.global_position)
		if hud != null and not _capture_mode:
			var hc := hell_shortcut.get_center_position()
			if Vector2(hc.x - truck.global_position.x, hc.z - truck.global_position.z).length() < 160.0:
				_rose_timer -= delta
				if _rose_timer <= 0.0:
					_rose_timer = 4.5
					hud.add_rose_postcard()
					_mikha_say("rose_postcards", 35.0)
	scam.step(delta, _vr_visor_enabled and oborbot_on and not _quiet() and not _capture_mode, _free_for_scammer(), career != null and career.has_upgrade("antiscam"))
	_step_radio_contacts(delta)
	_step_english(delta)
	if economy.fuel_pct < 16.0 and economy.fuel_pct > 1.0:
		_mikha_say("fuel_low", 60.0)
	if story != null:
		story.stream_mode = _stream_mode
		story.step(delta, truck.global_position, truck.speed_kmh, world, economy, career)
	_motion()


func _step_gnss(delta: float) -> void:
	if hud == null or gnss == null or career == null:
		return
	var route_active := map_overlay != null and (map_overlay.has_target or map_overlay.has_waypoint)
	var opening := story != null and story.current_mission_idx == 0 and story.mission_stage != "IDLE"
	var racing := races != null and races.phase != ""
	var driving := route_active and not is_modal_open() and not racing and not opening
	var protected := career.has_upgrade("gnss_filter")
	var before := gnss.phase
	var now := gnss.step(delta, driving, protected)
	hud.gnss_glitch = 1.0 if now == GnssDisruptor.GLITCH else 0.0
	hud.gnss_outage = now == GnssDisruptor.OUTAGE
	if now == before or not driving:
		return
	match now:
		GnssDisruptor.GLITCH:
			hud.show_notice("ПОМЕХИ ГЛОНАСС", "Маршрут мигает · скоро сигнал пропадёт", 5.0)
		GnssDisruptor.OUTAGE:
			if not _signal_explained:
				_signal_explained = true
				_announce_story("konkin", "gnss_alert", "Никита Конкин", "Миха, приём! Глушат GPS и ГЛОНАСС. Загляни в Бронку, поставлю на Оборбота усилитель-фильтр.")
			hud.show_notice("НЕТ СИГНАЛА ГЛОНАСС", "Маршрут пропал · сигнал вернётся сам", 5.0)
		GnssDisruptor.OK:
			hud.show_notice("СИГНАЛ ГЛОНАСС", "Маршрут снова на карте", 4.0)


func _motion() -> void:
	if audio != null:
		audio.update_state(truck.speed_kmh, truck.throttle_load, truck.is_electric, truck.surface,
			truck.camera_mode == 1, truck.drift_intensity, truck.rpm_norm, truck.turbo_active,
			truck.is_handbraking or Input.is_action_pressed("brake_reverse"), truck.current_gear_idx,
			truck.low_gear, truck.is_reversing(), truck.shift_dip_ratio(), truck.max_speed_kmh,
			truck.last_jolt, truck.body_roll_deg, weather != null and weather.is_blizzard(),
			winch != null and winch.is_pulling, truck.is_handbraking,
			landmarks != null and landmarks.is_inside_tunnel(truck.global_position),
			hud != null and hud.rf_jammed, cargo != null and cargo.is_loaded(),
			economy.fuel_pct < 12.0, economy.hour, world.forest_density_at(truck.global_position),
			truck.has_wheel_contact, truck.turbo_heat_pct > 85.0, truck.is_burning_out)
		var passing: Node3D = traffic.passing_body(truck.linear_velocity) if traffic != null else null
		if passing != null:
			audio.play_traffic_passby(truck.speed_kmh + 55.0, passing)
	if truck.oborbot != null:
		truck.oborbot.set_tokens(economy.tokens_pct)
		truck.oborbot.set_stream_mode(_stream_mode)
		if truck.surface == "SNOWDRIFT" and truck.speed_kmh < 6.0 and truck.throttle_load > 0.3:
			_mikha_say("snowdrift", 30.0)
		var kpp := world.poi_position("kpp_lakhta")
		if Vector2(kpp.x - truck.global_position.x, kpp.z - truck.global_position.z).length() < 45.0 and not world.is_zsd_open():
			_mikha_say("kpp_closed", 45.0)


func _warn_about_snow(oborbot_on: bool) -> void:
	if truck.surface not in ["SNOW", "SNOWDRIFT"]:
		_snow_warned = false
	elif truck.snow_depth_m > SNOW_WARNING_M and not _snow_warned:
		_snow_warned = true
		hud.show_notice("ГЛУБОКИЙ СНЕГ", "%d см · расход до ×%.1f · поможет пониженная [L]" % [roundi(truck.snow_depth_m * 100.0), 1.0 + SNOW_FUEL], 5.0)
		if oborbot_on:
			truck.oborbot.say("deep_snow_electric" if truck.is_electric else "deep_snow")


# Only the driver may change the trip.
func _route_goal() -> Vector3:
	if map_overlay.has_waypoint and _waypoint_source == "manual":
		return map_overlay.waypoint_pos
	return map_overlay.target_pos if map_overlay.has_target else Vector3.INF


func _toggle_autopilot() -> void:
	if autopilot.engaged:
		autopilot.release("driver")
		return
	var obstacle := _autopilot_obstacle()
	if not obstacle.is_empty():
		hud.show_notice("АВТОПИЛОТ", obstacle, 5.0)
		return
	_tired = false
	autopilot.engage(_route_goal(), _route_access())
	if not autopilot.engaged:
		hud.show_notice("АВТОПИЛОТ", "Нет проезда · выберите другую точку на карте", 5.0)
		return
	truck.oborbot.at_wheel = true
	hud.show_notice("АВТОПИЛОТ", "Оборбот ведёт · любая клавиша управления вернёт руль", 5.0)
	truck.oborbot.say("autopilot_q4" if truck.oborbot.is_q4() else "autopilot_on")


func _autopilot_obstacle() -> String:
	if not career.has_upgrade("autopilot") and not _debug_fleet_unlocked:
		return "Оборбот не обучен водить · автопилот продаётся в гараже, %d ₽" % career.upgrade_price("autopilot")
	if truck.oborbot == null or not truck.oborbot.is_powered:
		return "Оборбот выключен · включи его клавишей O"
	if economy.tokens_pct <= 0.0:
		return "Токены кончились · заправь Оборбота на АЗС"
	if hud.rf_jammed:
		return "Глушилка забила навигацию · веди сам, фильтр есть у Никиты Конкина"
	if truck.trailer_coupled and not _can_tow():
		return "Мало опыта: %s · отцепи его клавишей T" % career.oborbot_record()
	if _route_goal() == Vector3.INF:
		return "Нет маршрута · возьми заказ или поставь метку на карте"
	if not autopilot.near_road() and not world.is_yard(truck.global_position) and not _at_reef():
		return "Дороги рядом нет · сначала выедь на неё"
	return ""


func _at_reef() -> bool:
	var offset := truck.global_position - world.poi_position("crystal_island")
	return Vector2(offset.x, offset.z).length() <= StoryDirector.ZONE_RADIUS_M


func _can_tow() -> bool:
	return career.can_oborbot_tow() or _debug_fleet_unlocked


func _step_autopilot(delta: float, wait: bool) -> void:
	var metres := truck.speed_kmh / 3.6 * delta
	if not autopilot.engaged:
		passenger.drive(metres)
		if _blinded and not hud.rf_jammed:
			_blinded = false
			hud.show_notice("ПОМЕХИ ПОЗАДИ", "Оборбот снова видит дорогу · клавиша 0 вернёт ему руль", 5.0)
		return
	if truck.oborbot == null or not truck.oborbot.is_powered or economy.tokens_pct <= 0.0 or truck.trailer_coupled and not _can_tow():
		autopilot.release("asleep")
		return
	if hud.rf_jammed and truck.speed_kmh < 4.0:
		_blinded = true
		autopilot.release("jammed")
		return
	if _route_goal() == Vector3.INF:
		autopilot.release("arrived")
		return
	if not wait:
		if Input.get_axis("brake_reverse", "throttle") != 0.0 or Input.get_axis("steer_left", "steer_right") != 0.0 or Input.is_action_pressed("handbrake"):
			autopilot.release("driver")
			return
		_watch_passenger(delta, metres)
		var has_ram := career.has_upgrade("ram_8gb")
		if autopilot.detour == Vector3.INF:
			economy.think(delta, has_ram)
			career.log_oborbot_km(metres / 1000.0)
		if not _tired and fuel_stop.station.is_empty() and economy.tokens_pct < (10.0 if has_ram else 20.0):
			_tired = true
			truck.oborbot.say("autopilot_tired")
	var zsd := _route_access()
	autopilot.tail = trailer if truck.trailer_coupled else null
	var goal: Vector3 = _fuel_goal(zsd) if autopilot.detour == Vector3.INF else autopilot.detour
	if not wait and truck.speed_kmh < 3.0 and fuel_stop.at(truck.global_position):
		_refuel()
		fuel_stop.leave()
		_tired = false
		goal = _route_goal()
	autopilot.step(delta, goal, zsd, truck.oborbot.is_q4(), wait or hud.rf_jammed)


# Mikha dozes off while nobody needs him. Oborbot wakes him before a police post
# unless his own brain is down to Q4.
func _watch_passenger(delta: float, metres: float) -> void:
	var awake: bool = not passenger.asleep()
	passenger.ride(delta, metres, Input.is_anything_pressed())
	if awake and passenger.asleep():
		hud.show_notice("МИХА ЗАСНУЛ", "Любая клавиша разбудит его · у поста ДПС за сон штрафуют", 5.0)
		truck.oborbot.say_event("autopilot_nap", 600.0)
	elif _post_ahead():
		truck.oborbot.say_event("autopilot_post", 60.0)


func _post_ahead() -> bool:
	return passenger.asleep() and not truck.oborbot.is_q4() and dps.nearest_radar_distance() < WAKE_M


func _on_oborbot_learned() -> void:
	hud.show_notice("СТАЖ ОБОРБОТА", "%d км за рулём · теперь он водит и с полуприцепом" % int(CareerManager.TOW_KM), 7.0)
	truck.oborbot.say("autopilot_skill")
	_queue_save()


# Borya picks a place Mikha did not ask for and leaves him an excuse.
func _boris_goal() -> Vector3:
	var place: String = boris.place(truck.global_position, _route_goal(), economy.fuel_pct)
	if place.is_empty():
		return Vector3.INF
	hud.show_notice("БОРИН РЕЖИМ", "Машина свернула не туда · любая клавиша управления вернёт руль", 6.0)
	truck.oborbot.say(boris.excuse(place))
	return world.poi_position(place)


func _fuel_goal(zsd: bool) -> Vector3:
	var known: String = fuel_stop.station
	var goal: Vector3 = fuel_stop.goal(truck.global_position, _route_goal(), zsd, career.has_upgrade("ram_8gb"))
	if known.is_empty() and not fuel_stop.station.is_empty():
		hud.show_notice("АВТОПИЛОТ", "Оборбот сворачивает на заправку · " + String(world.pois[fuel_stop.station].fuel), 5.0)
		truck.oborbot.say("autopilot_fuel")
	return goal


func _on_autopilot_released(reason: String) -> void:
	fuel_stop.forget()
	if truck.oborbot != null:
		truck.oborbot.at_wheel = false
		if reason != "asleep" and not reason.is_empty():
			truck.oborbot.say("autopilot_off" if reason == "driver" else "autopilot_" + reason)
	hud.show_notice("АВТОПИЛОТ ВЫКЛЮЧЕН", RELEASES.get(reason, "Руль у тебя"), 5.0)


func _other_vehicles() -> Array[Vector3]:
	var spots := traffic.get_vehicle_positions()
	for marker in rivals.get_rival_markers():
		spots.append(marker.pos)
	return spots


func _guard_city(delta: float) -> void:
	var pos := truck.global_position
	if world.is_city(pos):
		if _city_left == CITY_GRACE_S:
			hud.show_notice("ГОРОД ЗАКРЫТ", "Глушилка Мэрии остановила двигатель · патруль вывезет к КПП", CITY_GRACE_S)
		truck.pull_modifier = 0.0
		_city_left -= delta
		if _city_left <= 0.0:
			var exit := perimeter.exit(pos)
			relocate_truck(exit.origin, exit.basis.get_euler().y)
			hud.show_notice("ПАТРУЛЬ МЭРИИ", "Вывезли к КПП · въезд в город только по пропускам", 6.0)
			_queue_save()
		return
	_city_left = CITY_GRACE_S
	var lakhta := perimeter.gate_near(world.poi_position("kpp_lakhta"))
	if Vector2(lakhta.x - pos.x, lakhta.z - pos.z).length() < CITY_GATE_M and truck.oborbot != null:
		truck.oborbot.say_event("kpp_closed", 90.0)


func _handle_main_input() -> void:
	if journal_ui != null and journal_ui.is_open():
		if Input.is_action_just_pressed("toggle_journal") or Input.is_action_just_pressed("ui_cancel"):
			journal_ui.set_open(false)
			_sync_modal_state()
		return
	if Input.is_action_just_pressed("toggle_journal") and journal_ui != null:
		if not is_modal_open():
			journal_ui.set_open(true)
			_sync_modal_state()
		return
	if Input.is_action_just_pressed("toggle_dispatch") and dispatch_ui != null:
		if map_overlay != null and map_overlay.is_open():
			map_overlay.set_open(false)
		dispatch_ui.toggle()
		_sync_modal_state()
		if audio != null:
			audio.play_switch_click()
		return
	if Input.is_action_just_pressed("toggle_map") and map_overlay != null:
		if dispatch_ui != null and dispatch_ui.is_open():
			dispatch_ui.set_open(false)
		map_overlay.toggle()
		_sync_modal_state()
		if audio != null:
			audio.play_switch_click()
		return
	if Input.is_action_just_pressed("ui_cancel") and is_modal_open():
		if map_overlay != null and map_overlay.is_open():
			map_overlay.set_open(false)
		if dispatch_ui != null and dispatch_ui.is_open():
			dispatch_ui.set_open(false)
		_sync_modal_state()
		return
	if is_modal_open():
		if map_overlay.is_open() and Input.is_action_just_pressed("toggle_autopilot"):
			map_overlay.set_open(false)
			_sync_modal_state()
			_toggle_autopilot()
			return
		if dispatch_ui != null and dispatch_ui.is_open():
			if Input.is_action_just_pressed("quick_save"):
				_on_manual_save()
			elif Input.is_action_just_pressed("toggle_debug_fleet"):
				_on_debug_fleet_toggled(not _debug_fleet_unlocked)
		return
	if Input.is_action_just_pressed("toggle_radio") and audio != null:
		audio.cycle_radio_station()
		audio.play_switch_click()
		if hud != null: hud.show_notice("МАГНИТОЛА (I)", audio.radio_station_label(), 3.0)
		_queue_save()
	if Input.is_action_just_pressed("toggle_oborbot") and truck.oborbot != null:
		truck.oborbot.say("power_off")
		truck.oborbot.toggle_power()
		truck.oborbot.say("power_on")
		if audio != null:
			audio.play_switch_click()
	if Input.is_action_just_pressed("toggle_quiet"):
		_toggle_quiet()
	if Input.is_action_just_pressed("toggle_autopilot"):
		_toggle_autopilot()
	if Input.is_action_just_pressed("toggle_stream_mode"):
		_stream_mode = not _stream_mode
		hud.show_notice("РЕЖИМ СТРИМА", "Включён · реплики без ругани" if _stream_mode else "Выключен · все говорят как обычно", 4.0)
		if truck.oborbot != null:
			truck.oborbot.set_stream_mode(_stream_mode)
			truck.oborbot.say("stream_on" if _stream_mode else "stream_off")
	if Input.is_action_just_pressed("interact"):
		_try_interact()
		if is_instance_valid(workshop):
			return
	if Input.is_action_just_pressed("toggle_winch") and winch != null:
		var attached := winch.toggle(truck, world)
		if audio != null:
			audio.play_winch_click()
		if truck.oborbot != null:
			truck.oborbot.say("winch_attached" if attached else "winch_detached")
	if Input.is_action_just_pressed("toggle_trailer"):
		_toggle_trailer()
	if Input.is_action_just_pressed("tow_rescue") and story != null:
		if economy != null and economy.fuel_pct <= 5.0:
			story.request_fuel_rescue(economy, career, truck.is_electric)
		else:
			story.request_tow_rescue(truck.global_position, world, economy)
	if Input.is_action_just_pressed("story_next") and story != null:
		if career != null and not career.active_contract.is_empty():
			hud.show_notice("СЮЖЕТ", "Сначала заверши или отмени текущий контракт из терминала J")
		elif story.choice_due() and ending != null:
			if story._distance_m(truck.global_position, world, "kpp_lakhta") <= StoryDirector.ZONE_RADIUS_M and absf(truck.speed_kmh) < StoryDirector.DELIVERY_SPEED_KMH:
				ending.offer()
			else:
				story.mission_stage = "TO_LAKHTA"
				_refresh_routes(true)
				hud.show_notice("МЭРИЯ", "Подъезжай к КПП «Лахта»")
		elif story.mission_stage == "IDLE" and not story.current_refusal().is_empty():
			hud.show_notice("СЮЖЕТ", story.current_refusal())
		elif not story.start_next_mission(truck.global_position, world, career.day_number):
			hud.show_notice("СЮЖЕТ", "Текущий рейс ещё в пути или кампания ЕЛ-000007 завершена")
	if Input.is_action_just_pressed("quick_save"):
		_on_manual_save()
	if Input.is_action_just_pressed("toggle_debug_fleet"):
		_on_debug_fleet_toggled(not _debug_fleet_unlocked)
	if Input.is_action_just_pressed("toggle_vr_visor"):
		_set_vr_visor(not _vr_visor_enabled)
	if _service and Input.is_action_just_pressed("toggle_blizzard") and weather != null:
		weather.set_blizzard(not weather.is_blizzard())
	if Input.is_action_just_pressed("wipers") and hud != null:
		var wiped := hud.trigger_wipers()
		if audio != null:
			audio.play_wiper_swipe()
		if wiped > 0 and achievements != null:
			achievements.unlock("rose_postcards")
	if scam.duel != null:
		if Input.is_action_just_pressed("radio_yes"):
			audio.play_switch_click()
			scam.duel.press()
		elif Input.is_action_just_pressed("radio_no"):
			audio.play_switch_click()
			scam.refuse()
	if not _service:
		return
	if Input.is_action_just_pressed("debug_tp_ice"):
		_teleport_to_poi("ice_ramp_sestroretsk")
	if Input.is_action_just_pressed("debug_tp_kpp"):
		_teleport_to_poi("kpp_lakhta")
	if Input.is_action_just_pressed("debug_tp_azs"):
		_teleport_to_poi("sestroretsk_azs")


# A duel already on the air runs on; only a new call waits for a calm moment.
func _free_for_scammer() -> bool:
	return economy.tokens_pct >= 1.0 and not (autopilot.engaged and passenger.asleep()) and not (ending != null and ending.pending())


func _free_for_sos() -> bool:
	return _free_for_scammer() and not _quiet() and scam.duel == null and not is_modal_open() and not _capture_mode


func _on_scam_called(prompt: String) -> void:
	if hud != null:
		hud.log_message(Journal.RADIO, "Радио-скаммер", prompt)


func _on_scam_won(rubles: int) -> void:
	economy.rubles += rubles
	story.add_reputation("konkin", 5)
	if scam.banned >= ScamRadio.MEDAL_BANS:
		achievements.unlock("white_hat")
	_mikha_say("scammer_roast", 10.0)
	_contact_say("sergey", "won", true)
	hud.show_notice("АНТИ-СКАМ", "Скаммер забанен · +%d ₽ · +5 репутации Никиты" % rubles)
	_queue_save()


func _on_scam_lost(tokens: int) -> void:
	var taken := minf(economy.tokens_pct, tokens)
	economy.tokens_pct -= taken
	var hint := "" if (scam.duel == null or scam.duel.antiscam) else " · Антискамер продаёт Никита на Бронке"
	hud.show_notice("АНТИ-СКАМ", "Скаммер выманил у Оборбота " + scam.duel.tally(roundi(taken)) + hint)
	var loss := randi() % SCAM_LOSSES.size()
	_contact_say("sergey", "lost", true)
	if _quiet() or audio == null or not audio.enqueue_voice("oborbot", "scam_loss_%d" % loss, false, 0.0, "", "Оборбот", SCAM_LOSSES[loss], "", true):
		_on_quote("Оборбот", SCAM_LOSSES[loss])
	_queue_save()


func _check_zsd_gates() -> void:
	if landmarks == null or career == null:
		return
	var pos := truck.global_position
	var gates := landmarks.get_zsd_gate_positions()
	if _zsd_exited_gate >= 0 and _zsd_exited_gate < gates.size():
		var eg := gates[_zsd_exited_gate]
		if Vector2(eg.x - pos.x, eg.z - pos.z).length() > 45.0:
			career.finish_zsd_crossing()
			_zsd_exited_gate = -1
			landmarks.set_zsd_gates_open(career.zsd_pass_tier == "FREE")
	if _zsd_gate_prompt_cooldown > 0.0:
		return
	for gate_idx in gates.size():
		var gate_pos := gates[gate_idx]
		if Vector2(gate_pos.x - pos.x, gate_pos.z - pos.z).length() < 24.0:
			var was_crossing := career.zsd_crossing_active
			var entry_gate := career.zsd_entry_gate
			var res := career.try_pass_zsd_gate(economy, gate_idx)
			var allowed := bool(res.get("allowed", false))
			landmarks.set_zsd_gates_open(allowed)
			if world != null:
				world.set_zsd_open(allowed)
			if allowed and was_crossing and entry_gate >= 0 and gate_idx != entry_gate:
				_zsd_exited_gate = gate_idx
			if not allowed:
				hud.show_notice("ШЛЮЗ ЗСД ЗАКРЫТ", String(res.get("reason", "Нет пропуска")))
			elif int(res.get("fee", 0)) == 0 and (career.zsd_pass_tier == "FREE" or was_crossing):
				hud.show_notice("ШЛЮЗ ЗСД", String(res.get("reason", "Проезд открыт")))
			_zsd_gate_prompt_cooldown = 8.0
			break


func _toggle_trailer() -> void:
	if not truck.has_fifth_wheel():
		hud.show_quote("СЦЕПКА", "Седло есть у КАМАЗ-54901, МАЗ-5440, Tesla Semi и Volvo FH Electric")
		return
	var newly_created := trailer == null
	_ensure_trailer()
	trailer.visible = true
	if trailer.is_coupled:
		trailer.uncouple()
		if audio != null:
			audio.play_hitch_clunk()
		if truck.oborbot != null:
			truck.oborbot.say("trailer_unhitched")
	else:
		if not newly_created and truck.speed_kmh > 12.0:
			hud.show_notice("СЦЕПКА", "Сбрось скорость ниже 12 км/ч, чтобы защёлкнуть седло")
			return
		var dist_to_trailer := truck.get_fifth_wheel_global_position().distance_to(trailer.get_kingpin_global_position())
		if not newly_created and trailer.visible and dist_to_trailer > 18.0:
			hud.show_notice("СЦЕПКА", "Подъедь ближе к полуприцепу (сейчас %d м)" % int(dist_to_trailer))
			return
		if trailer.couple_to(truck):
			if audio != null:
				audio.play_hitch_clunk()
			if truck.oborbot != null:
				truck.oborbot.say("trailer_hitched")


func _interaction() -> Dictionary:
	if is_modal_open() or truck == null or world == null:
		return {}
	var pos := truck.global_position
	var race := races.nearby(pos)
	if not race.is_empty():
		return race
	if rivals != null:
		var driver := rivals.nearby_driver(pos)
		if not driver.is_empty():
			return {"kind": "sos", "hint": "Нажмите E, чтобы помочь водителю · " + driver}
	var station := world.fuel_station_near(pos)
	var offset := world.poi_position(station) - pos
	var closest := INF if station.is_empty() else Vector2(offset.x, offset.z).length()
	var nearby: RoverAgent
	for rover in world.get_rover_agents():
		if rover.can_interact(pos):
			var delta_pos: Vector3 = rover.get_parent().global_position - pos
			var gap := Vector2(delta_pos.x, delta_pos.z).length()
			if gap < closest:
				nearby = rover
				closest = gap
	if nearby != null:
		return {"kind": "rover", "rover": nearby, "hint": nearby.hint()}
	if not station.is_empty():
		var action := "зарядить электромобиль" if truck.is_electric else "заправить машину"
		return {"kind": "fuel", "hint": "%s · Нажмите E, чтобы %s" % [world.pois[station].fuel, action]}
	var site := dispatch_ui.nearby_workshop()
	if not site.is_empty():
		if dispatch_ui.workshop_site().is_empty():
			if site == "kronstadt":
				return {"kind": "stop", "hint": "Гараж .122 · Остановитесь на площадке"}
			return {"kind": "stop", "hint": "Мастерская · Остановитесь у ворот"}
		if site == "kronstadt":
			return {"kind": "workshop", "hint": "Гараж .122 · Нажмите E для ремонта и тюнинга"}
		return {"kind": "workshop", "hint": "Нажмите E, чтобы открыть мастерскую  ·  J — автопарк"}
	return {}


func _interaction_hint() -> String:
	if is_modal_open():
		return ""
	if _post_ahead():
		return "Впереди пост ДПС · Нажмите Q, чтобы разбудить Миху"
	var interaction := _interaction()
	if not interaction.is_empty():
		return interaction.hint
	if trailer != null and trailer.visible and not trailer.is_coupled and truck.has_fifth_wheel():
		if truck.get_fifth_wheel_global_position().distance_to(trailer.get_kingpin_global_position()) <= 18.0:
			return "Нажмите T, чтобы прицепить полуприцеп" if truck.speed_kmh <= 12.0 else "Снизьте скорость до 12 км/ч для сцепки"
	var contract := not career.active_contract.is_empty()
	var target := career.active_target_poi() if contract else story.active_target_poi()
	if not target.is_empty() and world.pois.has(target):
		var offset := world.poi_position(target) - truck.global_position
		var radius := CareerManager.ZONE_RADIUS_M if contract else StoryDirector.ZONE_RADIUS_M
		var speed := CareerManager.STOP_SPEED_KMH if contract else StoryDirector.DELIVERY_SPEED_KMH
		if Vector2(offset.x, offset.z).length() < radius and truck.speed_kmh >= speed:
			if not contract and story.mission_stage == "TO_LAKHTA":
				return "Остановитесь у КПП для разговора с мэрией"
			if not contract and (story.mission_stage == "SIGNAL" or story.crossing in ["dam_dps_post", "zsd_span"]):
				return ""
			var pickup := career.contract_stage == "PICKUP" if contract else story.mission_stage == "TO_PICKUP"
			return "Остановитесь для погрузки" if pickup else "Остановитесь для разгрузки"
	return ""


func _try_interact() -> void:
	var target := _interaction()
	match target.get("kind", ""):
		"race":
			races.offer(target.course)
		"sos":
			if rivals.needs_more_fuel(economy):
				hud.show_notice("САМИ НА НУЛЕ", "Чтобы поделиться, нужно не меньше %d%% топлива" % int(RivalEvents.FUEL_TO_HELP), 4.0)
			rivals.try_help_nearest(truck.global_position, economy, story)
		"workshop":
			_open_workshop()
		"fuel":
			_refuel()
		"rover":
			_help_rover(target.rover)


func _stash() -> void:
	hud.show_notice("Тайник Рыжика", "+5% токенов", 4.0)
	_queue_save()


func _help_rover(rover: RoverAgent) -> void:
	var r_res := rover.try_interact(truck.global_position, economy, career)
	if r_res.is_empty():
		return
	if audio != null:
		audio.play_switch_click()
	var tok := float(r_res.get("tokens", 0.0))
	var rub := int(r_res.get("rubles", 0))
	var detail := "+%d ₽" % rub + ((" · %s токенов" % economy.bonus(tok)) if tok > 0 else "")
	hud.show_notice(String(r_res.title), detail, 6.0)
	if achievements != null:
		achievements.unlock("brotherhood")
	_mikha_say("rover_helped", 6.0)
	_queue_save()
	return


func _refuel() -> void:
	var station := String(world.pois[world.fuel_station_near(truck.global_position)].fuel)
	var was_night := economy.is_night_tariff()
	var discount := career.fuel_discount_mult(story.get_reputation("sharynin")) if (career != null and story != null) else 1.0
	var allocation := Callable()
	if not fuel_stop.station.is_empty():
		allocation = fuel_stop.allocation.bind(career.has_upgrade("ram_8gb"))
	var spent := economy.refuel_and_recharge(truck.is_electric, discount, allocation)
	if spent <= 0.01:
		hud.show_notice(station, "Бак полный или недостаточно рублей на счёте")
		return
	if audio != null:
		audio.play_refuel(truck.is_electric)
	var tariff := "ночной 4,92 ₽" if was_night else "дневной 9,02 ₽"
	var disc_tag := " · скидка ТК −15%" if discount < 0.99 else ""
	hud.show_notice(station, "Заправка и подпитка (−%d ₽ · %s%s)" % [int(spent), tariff, disc_tag])
	if truck.oborbot != null:
		truck.oborbot.set_happy_burst(10.0)
	_mikha_say("refuel_happy", 12.0)
	_queue_save()
	return


func _open_workshop() -> void:
	var site := dispatch_ui.workshop_site()
	if not _debug_fleet_unlocked and site.is_empty():
		hud.show_notice("МАСТЕРСКАЯ", "Остановись у ворот мастерской")
		return
	if is_instance_valid(workshop):
		return
	var from_menu := dispatch_ui.is_open()
	dispatch_ui.set_open(false)
	truck.clear_inputs()
	truck.controls_enabled = false
	audio.suspend_motion()
	workshop = Workshop.new(career, economy, site, story.get_reputation("galina"))
	workshop.touch_mode = touch_mode
	workshop.name = "Workshop"
	workshop.closed.connect(func():
		workshop = null
		_leaving_workshop = true
		dispatch_ui.set_open(from_menu)
		_sync_modal_state())
	add_child(workshop)
	_cursor()


func _teleport_to_poi(id: String) -> void:
	var poi: Dictionary = world.pois.get(id, {})
	var x := float(poi.get("x", 0.0))
	var z := float(poi.get("z", 0.0))
	var yaw := 0.0
	if id == "kpp_lakhta":
		var gate := perimeter.gate_near(Vector3(x, 0.0, z))
		var way := Vector3(gate.x - x, 0.0, gate.z - z).normalized()
		x -= way.x * 26.0
		z -= way.z * 26.0
		yaw = _yaw_toward(way)
	var y := world.sample_height(x, z) + 0.35
	relocate_truck(Vector3(x, y, z), yaw)


func _yaw_toward(direction: Vector3) -> float:
	return atan2(-direction.x, -direction.z)
