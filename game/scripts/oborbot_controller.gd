class_name OborbotController
extends Node
## OborbotController drives the CRT-headed co-pilot: power toggle with a
## self-rearming watchdog, token-level mood states (including the Q4 glitch),
## the 18+ / stream-mode text split, and a subtle cab sway + head turn. It is
## attached as a child of the Oborbot node and animates its parent.

signal quote_spoken(speaker: String, text: String)
signal event_spoken(key: String)

const ScreenAnimator := preload("res://scripts/oborbot_screen.gd")
const RoachAnimator := preload("res://scripts/oborbot_roach.gd")

const MOOD_ONLINE := "online"
const MOOD_HAPPY := "happy"
const MOOD_Q4 := "glitch_q4"
const MOOD_OVERHEAT := "overheat"
const MOOD_OFF := "off"
const Q4_TOKEN_THRESHOLD := 15.0
const ATLAS_PATH := "res://assets/models/oborbot_mood_atlas.png"
const URGENT: Array[String] = [
	"rollaway",
	"fuel_empty", "fuel_low", "thin_ice", "thin_ice_crack", "thin_ice_sink",
	"autopilot_off", "autopilot_arrived", "autopilot_jammed", "autopilot_elsewhere",
	"autopilot_tired", "autopilot_nap", "autopilot_post",
	"quiet_on",
]

var is_powered: bool = true
var stream_mode: bool = false
var quiet: bool = false
var ram_upgrade_installed: bool = false
var at_wheel: bool = false
var tokens_pct: float = 65.0
var current_mood: String = MOOD_ONLINE
var current_uv_offset: Vector3 = Vector3.ZERO

var watchdog_min: float = 18.0
var watchdog_max: float = 45.0

var _host: Node3D = null
var _skeleton: Skeleton3D = null
var _neck_bone: int = -1
var _head_bone: int = -1
var _tip_bone: int = -1
var _head_rest_rot: Quaternion = Quaternion.IDENTITY
var _neck_rest_rot: Quaternion = Quaternion.IDENTITY
var _tip_rest_rot: Quaternion = Quaternion.IDENTITY
var _head_angles: Vector3 = Vector3.ZERO
var _head_vel: Vector3 = Vector3.ZERO
var _tip_angles: Vector2 = Vector2.ZERO
var _tip_vel: Vector2 = Vector2.ZERO
var _screen: MeshInstance3D = null
var _screen_anim: ScreenAnimator = ScreenAnimator.new()
var _roach_anim: RoachAnimator = RoachAnimator.new()
var _base_emission_energy: float = 3.4
var _watchdog: Timer = null
var _sway_time: float = 0.0
var _quote_timer: float = 0.0
var _quote_interval: float = 24.0
var _event_cooldowns: Dictionary = {}
var _expired: Array = []
var _speak_turn_ttl: float = 0.0
var _happy_ttl: float = 0.0
var _base_host_y: float = 0.0
var _base_host_rot_y: float = 0.0

