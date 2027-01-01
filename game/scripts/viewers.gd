extends Node
## Viewers of a stream living on the Ring: takes lines from a chat source, lets
## residents onto radio channel 15, runs their votes and turns their gifts into
## Oborbot's tokens. Chat text is only shown, never acted upon as data.

const ImitationChat := preload("res://scripts/imitation_chat.gd")
const RutubeChat := preload("res://scripts/rutube_chat.gd")
const YoutubeChat := preload("res://scripts/youtube_chat.gd")
const ViewersPanel := preload("res://scripts/viewers_panel.gd")
const COOLDOWN_S := 30.0
const RADIO_PAUSE_S := 6.0
const QUEUE_LIMIT := 5
const VOTE_S := 45.0
const VOTE_PAUSE_S := Vector2(360.0, 480.0)
const VOTE_KEY := KEY_F2
const RUBLES_PER_TOKEN := 20.0
const DONATION_CAP := 15.0
const RUBLE_RATES := {"RUB": 1.0, "USD": 80.0, "EUR": 90.0, "BYN": 25.0, "KZT": 0.15, "UAH": 2.0}
const PATROL_NEAR_M := 900.0
const PATROL_MISTAKE := 0.2
const BONUS_RUBLES := 150.0
const BONUS_TOKENS := 6.0
const JOKES: Array[String] = [
	"Прогноз по заливу: ночью темно, местами очень. Днём то же самое, но по московскому времени",
	"В Кронштадте открыли бесплатную парковку. Найти её пока не удалось",
	"Робот-доставщик вежливо уступил дорогу сугробу и стоит там с ноября",
	"Мэрия сообщает: дамба расчищена. Дамба просит уточнить, какая именно",
	"Лёд на заливе крепкий, заверил эксперт из тёплого кабинета",
	"Нейросеть предсказала конец пробки на ЗСД. Потом сама в неё встала",
	"Пропала метель, особые приметы: белая, воет. Нашедших просим не возвращать",
	"Дорогие водители, если навигатор ведёт вас в прорубь, попробуйте с ним не согласиться",
]

var game: Node
var settings: GraphicsSettings
var source: Node = null
var vote := ViewerVote.new()
var panel: Control = ViewersPanel.new()
var luck := RandomNumberGenerator.new()
var messages := 0
var _filter := ChatFilter.new()
var _queue: Array[Array] = []
var _cooldowns := {}
var _clock := 0.0
var _radio_wait := 0.0
var _chat_wait := 0.0
var _archive := 0.0
var _vote_wait := 0.0
var _blizzard := true
var _joke := 0


func _init(host: Node, preferences: GraphicsSettings) -> void:
	game = host
	settings = preferences
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	panel.viewers = self
	game.hud.add_child(panel)
	apply()


func _exit_tree() -> void:
	panel.queue_free()


func apply() -> void:
	if source != null:
		source.queue_free()
		source = null
	messages = 0
	_chat_wait = 0.0
	_archive = 0.0
	_cooldowns.clear()
	_queue.clear()
	vote.open(0.0)
	_vote_wait = luck.randf_range(VOTE_PAUSE_S.x, VOTE_PAUSE_S.y)
	if settings.audience == 0:
		return
	match settings.audience:
		1: source = ImitationChat.new()
		2: source = YoutubeChat.new()
		3:
			if settings.mobile:
				return
			source = RutubeChat.new(settings.stream_id)
		_: return
	add_child(source)


func status() -> String:
	if settings.mobile and settings.audience == 3:
		return GraphicsSettings.MOBILE_RUTUBE
	return "" if source == null else "%s · новых сообщений: %d" % [source.status(), messages]


func _process(delta: float) -> void:
	if source == null:
		return
	var heard: Array[Dictionary] = source.poll(delta)
	if get_tree().paused:
		messages += heard.size()
		return
	for line in heard:
		receive(line)
	step(delta)


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo and event.physical_keycode == VOTE_KEY and not get_tree().paused:
		open_vote()


func receive(line: Dictionary) -> void:
	if settings.audience == 0:
		return
	messages += 1
	var author := str(line.id)
	if line.kind == "donation":
		_thank(author, str(line.name), float(line.amount), str(line.currency))
		return
	var text := str(line.text).strip_edges()
	var command := text.get_slice(" ", 0).to_lower()
	var rest := text.substr(command.length()).strip_edges()
	if command == "!голос":
		if rest.is_valid_int():
			vote.cast(author, rest.to_int())
		return
	if command not in ["!рация", "!груз", "!дпс"] or game._quiet() or float(_cooldowns.get(author, 0.0)) > _clock:
		return
	var resident := Resident.new(author, str(line.name))
	var portrait: Dictionary = line.get("portrait", {})
	if command == "!рация":
		var words := _filter.clean(rest)
		if words.is_empty():
			return
		_radio(resident.label, words, portrait)
	elif command == "!дпс":
		_radio(resident.label, police_report(), portrait)
	else:
		var title := "Заказ соседа: %s · %s" % [resident.call_sign, resident.home]
		if not game.career.offer_viewer_job(title):
			return
		game.hud.show_notice("ЗАКАЗ ЗРИТЕЛЯ", title + " · смотри заказы [J]", 6.0, Journal.VIEWERS)
		_radio(resident.label, "Подбрось груз по-соседски, заказ уже на бирже", portrait)
	_cooldowns[author] = _clock + COOLDOWN_S


