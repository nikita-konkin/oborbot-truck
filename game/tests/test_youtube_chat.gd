extends SceneTree
## Проверяет чат YouTube на поддельных ответах и локальном HTTP-сервере.

const YoutubeChat := preload("res://scripts/youtube_chat.gd")
const CONFIG := "user://youtube_test.cfg"

var failures := 0
var server := TCPServer.new()
var requests: Array[String] = []
var answers: Array = []
var peers: Array[StreamPeerTCP] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	_missing_file_is_explained()
	_video_link_forms_are_read()
	_bad_key_is_refused()
	_video_without_chat_is_explained()
	_history_is_not_replayed()
	_text_message_is_parsed()
	_super_chat_is_a_donation()
	_polling_waits_as_told()
	_quota_error_stops_the_source()
	_ended_stream_stops_the_source()
	_offline_stream_stops_the_source()
	_network_failure_waits_longer_each_time()
	_network_failure_gives_up_at_last()
	_garbage_answer_is_survived()
	await _talks_to_a_server()
	print("YouTube chat failures ", failures)
	quit(1 if failures else 0)


func _config(key: String, video: String) -> void:
	var file := ConfigFile.new()
	file.set_value("youtube", "key", key)
	file.set_value("youtube", "video", video)
	file.save(CONFIG)


func _chat() -> Node:
	_config("Test-key_123", "https://youtu.be/abcdefghijk")
	return YoutubeChat.new(CONFIG)


func _chatting() -> Node:
	var chat := _chat()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _video("chat-1"))
	return chat


func _video(chat_id: String) -> String:
	return JSON.stringify({"items": [{"liveStreamingDetails": {"activeLiveChatId": chat_id}}]})


func _page(items: Array, token := "next", millis := 4000) -> String:
	return JSON.stringify({"nextPageToken": token, "pollingIntervalMillis": millis, "items": items})


func _text(text: String) -> Dictionary:
	return {"id": "m-" + text, "snippet": {"type": "textMessageEvent", "textMessageDetails": {"messageText": text}}, "authorDetails": {"channelId": "UC1", "displayName": "Вася"}}


func _error(reason: String) -> String:
	return JSON.stringify({"error": {"code": 403, "errors": [{"reason": reason}]}})


func _missing_file_is_explained() -> void:
	var chat := YoutubeChat.new("user://nothing.cfg")
	_check(chat.status().contains("youtube.cfg"), "Missing file was not explained")
	chat.free()


func _video_link_forms_are_read() -> void:
	var chat := _chat()
	var wrong := ["abcdefghijk", "https://www.youtube.com/watch?v=abcdefghijk&t=5", "youtube.com/live/abcdefghijk?si=x", "https://youtu.be/abcdefghijk"].filter(func(link: String) -> bool: return chat.video_id(link) != "abcdefghijk")
	_check(wrong.is_empty(), "Links were not read: %s" % [wrong])
	chat.free()


func _bad_key_is_refused() -> void:
	_config("bad key\r\nHost: x", "abcdefghijk")
	var chat := YoutubeChat.new(CONFIG)
	_check(chat.stopped(), "Broken key was not refused")
	chat.free()


func _video_without_chat_is_explained() -> void:
	var chat := _chat()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"items": [{}]}))
	_check(chat.status().contains("нет активного чата"), "Absent chat was not explained")
	chat.free()


func _history_is_not_replayed() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([_text("старое")]))
	_check(chat.poll(0.0).is_empty(), "History was not skipped")
	chat.free()


func _text_message_is_parsed() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([]))
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([_text("!дпс")]))
	_check(chat.poll(0.0) == [{"id": "UC1", "name": "Вася", "text": "!дпс", "kind": "text", "amount": 0.0, "currency": ""}], "Message was not parsed")
	chat.free()


func _super_chat_is_a_donation() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([]))
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([{"snippet": {"type": "superChatEvent", "superChatDetails": {"amountMicros": "1750000", "currency": "USD", "userComment": "держи"}}, "authorDetails": {"channelId": "UC2", "displayName": "Оля"}}]))
	_check(chat.poll(0.0) == [{"id": "UC2", "name": "Оля", "text": "держи", "kind": "donation", "amount": 1.75, "currency": "USD"}], "Super Chat was not parsed")
	chat.free()


func _polling_waits_as_told() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, _page([], "next", 25000))
	_check(is_equal_approx(chat.wait_left(), 25.0), "Polling interval was not honoured")
	chat.free()


func _quota_error_stops_the_source() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 403, _error("quotaExceeded"))
	_check(chat.stopped() and chat.status().contains("Квота"), "Quota error did not stop the source")
	chat.free()


func _ended_stream_stops_the_source() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 403, _error("liveChatEnded"))
	_check(chat.stopped() and chat.status().contains("закончился"), "Ended chat did not stop the source")
	chat.free()


func _offline_stream_stops_the_source() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, JSON.stringify({"offlineAt": "2026-12-25T00:00:00Z", "items": []}))
	_check(chat.stopped(), "Offline stream did not stop the source")
	chat.free()


func _network_failure_waits_longer_each_time() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	var first: float = chat.wait_left()
	chat.handle(HTTPRequest.RESULT_TIMEOUT, 0, "")
	_check(chat.wait_left() > first, "Pause did not grow")
	chat.free()


func _network_failure_gives_up_at_last() -> void:
	var chat := _chatting()
	for i in YoutubeChat.TRIES:
		chat.handle(HTTPRequest.RESULT_CANT_CONNECT, 0, "")
	_check(chat.stopped(), "Retries were not bounded")
	chat.free()


func _garbage_answer_is_survived() -> void:
	var chat := _chatting()
	chat.handle(HTTPRequest.RESULT_SUCCESS, 200, "<html>")
	_check(not chat.stopped(), "Garbage answer was not retried")
	chat.free()


func _talks_to_a_server() -> void:
	server.listen(0, "127.0.0.1")
	answers = [_video("chat-9"), _page([], "p1", 10), _page([_text("привет")], "p2", 10)]
	_config("Test-key_123", "abcdefghijk")
	var chat := YoutubeChat.new(CONFIG, "http://127.0.0.1:%d" % server.get_local_port(), 0.01)
	root.add_child(chat)
	var heard: Array[Dictionary] = []
	var deadline := Time.get_ticks_msec() + 8000
	while heard.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
		_serve()
		heard.append_array(chat.poll(0.05))
	_check(heard.size() == 1 and heard[0].text == "привет", "Message did not arrive over HTTP")
	_check(requests.size() >= 3 and requests[2].begins_with("GET /liveChat/messages?part=id%2Csnippet%2CauthorDetails&liveChatId=chat-9&pageToken=p1"), "Page token was not sent")
	_check(requests.all(func(request: String) -> bool: return not request.get_slice("\r\n", 0).contains("Test-key_123") and request.to_lower().contains("x-goog-api-key: test-key_123")), "Key did not stay out of the address")
	chat.free()
	server.stop()


func _serve() -> void:
	if server.is_connection_available():
		peers.append(server.take_connection())
	for peer: StreamPeerTCP in peers.duplicate():
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or peer.get_available_bytes() == 0:
			continue
		requests.append(peer.get_utf8_string(peer.get_available_bytes()))
		var body: String = answers.pop_front() if not answers.is_empty() else _page([])
		peer.put_data(("HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % [body.to_utf8_buffer().size(), body]).to_utf8_buffer())
		peers.erase(peer)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