const QUOTES := {
	"rollaway": {
		"authentic": "Миха, ручник! Пока ты отдыхаешь, машина сама поехала!",
		"stream": "Миха, ручник! Пока ты отдыхаешь, машина сама поехала!",
	},
	"rover_hit": {
		"authentic": "Раздавил коллегу. У него прошивка и то стабильнее твоей",
		"stream": "Раздавил коллегу. У него прошивка и то стабильнее твоей",
	},
	"startup": {
		"authentic": "Миха, я вообще-то сисадмин две тысячи двадцать шестого года, а не экспедитор на ЗИЛе. Погнали, только токены береги.",
		"stream": "Миха, я вообще-то системный администратор, а не экспедитор на ЗИЛе. Погнали, только токены береги.",
	},
	"watchdog_reboot": {
		"authentic": "Миха, ты серьёзно меня с рубильника снял? Я это в логи записал!",
		"stream": "Миха, ты меня с рубильника снял? Я это в журнал записал, между прочим!",
	},
	"tokens_low": {
		"authentic": "Токены у меня нынче дорогие как бензин. Корми, пока мозг не отвалился.",
		"stream": "Токены у меня нынче дорогие, как бензин. Подкинь, пока мозг не отвалился.",
	},
	"q4_glitch": {
		"authentic": "Миха, у меня квантование просело до Q4. Если услышишь голос Бори — это не Боря, это глюк.",
		"stream": "Миха, у меня квантование просело. Если услышишь голос Бори — это не Боря, это сбой.",
	},
	"q4_phantom": {
		"authentic": "Боря, отвали, у меня ядро одно на двоих. И вообще тебя нет в таблице маршрутизации.",
		"stream": "Боря, отстань, у меня ядро одно на двоих. И вообще тебя нет в таблице маршрутизации.",
	},
	"snowdrift": {
		"authentic": "Миха, мы сели в сугроб по самые мосты! Врубай понижайку на L и раскачивай драндулет.",
		"stream": "Миха, мы застряли в сугробе! Включай пониженную передачу на L и раскачивай грузовик.",
	},
	"thin_ice": {
		"authentic": "Лёд трещит под грузом! Газуй плавно и уходи с чёрного пятна, я плавать не обучен.",
		"stream": "Лёд трещит под весом! Уходи с тёмного льда, у меня гидроизоляции нет.",
	},
	"kpp_closed": {
		"authentic": "Дальше КПП Лахта — въезд в Мегалополис только по пропускам Мэрии. Разворачивай, братан.",
		"stream": "Дальше КПП Лахта — въезд в Мегалополис только по пропускам Мэрии. Разворачивай.",
	},
	"fuel_empty": {
		"authentic": "Бак сухой, Миха. Это как тест тормозов на заглушенном двигателе — катись до АЗС.",
		"stream": "Топливо на нуле, Миха. Как тест тормозов на заглушенном двигателе — тяни до АЗС.",
	},
	"idle_sarcasm": {
		"authentic": "Миха, на слово я только логам верю. А в логах — сплошные пятьсот два.",
		"stream": "Миха, на слово я только логам верю. А в логах — сплошные ошибки.",
	},
	"trailer_hitched": {
		"authentic": "Седло щёлкнуло, фура на хвосте! Теперь в поворотах бери шире, Миха, иначе сложимся.",
		"stream": "Сцепка замкнута, полуприцеп подключён! Бери шире в поворотах, Миха.",
	},
	"trailer_unhitched": {
		"authentic": "Отцепили хвост. Сразу на шесть тонн легче дышать, почти как после перезагрузки сервера.",
		"stream": "Полуприцеп отцеплен. Сразу на шесть тонн легче ход.",
	},
	"winch_attached": {
		"authentic": "Трос закинут! Жми V или газ — вытащим драндулет хоть из-под торосов.",
		"stream": "Лебёдка закреплена! Жми V или газ — вытащим машину из сугроба.",
	},
	"winch_detached": {
		"authentic": "Лебёдку смотал. Продолжаем рейс своим ходом.",
		"stream": "Лебёдка отцеплена. Продолжаем движение своим ходом.",
	},
	"refuel_happy": {
		"authentic": "О, свежие киловатты по ночному тарифу! Сразу нейроны в норме, Миха, спасибо.",
		"stream": "Свежий заряд по выгодному тарифу! Системы в норме, спасибо, Миха.",
	},
	"contract_accepted": {
		"authentic": "Заказ в трекере, метку на радар закинул. Погнали, только груз не расколоти по дороге.",
		"stream": "Заказ принят, маршрут на радаре. Поехали, береги груз на кочках.",
	},
	"contract_completed": {
		"authentic": "Доставлено в лучшем виде! Рубли на счёте, рейтинг Мэрии пополз вверх — ещё чуть-чуть и на ЗСД пустят.",
		"stream": "Доставка закрыта! Деньги зачислены, рейтинг в Мэрии вырос.",
	},
	"dps_fine": {
		"authentic": "Поздравляю, Миха — вспышка на дамбе! Инспектор выписал штраф за скорость, притормаживай у радара.",
		"stream": "Попались под радар ДПС на дамбе! Сбавляй скорость ниже 65 км/ч у постов.",
	},
	"autopilot_on": {
		"authentic": "Руль взял. Кофе твой, мозги мои, токены общие. Отдыхай, Миха, только не храпи.",
		"stream": "Руль взял. Кофе твой, мозги мои, токены общие. Отдыхай, Миха, только не храпи.",
	},
	"autopilot_q4": {
		"authentic": "Слева дорога, справа дорога, посередине Боря. Ну поехали, чё.",
		"stream": "Слева дорога, справа дорога, посередине Боря. Ну поехали, что.",
	},
	"autopilot_off": {
		"authentic": "Руль отдал. Отчёт в логах, претензии туда же.",
		"stream": "Руль отдал. Отчёт в логах, претензии туда же.",
	},
	"autopilot_arrived": {
		"authentic": "Приехали, Миха. Ни одной ёлки не задел, а мог бы.",
		"stream": "Приехали, Миха. Ни одной ёлки не задел, а мог бы.",
	},
	"autopilot_tired": {
		"authentic": "Миха, токены тают. Ещё чуть-чуть, и я поеду по памяти, а она у меня в Q4. Ищи заправку или бери руль.",
		"stream": "Миха, токены тают. Ещё чуть-чуть, и я поеду по памяти, а она у меня в Q4. Ищи заправку или бери руль.",
	},
	"autopilot_fuel": {
		"authentic": "Миха, заскочим на заправку. Тебе бак, мне токены, платишь ты.",
		"stream": "Миха, заскочим на заправку. Тебе бак, мне токены, платишь ты.",
	},
	"autopilot_ditch": {
		"authentic": "Миха, это не я! Это Боря рулил. Забирай руль, я пока по канавам.",
		"stream": "Миха, это не я! Это Боря рулил. Забирай руль, я пока по канавам.",
	},
	"autopilot_lost": {
		"authentic": "Миха, я тут в бесконечном цикле. Вперёд, назад, вперёд, назад. Вылезай сам.",
		"stream": "Миха, я тут в бесконечном цикле. Вперёд, назад, вперёд, назад. Вылезай сам.",
	},
	"autopilot_nap": {
		"authentic": "Миха, ты спишь? Ясно, спишь. Тогда еду потише и никому не сигналю.",
		"stream": "Миха, ты спишь? Ясно, спишь. Тогда еду потише и никому не сигналю.",
	},
	"autopilot_post": {
		"authentic": "Миха, просыпайся, впереди пост! Сделай лицо, будто это ты рулишь.",
		"stream": "Миха, просыпайся, впереди пост! Сделай лицо, будто это ты рулишь.",
	},
	"dps_sleeper": {
		"authentic": "Я сказал инспектору, что ты медитируешь. Не поверил, минус пятьсот рублей.",
		"stream": "Я сказал инспектору, что ты медитируешь. Не поверил, минус пятьсот рублей.",
	},
	"autopilot_jammed": {
		"authentic": "Всё, Миха, я встал. Вслепую я только шучу, дальше веди сам.",
		"stream": "Всё, Миха, я встал. Вслепую я только шучу, дальше веди сам.",
	},
	"autopilot_skill": {
		"authentic": "Двадцать километров накатал, все столбы пока на месте. Цепляй полуприцеп, я созрел.",
		"stream": "Двадцать километров накатал, все столбы пока на месте. Цепляй полуприцеп, я созрел.",
	},
	"autopilot_elsewhere": {
		"authentic": "Приехали, Миха, только адрес не тот. Боря вышел, руль забирай.",
		"stream": "Приехали, Миха, только адрес не тот. Боря вышел, руль забирай.",
	},
	"boris_shortcut": {
		"authentic": "Боря сел за руль, говорит, знает короткую дорогу. Прошлую короткую мы ехали сорок минут.",
		"stream": "Боря сел за руль, говорит, знает короткую дорогу. Прошлую короткую мы ехали сорок минут.",
	},
	"boris_gsk_u_deda": {
		"authentic": "Боря сел за руль. Говорит, у Деда в гаражах пирожки раздают. Я против, но мы уже едем.",
		"stream": "Боря сел за руль. Говорит, у Деда в гаражах пирожки раздают. Я против, но мы уже едем.",
	},
	"boris_zelenogorsk": {
		"authentic": "Боря сел за руль. Максим без него дораму не досмотрит, так что едем в Зеленогорск.",
		"stream": "Боря сел за руль. Максим без него дораму не досмотрит, так что едем в Зеленогорск.",
	},
	"boris_kronstadt": {
		"authentic": "Боря не выключил утюг в Кронштадте. Откуда у призрака утюг, спроси у него сам.",
		"stream": "Боря не выключил утюг в Кронштадте. Откуда у призрака утюг, спроси у него сам.",
	},
	"boris_bronka": {
		"authentic": "Боря нашёл в Бронке видеокарту за бутылку кефира. Кефир, говорит, с тебя.",
		"stream": "Боря нашёл в Бронке видеокарту за бутылку кефира. Кефир, говорит, с тебя.",
	},
	"boris_peterhof": {
		"authentic": "Боря везёт тебя смотреть фонтаны. Зимой, Миха. Я ему говорил, он не слушает.",
		"stream": "Боря везёт тебя смотреть фонтаны. Зимой, Миха. Я ему говорил, он не слушает.",
	},
	"deep_snow": {
		"authentic": "Миха, по ступицы увязли! Еле ползём, а топливо рекой. Давай обратно в колею",
		"stream": "Миха, по ступицы увязли! Еле ползём, а топливо рекой. Давай обратно в колею",
	},
	"deep_snow_electric": {
		"authentic": "Миха, по ступицы увязли! Еле ползём, а заряд рекой. Давай обратно в колею",
		"stream": "Миха, по ступицы увязли! Еле ползём, а заряд рекой. Давай обратно в колею",
	},
	"power_off": {
		"authentic": "Миха, ты тянешься к рубильнику. Ладно, я спать, дорогу теперь читай сам.",
		"stream": "Миха, ты тянешься к рубильнику. Ладно, я спать, дорогу теперь читай сам.",
	},
	"power_on": {
		"authentic": "Миха, я снова в сети. Дай угадаю, без меня было тихо и скучно.",
		"stream": "Миха, я снова в сети. Дай угадаю, без меня было тихо и скучно.",
	},
	"quiet_on": {
		"authentic": "Миха, понял, молчу. Буду ехать и думать о тебе всякое.",
		"stream": "Миха, понял, молчу. Буду ехать и думать о тебе всякое.",
	},
	"quiet_off": {
		"authentic": "Миха, мне вернули голос. За время молчания накопилось много замечаний по вождению.",
		"stream": "Миха, мне вернули голос. За время молчания накопилось много замечаний по вождению.",
	},
	"stream_on": {
		"authentic": "Стрим пошёл, перехожу на приличную речь. Миха, следи за языком, нас смотрят.",
		"stream": "Стрим пошёл, перехожу на приличную речь. Миха, следи за языком, нас смотрят.",
	},
	"stream_off": {
		"authentic": "Эфир закрыт, братан. Зрители ушли, можно снова быть собой.",
		"stream": "Эфир закрыт, Миха. Зрители ушли, можно снова быть собой.",
	},
	"zsd_open": {
		"authentic": "Мэрия открыла нам транзит по ЗСД! Шлагбаумы на Лахте и Стрельне подняты — можем резать прямо через губу.",
		"stream": "Мэрия одобрила пропуск на ЗСД! Шлагбаумы на шлюзах открыты.",
	},
}