func step(delta: float) -> void:
	if settings.audience == 0:
		return
	_clock += delta
	_radio_wait = maxf(0.0, _radio_wait - delta)
	if game._quiet():
		_queue.clear()
		vote.open(0.0)
		return
	if source is RutubeChat:
		_relay(delta)
	if vote.is_open():
		if vote.step(delta):
			_decide()
	else:
		_vote_wait -= delta
		if _vote_wait <= 0.0:
			open_vote()
	if _radio_wait == 0.0 and not _queue.is_empty():
		var said: Array = _queue.pop_front()
		game.hud.add_chat_message(said[0], said[1], 18.0, Journal.VIEWERS, said[2])
		_radio_wait = RADIO_PAUSE_S


func _relay(delta: float) -> void:
	_chat_wait = maxf(0.0, _chat_wait - delta)
	if source.feed.is_empty() or _chat_wait > 0.0:
		return
	var fresh: bool = not source.feed.back().past
	if not fresh:
		_archive += delta
		if _archive < 3.0:
			return
	while not source.feed.is_empty() and source.feed.front().past and (fresh or source.feed.size() > 2):
		source.feed.pop_front()
	while not source.feed.is_empty():
		var row: Dictionary = source.feed.pop_front()
		if not row.past and row.text.get_slice(" ", 0).to_lower() in ["!рация", "!голос", "!груз", "!дпс"]:
			continue
		var label := "RUTUBE · ИСТОРИЯ" if row.past else "RUTUBE · ЭФИР"
		game.hud.add_chat_message("%s · %s" % [label, row.name], row.text, 16.0, Journal.VIEWERS, row.portrait)
		_chat_wait = 3.0
		return


func open_vote() -> void:
	if settings.audience == 0 or vote.is_open() or game._quiet():
		return
	_blizzard = not game.weather.is_blizzard()
	vote.open(VOTE_S)
	_vote_wait = luck.randf_range(VOTE_PAUSE_S.x, VOTE_PAUSE_S.y)


func options() -> Array[String]:
	return ["метель" if _blizzard else "ясное небо", "анекдот по радио", "сюрприз: подарок или пакость"]


func police_report(roll := luck.randf()) -> String:
	var post := ""
	var distance := INF
	for id: String in DpsPatrol.POST_IDS:
		var reach: float = Vector2(game.truck.global_position.x, game.truck.global_position.z).distance_to(Vector2(game.world.poi_position(id).x, game.world.poi_position(id).z))
		if reach < distance:
			distance = reach
			post = str(game.world.pois[id].name)
	var mistaken := roll < PATROL_MISTAKE
	if distance <= PATROL_NEAR_M:
		return "По ДПС вроде чисто, можно не красться" if mistaken else "ДПС рядом: %s, метров %d, сбавляй" % [post, roundi(distance / 50.0) * 50]
	return "ДПС прямо за поворотом, сам видел! Кажется" if mistaken else "Рядом чисто. Ближайший патруль: %s, %.1f км" % [post, distance / 1000.0]


func surprise() -> void:
	match luck.randi() % 4:
		0:
			var gain: float = game.economy.replenish(BONUS_TOKENS)
			game.hud.show_notice("ПОДАРОК ЗРИТЕЛЕЙ", "Оборботу %s токенов" % game.economy.bonus(gain) if gain > 0.0 else "Запас токенов полон", 5.5, Journal.VIEWERS)
		1:
			game.economy.rubles += BONUS_RUBLES
			game.hud.show_notice("ПОДАРОК ЗРИТЕЛЕЙ", "Скинулись на солярку: +%d ₽" % BONUS_RUBLES, 5.5, Journal.VIEWERS)
		2:
			game.hud.frost_level = 0.6
			game.hud.show_notice("ПАКОСТЬ ЗРИТЕЛЕЙ", "Стекло прихватило инеем · P дворники", 5.5, Journal.VIEWERS)
		_:
			game.hud.add_rose_postcard()
			game.hud.show_notice("ПАКОСТЬ ЗРИТЕЛЕЙ", "Открытка на лобовом · P дворники", 5.5, Journal.VIEWERS)


func _decide() -> void:
	var choice := vote.winner()
	match choice:
		1:
			game.weather.set_blizzard(_blizzard)
		2:
			_radio("Радио «Залив» · FM 102.4", JOKES[_joke % JOKES.size()])
			_joke += 1
		3:
			surprise()
	if choice:
		game.hud.show_notice("ГОЛОСОВАНИЕ", "Зрители выбрали: " + options()[choice - 1], 5.5, Journal.VIEWERS)


func _thank(author: String, name: String, amount: float, currency: String) -> void:
	var tokens := clampf(amount * float(RUBLE_RATES.get(currency, 1.0)) / RUBLES_PER_TOKEN, 0.0, DONATION_CAP)
	if tokens <= 0.0:
		return
	var gain: float = game.economy.replenish(tokens)
	if not game._quiet():
		_radio("Донат · " + Resident.new(author, name).label, "Закинули Оборботу на токены: %s. Держитесь там!" % game.economy.bonus(gain) if gain > 0.0 else "Держитесь там!")


func _radio(speaker: String, text: String, portrait := {}) -> void:
	_queue.append([speaker, text, portrait])
	while _queue.size() > QUEUE_LIMIT:
		_queue.pop_front()
