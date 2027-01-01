class_name DispatchUI
extends CanvasLayer
## Dispatch terminal. Assign career, truck and economy before opening.

signal contract_selected(contract: Dictionary)
signal replay_requested(index: int)
signal replay_cancelled()
signal save_requested()
signal workshop_requested()
signal debug_fleet_toggled(enabled: bool)
signal depot_requested(site: String)
signal garage_changed
signal vehicle_selected(index: int)
signal audio_settings_changed()

const CRIMSON := Color("c42c22")
const AMBER := Color("f0b84b")
const PHOSPHOR := Color("62de8c")
const CYAN := Color("efe4c6")
const INK := Color(0.065, 0.088, 0.062, 0.86)
const TEXT := Color("efe4c6")
const BORDER := Color("b5995e")
const Achievements = preload("res://scripts/achievements.gd")
const UiArt := preload("res://scripts/ui_art.gd")
const Touch := preload("res://scripts/touch_controls.gd")
const Words := preload("res://scripts/touch_words.gd")
const GOLD := Color("f5cf6b")
const SINO_FONT_PATH := "res://assets/fonts/orbita_vr_sino.ttf"
const TABS := ["[1] ЗАКАЗЫ", "[2] ГАРАЖ И АВТОПАРК", "[3] РЕЙТИНГ МЭРИИ (18:00)", "[4] МЕДАЛИ", "[5] РАДИО"]
const WORKSHOP_SITES := ["sestroretsk_garage", "gsk_u_deda", "kronstadt", "bronka"]
const POI_NAMES := {
	"sestroretsk_garage": "Гараж · Сестрорецк",
	"sestroretsk_azs": "АЗС №14",
	"ice_ramp_sestroretsk": "Съезд на лёд",
	"gsk_u_deda": "ГСК «У Деда»",
	"gorskaya_dam_entry": "Горская · Дамба",
	"dam_dps_post": "Пост ДПС · Северная дамба",
	"kpp_lakhta": "КПП «Лахта» (6А)",
	"kpp_strelna": "КПП «Стрельна» (6Б)",
	"zelenogorsk": "Зеленогорск",
	"kronstadt": WorldBuilder.KRONSTADT_GARAGE_NAME,
	"tunnel_s1": "Тоннель С-1",
	"bronka": "Порт Бронка",
	"peterhof": "Петергоф",
	"pesochny": "Песочный",
	"sertolovo": "Сертолово",
	"crystal_island": "Кристальный · Мыс Риф",
	"megalopolis_spire": "Мегалополис СПб",
	"arfa": "Арфа",
	"chernaya_rechka": "Чёрная Речка",
}

const AVATAR_PATHS := {
	"player": "res://assets/avatars/avatar_mikha.png",
	"sharynin": "res://assets/avatars/avatar_sharynin.png",
	"karpyza": "res://assets/avatars/avatar_karpyza.png",
	"konkin": "res://assets/avatars/avatar_konkin.png",
	"galina": "res://assets/avatars/avatar_galina.png",
	"sanya": "res://assets/avatars/avatar_sanya.png",
	"alexey": "res://assets/avatars/avatar_alexey.png",
}

const GRUDGES := {
	"sharynin": "Штраф за серый груз +50%",
	"karpyza": "Максим перехватывает заказы",
	"konkin": "Никита глушит связь и сдаёт серый груз ДПС",
	"galina": "Ремонт и тюнинг +25%",
}

var career: CareerManager = null
var achievements: Achievements = null
var story: StoryDirector = null
var truck: TruckController = null
var economy: EconomyState = null
var audio: AudioController = null
var _avatar_cache: Dictionary = {}

var touch_mode := false
var testing_allowed := false
var debug_fleet_unlocked: bool = false
var _garage_footer: HBoxContainer
var _fleet_button: Button
var _budget: Label
var _tab: int = 0
var _tabs: Array[Button] = []
var _account: Label
var _scroll: ScrollContainer
var _archive := false
var _rows: VBoxContainer
var _feedback: Label
var _countdown: Label
var _next_update: float = 0.0
var _sale := ""
var _last_state: Array = []
var _fx_frame: Control = null
var _expanded: Dictionary = {}


class _TerminalWaveguideFx extends Control:

	var anim_t: float = 0.0

	func _draw() -> void:
		# Pure frameless holographic glass veil: subtle OLED micro-scanlines + gentle animated scan sweep (ZERO box frames!)
		var sy := 6.0
		while sy < size.y - 6.0:
			draw_line(Vector2(0.0, sy), Vector2(size.x, sy), Color(0.62, 0.92, 0.68, 0.022), 1.0)
			sy += 5.0
		var sweep_y := fmod(anim_t * 44.0, maxf(1.0, size.y))
		draw_line(Vector2(0.0, sweep_y), Vector2(size.x, sweep_y), Color(0.38, 0.87, 0.55, 0.06), 2.0)


func _init() -> void:
	layer = 11
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.036, 0.024, 0.84)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)

	_fx_frame = _TerminalWaveguideFx.new()
	_fx_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fx_frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(_fx_frame)

	var screen := PanelContainer.new()
	shade.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.anchor_left = 0.08
	screen.anchor_right = 0.92
	screen.anchor_top = 0.055
	screen.anchor_bottom = 0.945
	screen.add_theme_stylebox_override("panel", _frameless_box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0))
	screen.theme = _terminal_theme()

	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	screen.add_child(layout)

	var telemetry_strip := HBoxContainer.new()
	layout.add_child(telemetry_strip)
	var link_lbl := _label(telemetry_strip, "● ВОЛНОВОД «ОРБИТА-33» · ШИФР ГОСТ-2033 · ЛИНК С АВТОБАЗОЙ АКТИВЕН", PHOSPHOR, 12)
	_apply_sino_font(link_lbl)
	var freq_lbl := _label(telemetry_strip, "УКВ 144.8 МГц · 光学 调度 v4.2", AMBER, 12)
	freq_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_sino_font(freq_lbl)

	var banner_panel := PanelContainer.new()
	banner_panel.add_theme_stylebox_override("panel", _underline_box(Color(CRIMSON, 0.16), CRIMSON, 10, 3))
	layout.add_child(banner_panel)
	var header := HBoxContainer.new()
	banner_panel.add_child(header)
	var title_lbl := _label(header, "★ ДИСПЕТЧЕРСКАЯ АВТОБАЗЫ · НЕВСКАЯ ГУБА · ГОСТ 2033  [调度]", TEXT, 22)
	_apply_sino_font(title_lbl)
	_account = _label(header, "", GOLD, 20)
	_account.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_sino_font(_account)

	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	layout.add_child(nav)
	for i in TABS.size():
		var tab := _button(nav, TABS[i].substr(4) if touch_mode else TABS[i], _select_tab.bind(i))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_button(nav, "ЗАКРЫТЬ" if touch_mode else "[×] ЗАКРЫТЬ (J/Esc)", set_open.bind(false))

	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	layout.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	_scroll.add_child(_rows)
	_garage_footer = HBoxContainer.new()
	_garage_footer.visible = false
	layout.add_child(_garage_footer)
	_button(_garage_footer, "Сохранить игру (F5)", save_requested.emit)
	_fleet_button = _button(_garage_footer, "", _toggle_debug_fleet)
	_feedback = _label(layout, "", PHOSPHOR, 16)
	if visible:
		_select_tab(_tab)