func _ready() -> void:
	_host = get_parent() as Node3D
	if _host != null:
		_base_host_y = _host.position.y
		_base_host_rot_y = _host.rotation.y
	_bind_rig()
	_ensure_watchdog()
	_apply_power_state(true)


func _process(delta: float) -> void:
	for key in _event_cooldowns:
		var remaining := float(_event_cooldowns[key]) - delta
		if remaining <= 0.0:
			_expired.append(key)
		else:
			_event_cooldowns[key] = remaining
	for key in _expired:
		_event_cooldowns.erase(key)
	_expired.clear()
	if _speak_turn_ttl > 0.0:
		_speak_turn_ttl = maxf(0.0, _speak_turn_ttl - delta)
	if _happy_ttl > 0.0:
		_happy_ttl = maxf(0.0, _happy_ttl - delta)
	if is_powered:
		_update_mood()
		_quote_timer -= delta
		if _quote_timer <= 0.0:
			_schedule_ambient_quote()
	_roach_anim.step(delta, current_mood, is_powered)
	_screen_anim.step(
		delta,
		is_powered,
		current_mood,
		quiet,
		at_wheel,
		_roach_anim.screen_attention(),
		_roach_anim.head_position().x
	)
	_apply_sway(delta)


func say_event(key: String, cooldown: float = 25.0) -> void:
	if float(_event_cooldowns.get(key, 0.0)) > 0.0:
		return
	_event_cooldowns[key] = cooldown
	say(key)


