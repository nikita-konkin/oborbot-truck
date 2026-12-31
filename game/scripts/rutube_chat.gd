extends Node
## Reads a public RUTUBE chat in an isolated browser window.

const SNAPSHOT := """
(() => {
 const box = document.querySelector('.bull-chat-module__messages');
 if (!box) return /access blocked|access to resource was blocked|доступ ограничен|403 forbidden/i.test(document.title+" "+document.body?.innerText) ? 'blocked' : 'waiting';
 const rows = [...box.querySelectorAll('.bull-message-module__message')];
 const fresh = [];
 for (const row of rows.slice(-100)) {
   let node = row[Object.keys(row).find(k => k.startsWith('__reactFiber$'))];
   let m;
   for (let i=0; node && i<8; i++,node=node.return) {
     m=node.memoizedProps?.message;
     if (m?.user && m.id && typeof m.text==='string') break;
     m=null;
   }
   if (!m?.user?.id || !m.user.name || !m.text || !m.created_ts_real) continue;
   if (row.dataset.oborbotSeen===String(m.id)) continue;
   row.dataset.oborbotSeen=String(m.id);
   fresh.push({avatar:m.user.avatarUrl||'',id:String(m.id),author:String(m.user.id),name:m.user.name,text:m.text,sent:Number(m.created_ts_real)});
 }
 return fresh;
})()
"""

static var _slot := 0
var history := 0
var feed: Array[Dictionary] = []
var _filter := ChatFilter.new()
var _stream: String
var _socket := WebSocketPeer.new()
var _pid := -1
var _port := ""
var _session := ""
var _state := "Открываю чат RUTUBE…"
var _wait := 0.0
var _idle := 0.0
var _timeout := 25.0
var _pending := false
var _seen := {}
var _since := floori(Time.get_unix_time_from_system())
var _connected := false


func _init(id: String) -> void:
	_stream = id


static func stream(url: String) -> String:
	var pattern := RegEx.new()
	pattern.compile(r"^(?:https://)?(?:www\.)?rutube\.ru/(?:live/(?:video|chat)|video)/([a-f0-9]{32})/?(?:[?#].*)?$")
	var found := pattern.search(url.strip_edges().to_lower())
	return found.get_string(1) if found else ""


func _ready() -> void:
	if stream("rutube.ru/video/" + _stream) != _stream or _stream.length() != 32:
		_stop("Вставьте ссылку на эфир RUTUBE")
		return
	var browser := _browser()
	if browser.is_empty():
		_stop("Для чата установите Edge или Chrome")
		return
	_slot = 1 - _slot
	var folder := OS.get_cache_dir().path_join("Oborbot/Rutube%d" % _slot)
	_port = folder.path_join("DevToolsActivePort")
	if FileAccess.file_exists(_port) and DirAccess.remove_absolute(_port) != OK:
		_stop("Профиль чата занят. Повторите подключение")
		return
	_pid = OS.create_process(browser, ["--headless=new", "--no-first-run", "--no-default-browser-check", "--disable-background-networking", "--inprivate", "--incognito", "--user-data-dir=" + folder, "--remote-debugging-port=0", "about:blank"])
	if _pid < 0:
		_stop("Не удалось открыть браузер для чата")


func _browser() -> String:
	var paths := ["/Applications/Google Chrome.app/Contents/MacOS/Google Chrome", "/Applications/Microsoft Edge.app/Contents/MacOS/Microsoft Edge", "/usr/bin/chromium", "/usr/bin/google-chrome"]
	if OS.get_name() == "Windows":
		paths.clear()
		for key in ["ProgramFiles(x86)", "ProgramFiles", "LOCALAPPDATA"]:
			if OS.has_environment(key):
				paths.append(OS.get_environment(key).path_join("Microsoft/Edge/Application/msedge.exe"))
				paths.append(OS.get_environment(key).path_join("Google/Chrome/Application/chrome.exe"))
	for path: String in paths:
		if FileAccess.file_exists(path):
			return path
	return ""


func status() -> String:
	return "%s · в истории: %d" % [_state, history] if history > 0 else _state