func toggle() -> bool:
	set_open(not visible)
	return visible


func set_open(open: bool) -> void:
	visible = open
	if open and is_node_ready():
		_select_tab(_tab)


func is_open() -> bool:
	return visible


func _unhandled_input(event: InputEvent) -> void:
	if not visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
	match key:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5:
			_select_tab(key - KEY_1)
		KEY_ESCAPE:
			set_open(false)
		KEY_J:
			# The main input loop owns J when the action is mapped.
			if InputMap.has_action("toggle_dispatch"):
				return
			set_open(false)
		_:
			return
	get_viewport().set_input_as_handled()


func _select_tab(index: int) -> void:
	_archive = false
	_sale = ""
	_tab = index
	_garage_footer.visible = index == 1
	for i in _tabs.size():
		_tabs[i].set_pressed_no_signal(i == index)
	_scroll.scroll_vertical = 0
	if index == 1:
		_feedback.text = "Пересадка оставляет прежнюю машину здесь. Стоянка бесплатная."
	elif index == 2:
		_feedback.text = "Лахта — Стрельна  ·  1-е место бесплатно  ·  2–3-е места за 500 ₽  ·  4–5-е места без пропуска"
	elif index == 3:
		_feedback.text = "Золотые медали Оборбота  ·  Условия получения указаны на карточках."
	_refresh()


func _process(delta: float) -> void:
	if not visible:
		return
	if _fx_frame != null:
		(_fx_frame as _TerminalWaveguideFx).anim_t += delta
		_fx_frame.queue_redraw()
	_next_update -= delta
	if _next_update <= 0.0:
		_refresh()


func _refresh() -> void:
	_next_update = 0.25
	if career == null or economy == null:
		_feedback.text = "Ожидание подключения к диспетчерской…"
		return
	var minutes := floori(economy.hour * 60.0)
	_account.text = "ДЕНЬ %02d   %02d:%02d     %d ₽" % [
		career.day_number, floori(economy.hour), minutes % 60, int(economy.rubles),
	]
	# Keep buttons and their focus intact while only the clock advances.
	var state := [_tab]
	if _tab == 4:
		state.append(audio.radio_station if audio != null else 0)
	match _tab:
		0:
			if career.generated_contracts.is_empty():
				career.refresh_exchange(7)
			state.append_array([_coupled(), career.day_number, _archive, career.active_id])
			state.append(career.generated_contracts.duplicate())
			state.append(career.contraband_confiscated)
			if is_instance_valid(_budget) and story != null:
				_budget.text = _phrase(_plan())
			if is_instance_valid(_countdown):
				_countdown.text = _timer_text()
			var story_stage := story.mission_stage if story != null else ""
			var story_idx := story.current_mission_idx if story != null else -1
			state.append_array([career.active_contract.get("id", ""), career.contract_stage, career.completed_ids.duplicate(), int(career.cargo_integrity), career.player_deliveries, story_stage, story_idx])
			if story_stage == "SIGNAL":
				state.append(story.signal_stop)
		1:
			state.append_array([depot(), workshop_site(), _sale, career.active_id, career.vehicles.size(), career.active_requires_trailer(), int(economy.fuel_pct), int(career.vehicles[career.active_id].km * 10)])
			state.append_array([truck.current_vehicle_index if truck else -1, career.unlocked_vehicles.duplicate(), career.owned_upgrades.duplicate(), debug_fleet_unlocked, career.ad_open,
				int(career.hull_health_pct), int(career.tire_health_pct), _galina_rep(), career.repair_cost(_galina_rep()), int(economy.rubles), int(career.oborbot_km)])
		2:
			state.append(_perk_summary())
			state.append(story.reputation.duplicate() if story != null else {})
			state.append(career.zsd_pass_tier)
			for row in career.get_standings():
				state.append([row.id, "%.3f" % row.rating, row.deliveries])
		3:
			state.append(achievements.unlocked.duplicate() if achievements else [])
	if state == _last_state:
		return
	_last_state = state
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	match _tab:
		0:
			_orders()
		1:
			_garage()
		2:
			_standings()
		3:
			_medals()
		4:
			_render_audio_tab()
	if touch_mode:
		Touch.loosen(_rows)

func _render_audio_tab() -> void:
	_label(_rows, "Громкость настраивается в меню: Esc → «Звук»", AMBER, 16)
	_label(_rows, "Зимнее радио 2033", TEXT)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 8)
	_rows.add_child(grid)
	for i in AudioController.RADIO.size():
		var b := _button(grid, AudioController.RADIO[i], func():
			if audio: audio.set_radio_station(i)
			audio_settings_changed.emit()
			_refresh())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.toggle_mode = true
		b.set_pressed_no_signal(audio != null and audio.radio_station == i)