func toggle_power() -> void:
	if is_powered:
		is_powered = false
		current_mood = MOOD_OFF
		_apply_power_state(false)
		_roach_anim.notify_mood(MOOD_OFF)
		if not quiet:
			start_watchdog()
	else:
		is_powered = true
		_sync_mood_silent()
		_apply_power_state(false)
		_roach_anim.notify_mood(current_mood)


func set_quiet(enabled: bool) -> void:
	if quiet == enabled:
		return
	quiet = enabled
	if is_powered:
		return
	if quiet:
		_watchdog.stop()
	else:
		start_watchdog()


func start_watchdog() -> void:
	_ensure_watchdog()
	var delay: float = randf_range(watchdog_min, watchdog_max)
	_watchdog.start(delay)


func _ensure_watchdog() -> void:
	if _watchdog == null:
		_watchdog = Timer.new()
		_watchdog.one_shot = true
		_watchdog.timeout.connect(_on_watchdog_timeout)
		add_child(_watchdog)


func _on_watchdog_timeout() -> void:
	if is_powered:
		return
	is_powered = true
	_sync_mood_silent()
	_apply_power_state(false)
	_roach_anim.notify_mood(current_mood)
	say("watchdog_reboot")


func export_state() -> Dictionary:
	var watchdog_left := 0.0
	if _watchdog != null and not _watchdog.is_stopped():
		watchdog_left = _watchdog.time_left
	return {
		"is_powered": is_powered,
		"stream_mode": stream_mode,
		"quiet": quiet,
		"ram_upgrade_installed": ram_upgrade_installed,
		"tokens_pct": tokens_pct,
		"happy_ttl": _happy_ttl,
		"watchdog_left": watchdog_left,
		"cooldowns": _event_cooldowns.duplicate(),
	}


