extends Node
## Live chat of a YouTube stream read through YouTube Data API v3: finds the
## chat of the video, then polls it no faster than the server asks. The key
## goes only in a request header and is never printed.

const API := "https://www.googleapis.com/youtube/v3"
const INTERVAL_S := 10.0
const TRIES := 8
const PAUSE_S := 5.0
const PAUSE_LIMIT_S := 120.0
const TIMEOUT_S := 10.0
const FATAL := {
	"quotaExceeded": "Квота YouTube на сутки исчерпана",
	"dailyLimitExceeded": "Квота YouTube на сутки исчерпана",
	"liveChatEnded": "Эфир закончился, чат закрыт",
	"liveChatNotFound": "Чат эфира не найден",
	"liveChatDisabled": "В этом эфире чат выключен",
	"keyInvalid": "YouTube не принял ключ",
	"forbidden": "YouTube не даёт читать этот чат по ключу",
}

var _key := ""
var _video := ""
var _base: String
var _interval: float
var _chat := ""
var _page := ""
var _started := false
var _stopped := false
var _status := "Подключаюсь к YouTube…"
var _wait := 0.0
var _failures := 0
var _busy := false
var _heard: Array[Dictionary] = []
var _request: HTTPRequest = null


func _init(path := "user://youtube.cfg", base := API, interval := INTERVAL_S) -> void:
	_base = base
	_interval = interval
	var file := ConfigFile.new()
	if file.load(path) != OK:
		_stop("Нет файла user://youtube.cfg с ключом и ссылкой на эфир")
		return
	_key = str(file.get_value("youtube", "key", "")).strip_edges()
	_video = video_id(str(file.get_value("youtube", "video", "")).strip_edges())
	_interval = maxf(interval, float(str(file.get_value("youtube", "interval", interval))))
	if RegEx.create_from_string("^[A-Za-z0-9_-]+$").search(_key) == null:
		_stop("В youtube.cfg нет ключа или в нём лишние знаки")
	elif _video.is_empty():
		_stop("В youtube.cfg нет ссылки на эфир")


func _ready() -> void:
	_request = HTTPRequest.new()
	_request.timeout = TIMEOUT_S
	_request.use_threads = true
	_request.max_redirects = 0
	_request.request_completed.connect(func(result: int, code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
		_busy = false
		handle(result, code, body.get_string_from_utf8()))
	add_child(_request)


func video_id(link: String) -> String:
	var found := RegEx.create_from_string("(?:^|[?&]v=|youtu\\.be/|/live/|/shorts/|/embed/)([A-Za-z0-9_-]{11})(?:$|[?&#/])").search(link)
	return "" if found == null else found.get_string(1)


func status() -> String:
	return _status


func stopped() -> bool:
	return _stopped


func wait_left() -> float:
	return _wait


func poll(delta: float) -> Array[Dictionary]:
	if not _stopped and not _busy and _request != null:
		_wait -= delta
		if _wait <= 0.0:
			_send()
	var heard := _heard
	_heard = []
	return heard


func handle(result: int, code: int, body: String) -> void:
	if _stopped:
		return
	if result != HTTPRequest.RESULT_SUCCESS:
		_retry("Нет связи с YouTube")
		return
	var json := JSON.new()
	var data: Dictionary = json.data if json.parse(body) == OK and json.data is Dictionary else {}
	if code != 200:
		_refuse(code, data)
	elif not data.get("items") is Array and not data.has("offlineAt"):
		_retry("YouTube прислал непонятный ответ")
	elif _chat.is_empty():
		_find(data.get("items", []))
	else:
		_read(data)


func _send() -> void:
	var url := _base + "/videos?part=liveStreamingDetails&id=" + _video
	if not _chat.is_empty():
		url = _base + "/liveChat/messages?part=id%2Csnippet%2CauthorDetails&liveChatId=" + _chat.uri_encode()
		if not _page.is_empty():
			url += "&pageToken=" + _page.uri_encode()
	_busy = _request.request(url, ["x-goog-api-key: " + _key]) == OK
	if not _busy:
		_retry("Нет связи с YouTube")


func _refuse(code: int, data: Dictionary) -> void:
	var error: Dictionary = data.get("error") if data.get("error") is Dictionary else {}
	var errors: Array = error.get("errors") if error.get("errors") is Array else []
	var reason := str(errors[0].get("reason", "")) if not errors.is_empty() and errors[0] is Dictionary else ""
	if FATAL.has(reason):
		_stop(FATAL[reason])
	elif code == 429 or code >= 500 or reason == "rateLimitExceeded":
		_retry("YouTube просит подождать")
	else:
		_stop("YouTube отказал, код %d" % code)


func _find(items: Array) -> void:
	if items.is_empty():
		_stop("Видео по ссылке не найдено")
		return
	var details: Variant = items[0].get("liveStreamingDetails") if items[0] is Dictionary else null
	_chat = str(details.get("activeLiveChatId", "")) if details is Dictionary else ""
	if _chat.is_empty():
		_retry("У видео пока нет активного чата эфира")
		return
	_failures = 0
	_wait = 0.0
	_status = "YouTube: чат эфира подключён"


func _read(data: Dictionary) -> void:
	if data.has("offlineAt"):
		_stop(FATAL.liveChatEnded)
		return
	_failures = 0
	_status = "YouTube: чат эфира подключён"
	_page = str(data.get("nextPageToken", ""))
	_wait = maxf(_interval, float(str(data.get("pollingIntervalMillis", 0))) / 1000.0)
	# The first page is the history written before the game started listening.
	if _started:
		for item: Variant in data.items:
			_hear(item)
	_started = true


func _hear(item: Variant) -> void:
	if not item is Dictionary or not item.get("snippet") is Dictionary or not item.get("authorDetails") is Dictionary:
		return
	var snippet: Dictionary = item.snippet
	var kind := str(snippet.get("type", ""))
	var details: Variant = snippet.get({"textMessageEvent": "textMessageDetails", "superChatEvent": "superChatDetails", "superStickerEvent": "superStickerDetails"}.get(kind, ""))
	if not details is Dictionary:
		return
	var paid := kind != "textMessageEvent"
	_heard.append({
		"id": str(item.authorDetails.get("channelId", "")), "name": str(item.authorDetails.get("displayName", "")),
		"text": str(details.get("userComment" if paid else "messageText", "")), "kind": "donation" if paid else "text",
		"amount": float(str(details.get("amountMicros", 0))) / 1000000.0, "currency": str(details.get("currency", "")),
	})


func _retry(reason: String) -> void:
	_failures += 1
	if _failures >= TRIES:
		_stop(reason + " · попытки кончились, переключи настройку заново")
		return
	_wait = minf(PAUSE_LIMIT_S, PAUSE_S * pow(2.0, _failures - 1))
	_status = "%s · повтор через %d с" % [reason, int(_wait)]


func _stop(reason: String) -> void:
	_stopped = true
	_status = reason