func poll(delta: float) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if _pid < 0:
		return lines
	_timeout -= delta
	if not _port.is_empty() and not OS.is_process_running(_pid):
		_pid = -1
		_stop("Браузер чата закрыт. Подключитесь снова")
		return lines
	if _timeout <= 0.0:
		_stop("Чат недоступен. Проверьте эфир и повторите подключение")
		return lines
	if not _port.is_empty():
		if FileAccess.file_exists(_port):
			var address := FileAccess.get_file_as_string(_port).split("\n")
			if address.size() >= 2 and address[1].begins_with("/devtools/browser/"):
				_port = ""
				if _socket.connect_to_url("ws://127.0.0.1:%d%s" % [int(address[0]), address[1].strip_edges()]) != OK:
					_stop("Не удалось открыть канал чата")
		return lines
	var previous := _socket.get_ready_state()
	_socket.poll()
	if _socket.get_ready_state() == WebSocketPeer.STATE_CLOSED:
		_stop("Связь с браузером прервана. Подключитесь снова")
		return lines
	if _socket.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return lines
	if previous == WebSocketPeer.STATE_CONNECTING:
		_send(1, "Target.createTarget", {"url":"https://rutube.ru/live/chat/" + _stream + "/"})
	while _socket.get_available_packet_count() > 0:
		var packet = JSON.parse_string(_socket.get_packet().get_string_from_utf8())
		if not packet is Dictionary or not packet.has("id"):
			continue
		var result: Dictionary = packet.get("result", {})
		match int(packet.id):
			1:
				_send(2, "Target.attachToTarget", {"targetId":result.get("targetId",""),"flatten":true})
			2:
				_session = result.get("sessionId","")
			3:
				_pending = false
				var data = result.get("result", {}).get("value", "")
				if data is Array:
					_connected = true
					_state = "RUTUBE подключён"
					_timeout = 15.0
					lines.append_array(read(data))
				elif data == "blocked":
					_stop("RUTUBE ограничил доступ с этой сети")
					return lines
				elif _connected:
					_state = "Ожидаю восстановления чата RUTUBE…"
	_wait -= delta
	if _connected and refresh(delta):
		_send(5, "Page.reload", {})
		_wait = 1.0
	elif not _session.is_empty() and not _pending and _wait <= 0.0:
		_wait = 0.6
		_pending = true
		_send(3, "Runtime.evaluate", {"expression":SNAPSHOT,"returnByValue":true})
	return lines


func refresh(delta: float) -> bool:
	_idle += delta
	if _idle < 30.0:
		return false
	_idle = 0.0
	return true


func read(rows: Array) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	for row in rows:
		if not row is Dictionary or not row.has_all(["id","author","name","text"]) or _seen.has(row.id):
			continue
		if not row.get("sent") is float and not row.get("sent") is int:
			continue
		_idle = 0.0
		_seen[row.id] = true
		if _seen.size() > 1000:
			_seen.erase(_seen.keys()[0])
		var portrait := {"author":str(row.author).left(96), "url":str(row.get("avatar", ""))}
		var words := _filter.clean(str(row.text).left(512))
		if not words.is_empty():
			var author := _filter.clean(str(row.name).left(64))
			feed.append({"portrait":portrait, "name":author.left(26) if author else "Зритель", "text":words, "past":row.sent < _since, "sent":row.sent})
			feed.sort_custom(func(a, b): return a.sent < b.sent)
			if feed.size() > 8:
				feed.pop_front()
		if row.sent < _since:
			history += 1
			continue
		lines.append({"portrait":portrait, "kind":"message","id":"rutube:" + str(row.author).left(96),"name":str(row.name).left(64),"text":str(row.text).left(512)})
	return lines


func _send(id: int, method: String, params: Dictionary) -> void:
	var packet := {"id":id,"method":method,"params":params}
	if not _session.is_empty() and id in [3, 5]:
		packet.sessionId = _session
	_socket.send_text(JSON.stringify(packet))


func _stop(reason: String) -> void:
	_state = reason
	if _socket.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_send(4, "Browser.close", {})
		_socket.poll()
		_socket.close()
	elif _pid > 0 and OS.is_process_running(_pid):
		OS.kill(_pid)
	_pid = -1


func _exit_tree() -> void:
	_stop("")