func _medals() -> void:
	var count := achievements.unlocked_count() if achievements else 0
	_label(_rows, "ОТКРЫТО МЕДАЛЕЙ: %d / %d" % [count, Achievements.MEDALS.size()], GOLD, 20)
	for medal in Achievements.MEDALS:
		var earned := achievements != null and achievements.is_unlocked(medal.id)
		var panel := PanelContainer.new()
		var style := _frameless_box(Color(0.24, 0.18, 0.05, 0.42), 12, GOLD, 3) if earned else _frameless_box(Color(0.09, 0.11, 0.08, 0.30), 12, Color(BORDER, 0.25), 0)
		style.border_width_bottom = 1
		panel.add_theme_stylebox_override("panel", style)
		_rows.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		panel.add_child(row)
		var icon_tex := UiArt.medal_texture(String(medal.id))
		if icon_tex != null:
			var pic := TextureRect.new()
			pic.texture = icon_tex
			pic.custom_minimum_size = Vector2(54, 54)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			pic.modulate = Color.WHITE if earned else Color(0.42, 0.44, 0.40, 0.45)
			row.add_child(pic)
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		_label(details, ("★  " if earned else "☆  ") + medal.title, GOLD if earned else Color("afa995"), 18)
		_label(details, medal.desc, TEXT if earned else Color("928d80"), 15)


func _timer_text() -> String:
	var timers := PackedStringArray()
	if career.active_contract.get("time_limit_s", 0.0) > 0.0:
		timers.append("До срока: %d с · премия сейчас +%d%%" % [ceili(career.contract_time_left), roundi(career.speed_bonus() * 100.0)])
	if career.active_contract.get("rival_race_id", "") != "":
		timers.append("До финиша соперника: %d с" % ceili(career.rival_eta_left) if career.rival_eta_left > 0.0 else "Соперник финишировал")
	return "  ·  ".join(timers)


func _refresh_exchange() -> void:
	career.refresh_exchange(7)
	_refresh()


func _archive_view(open: bool) -> void:
	_archive = open
	_scroll.scroll_vertical = 0
	_refresh()


func _history() -> void:
	var header := _card(true)
	_label(header, "ПРОЙДЕННЫЕ РЕЙСЫ  /  %02d" % story.current_mission_idx, AMBER, 18)
	_button(header, "К ЗАКАЗАМ", _archive_view.bind(false))
	_feedback.text = "Повтор без награды и рейтинга. Расход топлива и токенов обычный."
	for index in range(story.current_mission_idx - 1, -1, -1):
		var mission := StoryDirector.MISSIONS[index]
		var row := _card()
		var details := VBoxContainer.new()
		details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(details)
		_label(details, mission.title, AMBER, 17)
		var route := PackedStringArray([POI_NAMES[mission.from_poi], POI_NAMES[mission.to_poi]])
		for stop in mission.get("checks", []):
			route.append(POI_NAMES[stop])
		_label(details, " → ".join(route), TEXT).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		var reason := _refusal(mission)
		var loadout := "%d кг" % mission.weight_kg
		if mission.has("truck_class") and reason.is_empty():
			loadout += "  ·  Класс «%s»" % mission.truck_class
		if not reason.is_empty():
			loadout += "  ·  " + reason
		_label(details, loadout, PHOSPHOR if reason.is_empty() else Color("ff987a"), 15).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_button(row, "ПОВТОРИТЬ", replay_requested.emit.bind(index)).disabled = not reason.is_empty()


func _orders() -> void:
	_countdown = null
	if story != null and story.current_mission_idx > 0:
		var blocked := story.has_order() or not career.active_contract.is_empty()
		if _archive and not blocked:
			_history()
			return
		var row := _card(true)
		if story.replaying():
			_label(row, "ПОВТОР  ·  Без награды и рейтинга", PHOSPHOR)
			_button(row, "ОТМЕНИТЬ ПОВТОР", replay_cancelled.emit)
		else:
			var caption := "Сначала заверши текущий рейс" if blocked else "Пройдено сюжетных рейсов  ·  %d" % story.current_mission_idx
			_label(row, caption, PHOSPHOR)
			_button(row, "ПОВТОРИТЬ РЕЙС", _archive_view.bind(true)).disabled = blocked
	if story != null and story.mission_stage != "COMPLETE":
		var day := career.day_number
		var deadline := "%d декабря · успей до 1 января" % (18 + day) if day < StoryDirector.NEW_YEAR_DAY else "Куранты уже пробили · заказы ещё ждут"
		if story.replaying():
			deadline = "Повтор"
		if story.mission_stage == "TO_LAKHTA":
			_label(_rows, "ЕЛ-000007 доставлен · Мэрия ждёт у КПП «Лахта»", AMBER, 16)
		else:
			var mission := StoryDirector.MISSIONS[story.current_mission_idx] if story.active_mission.is_empty() else story.active_mission
			_label(_rows, "%s  ·  %s" % [mission.title, deadline], AMBER, 16)
			if story.mission_stage == "SIGNAL":
				_label(_rows, "Антенна установлена  ·  Проверь приём на ходу  →  " + POI_NAMES[story.signal_stop], PHOSPHOR)
			else:
				var hint := "" if story.replaying() else "  ·  U — сюжет"
				_label(_rows, "%s → %s  ·  %d кг%s" % [POI_NAMES[mission.from_poi], POI_NAMES[mission.to_poi], mission.weight_kg, hint], TEXT)
				if mission.has("checks"):
					_label(_rows, "После разгрузки проверь связь  ·  Чёрная Речка → Арфа", TEXT)
			if mission.has("truck_class"):
				_label(_rows, "Класс «%s»  ·  %s" % [mission.truck_class, mission.example], PHOSPHOR if _refusal(mission).is_empty() else AMBER)
	if story != null and not story.replaying():
		_budget = _label(_rows, _plan(), PHOSPHOR, 16)
		_budget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var busy := not career.active_contract.is_empty()
	if busy:
		_job_row(career.active_contract, true)
		var target := career.active_target_poi()
		var place := String(POI_NAMES.get(target, target))
		if career.contract_stage == "PICKUP":
			_feedback.text = "ЭТАП 1/2 · ПОГРУЗКА: %s (остановиться < 15 км/ч)" % place
		else:
			_feedback.text = "ЭТАП 2/2 · ДОСТАВКА: %s · сохранность %d%%" % [place, int(career.cargo_integrity)]
	else:
		_feedback.text = "Разгрузка в радиусе 32 м от цели. Повреждение груза снижает оплату."
	var jobs := career.available_contracts()
	var heading := HBoxContainer.new()
	_rows.add_child(heading)
	_label(heading, "ДОСТУПНО РЕЙСОВ  /  %02d     ·     ВЫПОЛНЕНО  /  %02d" % [jobs.size(), career.player_deliveries], AMBER)
	_button(heading, "ОБНОВИТЬ БИРЖУ", _refresh_exchange)
	# Keep exchange offers next to the refresh button.
	for job in jobs:
		if job.has("exchange_type"):
			_job_row(job, false)
	for job in career.taken_contracts():
		_taken_row(job)
	for job in jobs:
		if job.has("exchange_type"):
			continue
		_job_row(job, false)