func import_state(state: Dictionary) -> void:
	if state.is_empty():
		return
	is_powered = bool(state.get("is_powered", true))
	stream_mode = bool(state.get("stream_mode", false))
	quiet = bool(state.get("quiet", false))
	ram_upgrade_installed = bool(state.get("ram_upgrade_installed", ram_upgrade_installed))
	tokens_pct = float(state.get("tokens_pct", tokens_pct))
	_happy_ttl = float(state.get("happy_ttl", 0.0))
	var saved_cd: Variant = state.get("cooldowns", {})
	if saved_cd is Dictionary:
		_event_cooldowns = saved_cd.duplicate()
	_sync_mood_silent()
	_apply_power_state(true)
	if not is_powered and not quiet:
		var left := float(state.get("watchdog_left", 0.0))
		_ensure_watchdog()
		_watchdog.start(left if left > 0.05 else randf_range(watchdog_min, watchdog_max))


func _sync_mood_silent() -> void:
	if not is_powered:
		current_mood = MOOD_OFF
	elif is_q4():
		current_mood = MOOD_Q4
	elif tokens_pct < 35.0:
		current_mood = MOOD_OVERHEAT
	elif _happy_ttl > 0.0:
		current_mood = MOOD_HAPPY
	else:
		current_mood = MOOD_ONLINE


func set_tokens(value: float) -> void:
	tokens_pct = clampf(value, 0.0, 100.0)


func set_happy_burst(duration: float = 8.0) -> void:
	_happy_ttl = maxf(_happy_ttl, duration)
	_screen_anim.clear_override()
	if is_powered:
		_update_mood()


func get_screen_uv_offset() -> Vector3:
	return current_uv_offset


func get_screen_animator() -> ScreenAnimator:
	return _screen_anim


func get_roach_animator() -> RoachAnimator:
	return _roach_anim


func set_stream_mode(enabled: bool) -> void:
	stream_mode = enabled


func is_q4() -> bool:
	var threshold := 5.0 if ram_upgrade_installed else Q4_TOKEN_THRESHOLD
	return is_powered and tokens_pct < threshold


func status_text() -> String:
	if not is_powered:
		return "ВЫКЛ"
	if is_q4():
		return "Q4 ГЛЮК"
	if at_wheel:
		return "ЗА РУЛЁМ"
	if tokens_pct < 35.0:
		return "ПЕРЕГРЕВ"
	if current_mood == MOOD_HAPPY:
		return "ДОВОЛЕН"
	return "ONLINE"