func _plan() -> String:
	var fleet := career.fleet_budget(story.current_mission_idx)
	var pump := ceili(economy.refill_cost(career.fuel_discount_mult(story.get_reputation("sharynin"))))
	var upgrades := 0
	for id in ["autopilot", "ram_8gb"]:
		if not career.has_upgrade(id):
			upgrades += career.upgrade_price(id)
	var goals := PackedStringArray(["До полного бака и 100%% токенов  %d ₽" % pump])
	if fleet > 0:
		goals.append("Машины для сюжета  от %d ₽" % fleet)
	if upgrades > 0:
		var title := "Память" if career.has_upgrade("autopilot") else ("Автопилот" if career.has_upgrade("ram_8gb") else "Автопилот + память")
		goals.append("%s (по желанию)  %d ₽" % [title, upgrades])
	var gap := ceili(pump + fleet + upgrades - economy.rubles)
	if gap > 0:
		return "   ·   ".join(goals) + "\nДо всех целей ещё %d ₽. Между рейсами бери подработки или ищи гонки на карте (N)." % gap
	return "   ·   ".join(goals) + "   ·   Остаток  %d ₽" % -gap


func _taken_row(job: Dictionary) -> void:
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card().add_child(details)
	_label(details, "%s  ·  %s  →  %s" % [String(job.title), String(POI_NAMES.get(job.from_poi, job.from_poi)), String(POI_NAMES.get(job.to_poi, job.to_poi))], Color("928d80"), 16)
	_label(details, String(job.status), Color("dfabff"), 17)


func _job_row(job: Dictionary, active: bool) -> void:
	var row := _card(active)
	var client_id := String(job.get("client_id", ""))
	if not client_id.is_empty():
		var portrait := TextureRect.new()
		portrait.texture = _avatar_texture(client_id)
		portrait.custom_minimum_size = Vector2(72.0, 72.0)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		row.add_child(portrait)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(details)
	var title := "Партия промышленных модулей в сборе" if job.get("requires_trailer", false) else String(job.title)
	if active:
		title = "ТЕКУЩИЙ РЕЙС  /  " + title
	_label(details, title, PHOSPHOR if active else TEXT, 19)
	_label(details, "%s  →  %s" % [String(POI_NAMES.get(job.from_poi, job.from_poi)), String(POI_NAMES.get(job.to_poi, job.to_poi))], TEXT)
	var tags := PackedStringArray()
	if job.fragile:
		tags.append("ХРУПКИЙ")
	tags.append("Ночь +%d%%" % roundi(job.night_bonus_pct * 100.0))
	if job.ice_risk_bonus_pct > 0.0:
		tags.append("Лёд +%d%%" % roundi(job.ice_risk_bonus_pct * 100.0))
	_label(details, "  ·  ".join(tags), AMBER, 15)
	_label(details, _fit_text(job), Color("8edcff") if _refusal(job).is_empty() else Color("ff8a70"), 15)
	if job.get("contraband", false):
		_label(details, "ПРЕМИЯ СНЯТА · −40%" if active and career.contraband_confiscated else "СЕРЫЙ ГРУЗ (ДПС!)", Color("ff826e"), 15)
	if job.get("time_limit_s", 0.0) > 0.0:
		_label(details, _speed_text(job.time_limit_s), PHOSPHOR, 15)
	if job.get("requires_trailer", false):
		_label(details, "КРУПНОГАБАРИТНЫЙ · ТЯГАЧ С ПОЛУПРИЦЕПОМ (T)", Color("8edcff"), 15)
	if job.get("contested", false):
		_label(details, "%s перехватывает заказ · второму — половина оплаты" % career.rival_name(job.rival_race_id), Color("ff8a70"), 15)
	elif job.get("rival_race_id", "") != "":
		_label(details, "ГОНКА: %s · +45%%" % career.rival_name(job.rival_race_id), Color("dfabff"), 15)
	if active and not _timer_text().is_empty():
		_countdown = _label(details, _timer_text(), PHOSPHOR, 17)
	_label(row, "%d ₽\n%d кг  ·  +%.3f" % [job.reward, job.weight_kg, career.rating_gain(job.rating_gain)], AMBER, 17)
	if active:
		_button(row, "ОТКАЗАТЬСЯ", _abandon)
	else:
		var story_busy := story != null and (story.has_order() or story.mission_stage == "TO_LAKHTA")
		var take := _button(row, "ВЗЯТЬ РЕЙС", _accept.bind(job.id))
		take.disabled = not career.active_contract.is_empty() or story_busy
		if take.disabled:
			take.tooltip_text = "Сначала завершите текущий сюжетный рейс" if story_busy else "Завершите текущий рейс или откажитесь от него"
		elif not _refusal(job).is_empty():
			take.text = "НЕ ПОДХОДИТ"
			take.tooltip_text = _refusal(job)


func _refusal(job: Dictionary) -> String:
	return career.refusal(job, truck.current_vehicle_index, _coupled()) if truck != null else ""


func _fit_text(job: Dictionary) -> String:
	var reason := _refusal(job)
	if reason.is_empty():
		return "Поместится в вашу машину"
	for id in career.vehicles:
		var model := int(career.vehicles[id].model)
		if career.refusal(job, model, true).is_empty():
			return "%s · подойдёт ваш %s" % [reason, TruckController.VEHICLES[model].name]
	return reason


func _speed_text(limit: float) -> String:
	var steps := PackedStringArray()
	for tier: Array in CareerManager.SPEED_TIERS:
		steps.append("за %d с +%d%%" % [floori(limit * (1.0 - tier[0])), roundi(tier[1] * 100.0)])
	return "СРОЧНЫЙ · " + " · ".join(steps)


func _coupled() -> bool:
	return truck != null and truck.has_fifth_wheel() and truck.trailer_coupled


func _accept(id: String) -> void:
	for job in career.available_contracts():
		if job.id == id and not _refusal(job).is_empty():
			_feedback.text = "Оборбот: «Миха, у нас груз больше машины!» %s" % _phrase(_refusal(job))
			return
	if story != null and (story.has_order() or story.mission_stage == "TO_LAKHTA"):
		_feedback.text = "Сначала завершите активный сюжетный рейс (или сдайте текущий груз)."
		return
	if career.accept_contract(id, story.get_reputation("karpyza") if story != null else 0):
		_scroll.scroll_vertical = 0
		_refresh()
		if career.active_contract.get("exchange_type", "") == "parcel":
			_feedback.text = "Оборбот: «Эта коробка хоть на соседнее сиденье влезет. Чем раньше привезём, тем больше накинут!»"
		contract_selected.emit(career.active_contract.duplicate())


func _abandon() -> void:
	career.abandon_contract()
	_refresh()
	_feedback.text = "Рейс отменён."


func _toggle_debug_fleet() -> void:
	if not testing_allowed:
		return
	debug_fleet_unlocked = not debug_fleet_unlocked
	debug_fleet_toggled.emit(debug_fleet_unlocked)
	_refresh()


func _galina_rep() -> int:
	return story.get_reputation("galina") if story != null else 0


func _garage() -> void:
	_fleet_button.visible = testing_allowed
	_fleet_button.text = _phrase("Тест-режим автопарка: %s (F9)" % ("ВКЛ" if debug_fleet_unlocked else "ВЫКЛ"))
	var local := not depot().is_empty()
	var site := workshop_site()
	var available := not site.is_empty() or debug_fleet_unlocked
	var title := String(POI_NAMES.get(site, "Остановитесь у мастерской для ремонта или тюнинга"))
	_label(_rows, title + ("  ·  Стоянка бесплатная" if local else ""), AMBER, 17)
	if career.advertised() and not debug_fleet_unlocked:
		_advert()
	if site.is_empty():
		var routes := _card()
		_label(routes, "ПРОЛОЖИТЬ МАРШРУТ", PHOSPHOR)
		for destination in WORKSHOP_SITES:
			_button(routes, POI_NAMES[destination], depot_requested.emit.bind(destination))
	var service := _card()
	_label(service, "КУЗОВ  %d%%     /     ШИНЫ  %d%%" % [int(career.hull_health_pct), int(career.tire_health_pct)], AMBER, 20)
	var rep := _galina_rep()
	var cost := career.repair_cost(rep)
	if rep >= CareerManager.PERK_REP_THRESHOLD:
		_label(service, "−20% от Прекрасной Галины", PHOSPHOR)
	elif rep <= CareerManager.HOSTILE_REP:
		_label(service, "+25%: Галина в обиде", AMBER)
	var repair := _button(service, "РЕМОНТ (%d ₽)" % cost, _repair)
	repair.disabled = not available or cost == 0 or cost > economy.rubles
	if cost > economy.rubles:
		repair.tooltip_text = "Недостаточно средств"
	var shop := _card(true)
	_label(shop, truck.vehicle_name if truck else "ГСК «У Деда»", PHOSPHOR, 20)
	var enter := _button(shop, "   ★   В МАСТЕРСКУЮ   /   ТЮНИНГ   ", workshop_requested.emit)
	enter.disabled = not available or truck == null
	_motor_pool()
	_label(_rows, "ОБОРБОТ   /   ОБЩЕЕ ОБОРУДОВАНИЕ", PHOSPHOR, 18)
	for upg in CareerManager.UPGRADES:
		if CareerManager.Parts.LEGACY.has(upg.id):
			continue
		var uid := String(upg.id)
		var owned_u := career.has_upgrade(uid)
		var u_price := int(upg.price)
		var u_row := _card(owned_u)
		var u_info := VBoxContainer.new()
		u_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		u_row.add_child(u_info)
		_label(u_info, String(upg.title), PHOSPHOR if owned_u else TEXT, 17)
		_label(u_info, String(upg.desc), AMBER, 14).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		if owned_u and uid == "autopilot":
			_label(u_info, "У Оборбота " + career.oborbot_record(), PHOSPHOR, 14)
		var place := career.upgrade_site(uid)
		var foreign := not place.is_empty() and workshop_site() != place and not debug_fleet_unlocked
		var caption := "УСТАНОВЛЕНО" if owned_u else ("У НИКИТЫ · БРОНКА" if foreign else "КУПИТЬ · %d ₽" % u_price)
		var u_btn := _button(u_row, caption, _buy_upgrade.bind(uid))
		u_btn.disabled = not available or owned_u or foreign or u_price > economy.rubles
	var models := range(TruckController.VEHICLES.size()).filter(func(i: int) -> bool: return i != CareerManager.AD_MODEL or debug_fleet_unlocked or career.is_vehicle_unlocked(i))
	var count := models.size()
	var noun := "МОДЕЛЕЙ"
	if count % 100 not in [11, 12, 13, 14]:
		if count % 10 == 1:
			noun = "МОДЕЛЬ"
		elif count % 10 in [2, 3, 4]:
			noun = "МОДЕЛИ"
	_label(_rows, "АВТОПАРК · %d %s" % [count, noun], AMBER, 18)
	for i: int in models:
		_catalog_card(i, local)