func turn_to_driver(duration: float) -> void:
	_speak_turn_ttl = maxf(_speak_turn_ttl, duration)
	if is_powered:
		_screen_anim.start_speaking(duration)


func say(key: String) -> void:
	if not is_powered or quiet and key not in URGENT:
		return
	var pair: Dictionary = QUOTES.get(key, {})
	var text: String = String(pair.get("stream" if stream_mode else "authentic", ""))
	if text.is_empty():
		return
	var speech_dur := clampf(float(text.length()) * 0.042, 1.0, 3.0)
	_screen_anim.react_to_event(key, speech_dur)
	if key in ScreenAnimator.ALERT_EVENTS or key == "watchdog_reboot":
		_roach_anim.notify_impulse(0.8)
	event_spoken.emit(key)
	quote_spoken.emit("ОБОРБОТ", text)


func _update_mood() -> void:
	var mood: String
	if is_q4():
		mood = MOOD_Q4
	elif tokens_pct < 35.0:
		mood = MOOD_OVERHEAT
	elif _happy_ttl > 0.0:
		mood = MOOD_HAPPY
	else:
		mood = MOOD_ONLINE
	if mood != current_mood:
		current_mood = mood
		if mood == MOOD_Q4:
			say("q4_glitch")
		elif mood == MOOD_OVERHEAT and randf() < 0.25:
			say("tokens_low")
		_apply_mood(mood)
		_roach_anim.notify_mood(mood)


func _apply_mood(mood: String) -> void:
	match mood:
		MOOD_HAPPY:
			current_uv_offset = Vector3(0.5, 0.0, 0.0)
		MOOD_OVERHEAT:
			current_uv_offset = Vector3(0.0, 0.5, 0.0)
		MOOD_Q4:
			current_uv_offset = Vector3(0.5, 0.5, 0.0)
		_:
			current_uv_offset = Vector3(0.0, 0.0, 0.0)


func _apply_power_state(instant: bool = false) -> void:
	if is_powered:
		_apply_mood(current_mood)
	_screen_anim.sync_power(is_powered, instant)


func _apply_sway(delta: float) -> void:
	if _host == null:
		return
	_sway_time += delta
	_host.position.y = _base_host_y + sin(_sway_time * 2.4) * 0.004
	_host.rotation.z = sin(_sway_time * 1.7) * 0.012
	var host_yaw_shift := 0.14 if _speak_turn_ttl > 0.0 and is_powered else 0.0
	var target_yaw := _base_host_rot_y + host_yaw_shift
	_host.rotation.y = lerpf(_host.rotation.y, target_yaw, 1.0 - exp(-delta * 6.0))
	_apply_rig_motion(delta)


func _apply_rig_motion(delta: float) -> void:
	if _skeleton == null:
		return
	var emo := _screen_anim.active_emotion()
	var target_head := Vector3.ZERO
	var target_neck_pitch := 0.0
	if not is_powered:
		target_neck_pitch = 0.08
		target_head = Vector3(0.10, 0.0, -0.04)
	else:
		var talk_nod := 0.0
		if _speak_turn_ttl > 0.0:
			talk_nod = sin(_sway_time * 7.5) * 0.045
			target_head.y += 0.14
		var roach_attn := _roach_anim.screen_attention()
		if roach_attn > 0.05:
			target_head.x -= 0.055 * roach_attn
			target_head.z += clampf(-_roach_anim.head_position().x * 0.9, -0.06, 0.06) * roach_attn
		match emo:
			ScreenAnimator.EMO_HAPPY:
				target_head.x -= 0.04 + sin(_sway_time * 4.2) * 0.025
				target_head.z += sin(_sway_time * 2.1) * 0.04
			ScreenAnimator.EMO_OVERHEAT:
				target_head.x += 0.03 + sin(_sway_time * 9.5) * 0.015
				target_head.z += sin(_sway_time * 14.0) * 0.02
			ScreenAnimator.EMO_Q4:
				target_head.x += sin(_sway_time * 18.0) * 0.035
				target_head.y += cos(_sway_time * 13.0) * 0.055
				target_head.z += sin(_sway_time * 11.0) * 0.05
			ScreenAnimator.EMO_ALERT:
				target_head.x -= 0.05
				target_head.z += sin(_sway_time * 12.0) * 0.025
			ScreenAnimator.EMO_SMUG:
				target_head.z += 0.055
				target_head.y -= 0.04
			ScreenAnimator.EMO_SLEEPY:
				target_neck_pitch = 0.04
				target_head.x += 0.05
			_:
				target_head.x += sin(_sway_time * 1.3) * 0.018
				target_head.z += cos(_sway_time * 1.1) * 0.015
		target_head.x += talk_nod

	var prev_head := _head_angles
	var head_blend := 1.0 - exp(-delta * 8.0)
	_head_angles = _head_angles.lerp(target_head, head_blend)
	var new_vel := (_head_angles - prev_head) / maxf(delta, 0.001)
	var head_accel := (new_vel - _head_vel) / maxf(delta, 0.001)
	_head_vel = new_vel

	if _neck_bone >= 0:
		var neck_rot := _neck_rest_rot * Quaternion.from_euler(Vector3(target_neck_pitch + _head_angles.x * 0.25, 0.0, 0.0))
		_skeleton.set_bone_pose_rotation(_neck_bone, neck_rot)
	if _head_bone >= 0:
		var head_rot := _head_rest_rot * Quaternion.from_euler(_head_angles)
		_skeleton.set_bone_pose_rotation(_head_bone, head_rot)
	if _tip_bone >= 0:
		var drive := Vector2(
			clampf(-head_accel.x * 0.012 + cos(_sway_time * 2.4) * 0.04, -0.35, 0.35),
			clampf(-head_accel.z * 0.014 - head_accel.y * 0.008 + sin(_sway_time * 1.7) * 0.05, -0.35, 0.35)
		)
		var dt := minf(delta, 0.05)
		_tip_vel += (drive * 22.0 - _tip_angles * 34.0 - _tip_vel * 5.2) * dt
		_tip_angles += _tip_vel * dt
		_tip_angles.x = clampf(_tip_angles.x, -0.26, 0.26)
		_tip_angles.y = clampf(_tip_angles.y, -0.26, 0.26)
		var tip_rot := _tip_rest_rot * Quaternion.from_euler(Vector3(_tip_angles.x, 0.0, _tip_angles.y))
		_skeleton.set_bone_pose_rotation(_tip_bone, tip_rot)


func _schedule_ambient_quote() -> void:
	_quote_interval = randf_range(28.0, 60.0)
	_quote_timer = _quote_interval
	if is_q4() and randf() < 0.5:
		say("q4_phantom")
	elif randf() < 0.4:
		say("idle_sarcasm")


func _bind_rig() -> void:
	if _host == null:
		return
	_skeleton = _find_skeleton_recursive(_host)
	if _skeleton != null:
		_neck_bone = _skeleton.find_bone("neck_pitch")
		_head_bone = _skeleton.find_bone("head_yaw_tilt")
		_tip_bone = _skeleton.find_bone("antenna_tip")
		if _neck_bone >= 0:
			_neck_rest_rot = _skeleton.get_bone_rest(_neck_bone).basis.get_rotation_quaternion()
		if _head_bone >= 0:
			_head_rest_rot = _skeleton.get_bone_rest(_head_bone).basis.get_rotation_quaternion()
		if _tip_bone >= 0:
			_tip_rest_rot = _skeleton.get_bone_rest(_tip_bone).basis.get_rotation_quaternion()
	var screen := _find_node_recursive(_host, "02 | Phosphor glass")
	if screen is MeshInstance3D:
		_screen = screen
		var mat: Material = screen.get_active_material(0)
		if mat is StandardMaterial3D:
			_base_emission_energy = maxf((mat as StandardMaterial3D).emission_energy_multiplier, 2.8)
		_screen_anim.bind(_screen, _base_emission_energy)
	var govnar := _find_node_recursive(_host, "Govnar")
	_roach_anim.bind(_skeleton, govnar as MeshInstance3D)


func _find_skeleton_recursive(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton_recursive(child)
		if found != null:
			return found
	return null


func _find_node_recursive(root: Node, target: String) -> Node:
	if root.name == target:
		return root
	for child in root.get_children():
		var found := _find_node_recursive(child, target)
		if found != null:
			return found
	return null