func _advert() -> void:
	var index := CareerManager.AD_MODEL
	var spec: Dictionary = TruckController.VEHICLES[index]
	var price := career.vehicle_price(index)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _frameless_box(Color(0.11, 0.17, 0.09, 0.62), 16, AMBER, 4))
	_rows.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	panel.add_child(row)
	row.add_child(_photo_rect(index, 444.0))
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 4)
	row.add_child(details)
	_label(details, "ОБЪЯВЛЕНИЕ  ·  АМЕРИКАНСКИЙ ДЕД", AMBER, 17)
	_label(details, spec.name, PHOSPHOR, 26)
	_label(details, "Цена  %d ₽" % price, GOLD, 22)
	_label(details, CareerManager.AD_TEXT, TEXT, 16).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_specifications(details, index)
	if depot() != CareerManager.AD_DEPOT:
		_button(details, "МАРШРУТ К ДЕДУ", depot_requested.emit.bind(CareerManager.AD_DEPOT))
		return
	var buy := _button(details, "КУПИТЬ У ДЕДА", _select_vehicle.bind(index))
	buy.disabled = price > economy.rubles or not _compatible(index)
	if price > economy.rubles:
		buy.tooltip_text = "Не хватает %d ₽" % (price - int(economy.rubles))


func _catalog_card(index: int, local: bool) -> void:
	var spec: Dictionary = TruckController.VEHICLES[index]
	var current := truck != null and truck.current_vehicle_index == index
	var owned := career.is_vehicle_unlocked(index)
	var selectable := debug_fleet_unlocked
	var price := career.vehicle_price(index)
	var expanded: bool = _expanded.get(index, false)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _frameless_box(
		Color(0.06, 0.18, 0.11, 0.42) if current else Color(0.09, 0.125, 0.085, 0.34),
		14,
		PHOSPHOR if current else Color(BORDER, 0.24),
		3 if current else 0))
	_rows.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	box.add_child(header)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(info)
	_label(info, spec.name, PHOSPHOR if current else TEXT, 19)
	_label(info, "%s  ·  %s  ·  %s" % [CareerManager.truck_class(index), spec.drive, "Электро · EV" if spec.electric else "ДВС"], TEXT)
	var unique := index == CareerManager.AD_MODEL and not selectable
	var status := "Ещё одна" if owned else "Продажа"
	if selectable:
		status = "Тест"
	elif index == 0:
		status = "Базовая"
	elif unique:
		status = "Единственный экземпляр"
	_label(info, "%d ₽  ·  %s" % [price, status], AMBER)
	var details := HBoxContainer.new()
	details.add_theme_constant_override("separation", 20)
	box.add_child(details)
	details.visible = expanded
	var toggle := _photo_toggle(header, expanded)
	toggle.pressed.connect(_toggle_catalog.bind(index, toggle, details))
	if expanded:
		_catalog_details(details, index)
	var caption := "ВЫБРАТЬ" if selectable else ("СТАРТОВАЯ" if index == 0 else "КУПИТЬ")
	if unique:
		caption = "В АВТОПАРКЕ"
	var action := _button(header, caption, _select_vehicle.bind(index))
	action.disabled = truck == null or (current if selectable else (not local or index == 0 or index == CareerManager.AD_MODEL or price > economy.rubles or not _compatible(index)))
	if unique:
		action.tooltip_text = "Этот Chevrolet уже куплен"
	elif not selectable and not local:
		action.tooltip_text = "Подъедь к мастерской и остановись"
	elif not selectable and price > economy.rubles:
		action.tooltip_text = "Не хватает %d ₽" % (price - int(economy.rubles))


func _toggle_catalog(index: int, button: LinkButton, details: HBoxContainer) -> void:
	details.visible = not details.visible
	_expanded[index] = details.visible
	button.text = _caption(details.visible)
	if not details.visible:
		return
	if details.get_child_count() == 0:
		_catalog_details(details, index)
		if touch_mode:
			Touch.loosen(details)
	await get_tree().process_frame
	if is_instance_valid(details) and details.is_visible_in_tree():
		_scroll.ensure_control_visible(details.get_parent())


func _catalog_details(row: HBoxContainer, index: int) -> void:
	row.add_child(_photo_rect(index, 344.0))
	var spec := VBoxContainer.new()
	spec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spec.alignment = BoxContainer.ALIGNMENT_CENTER
	spec.add_theme_constant_override("separation", 8)
	row.add_child(spec)
	_specifications(spec, index)


func _caption(expanded: bool) -> String:
	return "▾ ФОТО" if expanded else "▸ ФОТО"


func _photo_toggle(parent: Control, expanded: bool) -> LinkButton:
	var button := LinkButton.new()
	button.text = _caption(expanded)
	button.underline = LinkButton.UNDERLINE_MODE_NEVER
	button.custom_minimum_size = Vector2(120.0, 44.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_color_override("font_color", AMBER)
	button.add_theme_color_override("font_hover_color", GOLD)
	button.add_theme_font_size_override("font_size", 15)
	_apply_sino_font(button)
	parent.add_child(button)
	return button


func _photo_rect(index: int, width: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = UiArt.load_texture("res://assets/ui/vehicles/%d.jpg" % index)
	rect.custom_minimum_size = Vector2(width, width * 9.0 / 16.0)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return rect


func _specifications(parent: Control, index: int) -> void:
	var spec: Dictionary = TruckController.VEHICLES[index]
	var payload: int = CareerManager.PAYLOAD_KG[index]
	var engine := "Электрический" if spec.electric else "ДВС"
	_label(parent, "Класс  %s" % CareerManager.truck_class(index), PHOSPHOR)
	_label(parent, "Привод  %s     ·     Двигатель  %s" % [spec.drive, engine], TEXT)
	_label(parent, "Макс. скорость  %d км/ч     ·     Масса  %d кг" % [spec.max_kmh, spec.mass], TEXT)
	_label(parent, "Грузоподъёмность  %d кг" % payload if payload else "Тягач  ·  Груз в полуприцепе", TEXT)
	var wear := CareerManager.DELIVERY
	var title := "При покупке"
	if index in [0, CareerManager.AD_MODEL]:
		for id in career.vehicles:
			var car: Dictionary = career.vehicles[id]
			if car.model == index:
				title = "В автопарке"
				wear = {"hull": career.hull_health_pct, "tires": career.tire_health_pct} if id == career.active_id else car
				break
	_label(parent, "%s     ·     Кузов  %d%%     ·     Шины  %d%%" % [title, wear.hull, wear.tires], PHOSPHOR)


func depot() -> String:
	return nearby_depot() if truck != null and truck.speed_kmh <= 2.0 else ""


func workshop_site() -> String:
	return nearby_workshop() if truck != null and truck.speed_kmh <= 2.0 else ""


func nearby_workshop() -> String:
	if truck != null and truck.world != null:
		if truck.world.pois.has("kronstadt"):
			var offset := truck.global_position - truck.world.kronstadt_service_position()
			if Vector2(offset.x, offset.z).length() < WorldBuilder.KRONSTADT_SERVICE_RADIUS:
				return "kronstadt"
		if truck.world.pois.has(CareerManager.ANTISCAM_SITE):
			var spot := truck.global_position - truck.world.poi_position(CareerManager.ANTISCAM_SITE)
			if Vector2(spot.x, spot.z).length() < 26.0:
				return CareerManager.ANTISCAM_SITE
	return nearby_depot()


func nearby_depot() -> String:
	if truck == null or truck.world == null:
		return ""
	for yard in preload("res://scripts/depot_yard.gd").SITES:
		var offset := truck.global_position - truck.world.poi_position(yard.poi)
		var entry: Vector3 = truck.global_position - yard.anchor
		if Vector2(offset.x, offset.z).length() < 26.0 or Vector2(entry.x, entry.z).length() < 14.0:
			return yard.poi
	return ""


func _compatible(index: int) -> bool:
	if CareerManager.PAYLOAD_KG[index] == 0:
		return story == null or story.active_mission.is_empty() or career.refusal(story.active_mission, index, true).is_empty()
	if not career.active_contract.is_empty():
		return career.refusal(career.active_contract, index, false).is_empty()
	return story == null or story.active_mission.is_empty() or career.refusal(story.active_mission, index, false).is_empty()


func _motor_pool() -> void:
	_label(_rows, "МОИ МАШИНЫ  ·  %d" % career.vehicles.size(), PHOSPHOR, 18)
	if career.active_requires_trailer():
		_label(_rows, "До сдачи груза или отмены рейса доступны только тягачи", AMBER)
	for id in career.vehicles:
		var car: Dictionary = career.vehicles[id]
		var active: bool = id == career.active_id
		var row := _card(active)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var location := "На линии" if active else String(POI_NAMES.get(car.depot, "Стоянка"))
		var nickname := "" if str(car.get("nickname", "")).is_empty() else " «%s»" % car.nickname
		_label(info, "№%s   %s%s   ·   %s" % [id, TruckController.VEHICLES[car.model].name, nickname, location], PHOSPHOR if active else TEXT, 17)
		var fuel := economy.fuel_pct if active else float(car.fuel)
		_label(info, "%s  ·  %.1f км  ·  Запас %d%%  ·  Кузов %d%%  ·  Шины %d%%" % [CareerManager.truck_class(car.model), car.km, 100 if fuel < 0 else fuel, career.hull_health_pct if active else car.hull, career.tire_health_pct if active else car.tires], AMBER, 14)
		if active:
			continue
		if depot() != car.depot and not debug_fleet_unlocked:
			_button(row, "МАРШРУТ", depot_requested.emit.bind(car.depot))
			continue
		var local := not debug_fleet_unlocked
		var drive := _button(row, "ПЕРЕСЕСТЬ", _drive.bind(id))
		drive.disabled = not local or not _compatible(car.model)
		if not local:
			drive.tooltip_text = "Выключи F9 для управления своими машинами"
		if id != "0":
			var sell := _button(row, ("ТОЧНО? " if _sale == id else "ПРОДАТЬ ") + "%d ₽" % career.resale(id), _sell.bind(id))
			sell.disabled = not local


func _sell(id: String) -> void:
	if debug_fleet_unlocked or not career.vehicles.has(id) or depot() != career.vehicles[id].depot or id == career.active_id or id == "0":
		return
	if _sale != id:
		_sale = id
		_feedback.text = "Повторное нажатие продаст машину вместе с её оборудованием"
	elif career.sell(id, economy):
		_sale = ""
		_feedback.text = "Машина продана"
		garage_changed.emit()
	_refresh()


func _repair() -> void:
	if workshop_site().is_empty() and not debug_fleet_unlocked:
		return
	var rep := _galina_rep()
	var cost := career.repair_cost(rep)
	if career.repair_vehicle(economy, rep):
		_feedback.text = "Ремонт выполнен  ·  Списано %d ₽" % cost
	_refresh()


func _buy_upgrade(id: String) -> void:
	if workshop_site().is_empty() and not debug_fleet_unlocked:
		return
	if career.buy_upgrade(id, economy, workshop_site(), debug_fleet_unlocked):
		_feedback.text = "Автопилот установлен  ·  Своих токенов Оборботу хватит километров на четыре, на дальние рейсы нужна планка +8 ГБ" if id == "autopilot" and not career.has_upgrade("ram_8gb") else "Апгрейд установлен"
	elif not career.has_upgrade(id) and not career.upgrade_site(id).is_empty() and workshop_site() != career.upgrade_site(id) and not debug_fleet_unlocked:
		_feedback.text = "У НИКИТЫ · БРОНКА"
	else:
		_feedback.text = "Недостаточно рублей для покупки апгрейда."
	_refresh()


func _avatar_texture(id: String) -> Texture2D:
	if _avatar_cache.has(id):
		return _avatar_cache[id] as Texture2D
	var path := String(AVATAR_PATHS.get(id, ""))
	if path.is_empty():
		return null
	var tex := UiArt.load_texture(path)
	if tex != null:
		_avatar_cache[id] = tex
	return tex


func _select_vehicle(index: int) -> void:
	if debug_fleet_unlocked:
		truck.setup_vehicle(index)
		_refresh()
		vehicle_selected.emit(index)
		return
	if index <= 0 or index >= TruckController.VEHICLES.size() or depot().is_empty() or not _compatible(index):
		return
	var id: String = career.acquire(index, depot(), economy)
	if id.is_empty():
		_feedback.text = "Покупка недоступна. Проверьте баланс."
		return
	_drive(id)


func prepare(id: String) -> bool:
	var site := depot()
	if site.is_empty() or debug_fleet_unlocked or not career.vehicles.has(id) or career.active_id == id:
		return false
	var car: Dictionary = career.vehicles[id]
	if car.depot != site or not _compatible(car.model):
		return false
	var previous: Dictionary = career.vehicles[career.active_id]
	previous.fuel = economy.fuel_pct
	previous.depot = site
	career.activate(id)
	economy.fuel_pct = 100.0 if car.fuel < 0 else car.fuel
	_sale = ""
	return true


func _drive(id: String) -> void:
	if not prepare(id):
		return
	truck.setup_vehicle(career.vehicles[id].model)
	_feedback.text = "На линии  ·  " + truck.vehicle_name
	_refresh()
	vehicle_selected.emit(truck.current_vehicle_index)


func _perk_summary() -> String:
	var perks := PackedStringArray()
	if story != null:
		if _galina_rep() >= CareerManager.PERK_REP_THRESHOLD:
			perks.append("Ремонт и тюнинг −20%")
		if career.fuel_discount_mult(story.get_reputation("sharynin")) < 1.0:
			perks.append("Топливо −15%")
		if career.race_bonus_mult(story.get_reputation("karpyza")) > 0.0:
			perks.append("Гонки +15%")
		if career.has_rf_antijammer():
			perks.append("GPS/ГЛОНАСС фильтр")
		for id: String in GRUDGES:
			if story.get_reputation(id) <= CareerManager.HOSTILE_REP:
				perks.append(GRUDGES[id])
	return "  ·  ".join(perks) if not perks.is_empty() else "Нет активных бонусов  ·  Нужна репутация %d" % CareerManager.PERK_REP_THRESHOLD


func _standings() -> void:
	_label(_card(), "4 ТК  /  " + _perk_summary(), PHOSPHOR)
	var pass_row := _card(career.can_use_zsd())
	_label(pass_row, career.zsd_pass_label(), PHOSPHOR if career.can_use_zsd() else AMBER, 20)
	_button(pass_row, "ПРОВЕРИТЬ СВОДКУ 18:00", _tally)
	var rank := 0
	for entry in career.get_standings():
		rank += 1
		var row := _card(entry.is_player)
		var color := PHOSPHOR if entry.is_player else TEXT
		var tex := _avatar_texture(String(entry.id))
		if tex != null:
			var pic := TextureRect.new()
			pic.texture = tex
			pic.custom_minimum_size = Vector2(48, 48)
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(pic)
		var emblem_tex := UiArt.emblem_texture(String(entry.id))
		if emblem_tex != null:
			var badge := TextureRect.new()
			badge.texture = emblem_tex
			badge.custom_minimum_size = Vector2(44, 44)
			badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			badge.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(badge)
		_label(row, "%02d   %s" % [rank, entry.company], color, 19)
		_label(row, entry.driver, color, 18)
		_label(row, "Рейтинг  %.3f" % entry.rating, color, 18)
		_label(row, "Доставок  %d" % entry.deliveries, color, 18)
		_label(row, "" if entry.is_player or story == null else "Отношения  %+d" % story.get_reputation(entry.id), color, 18)


func _tally() -> void:
	if economy != null and economy.hour < 18.0:
		_feedback.text = "Прогноз к 18:00  ·  Место %d из 5  ·  %s" % [career.get_player_rank(), career.zsd_pass_label()]
		return
	career.run_daily_tally()
	_feedback.text = "Сводка 18:00  ·  Место %d из 5  ·  %s" % [career.get_player_rank(), career.zsd_pass_label()]
	_refresh()


func _apply_sino_font(ctrl: Control) -> void:
	if ResourceLoader.exists(SINO_FONT_PATH):
		var f := ResourceLoader.load(SINO_FONT_PATH) as Font
		if f != null:
			ctrl.add_theme_font_override("font", f)


func _card(highlight: bool = false) -> HBoxContainer:
	var panel := PanelContainer.new()
	var fill := Color(0.06, 0.18, 0.11, 0.42) if highlight else Color(0.09, 0.125, 0.085, 0.34)
	var box := _frameless_box(fill, 14, PHOSPHOR if highlight else Color(BORDER, 0.24), 3 if highlight else 0)
	box.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel", box)
	_rows.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	return row


func _label(parent: Control, caption: String, color: Color, font_size: int = 16) -> Label:
	var label := Label.new()
	label.text = _phrase(caption)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _phrase(text: String) -> String:
	return Words.new().phrase(text) if touch_mode else text


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = _phrase(caption)
	button.custom_minimum_size = Vector2(158.0, 60.0 if touch_mode else 44.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _terminal_theme() -> Theme:
	var theme := Theme.new()
	if ResourceLoader.exists(SINO_FONT_PATH):
		var sino := ResourceLoader.load(SINO_FONT_PATH) as Font
		if sino != null:
			theme.set_font("font", "Button", sino)
	theme.set_font_size("font_size", "Button", 15)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", TEXT)
	theme.set_color("font_hover_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color("6b7360"))
	theme.set_stylebox("normal", "Button", _underline_box(Color(0.12, 0.16, 0.11, 0.38), Color(BORDER, 0.35), 10, 2))
	theme.set_stylebox("hover", "Button", _underline_box(Color(0.19, 0.24, 0.16, 0.62), AMBER, 10, 2))
	theme.set_stylebox("pressed", "Button", _underline_box(Color(CRIMSON, 0.32), CRIMSON, 10, 3))
	theme.set_stylebox("hover_pressed", "Button", _underline_box(Color(CRIMSON, 0.45), GOLD, 10, 3))
	theme.set_stylebox("disabled", "Button", _underline_box(Color(0.06, 0.08, 0.05, 0.22), Color(0.28, 0.32, 0.24, 0.25), 10, 1))
	theme.set_stylebox("focus", "Button", _underline_box(Color.TRANSPARENT, PHOSPHOR, 0, 2))
	return theme


func _frameless_box(fill: Color, padding: int, accent: Color, left_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = accent
	box.border_width_left = left_width
	box.border_width_top = 0
	box.border_width_right = 0
	box.border_width_bottom = 0
	box.set_content_margin_all(padding)
	return box


func _underline_box(fill: Color, line_color: Color, padding: int, line_h: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line_color
	box.border_width_left = 0
	box.border_width_top = 0
	box.border_width_right = 0
	box.border_width_bottom = line_h
	box.set_content_margin_all(padding)
	return box
