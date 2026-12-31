extends SceneTree

const Chat := preload("res://scripts/rutube_chat.gd")


func _init() -> void:
	var id := "1ac4265d1995ebdb65d26dd13ffc6849"
	var errors := 0
	for url in ["https://rutube.ru/live/video/" + id + "/?r=123", "https://rutube.ru/live/chat/" + id, "rutube.ru/video/" + id + "/"]:
		if Chat.stream(url) != id:
			push_error("RUTUBE link was not recognised")
			errors += 1
	for url in ["https://rutube.ru.example/video/" + id, "https://rutube.ru/channel/42", "https://rutube.ru/video/" + id + "/extra", ""]:
		if Chat.stream(url) != "":
			push_error("Invalid RUTUBE link was not rejected")
			errors += 1
	var chat := Chat.new("")
	var past := {"id":"44","author":"42","name":"Миха","text":"!груз","sent":1}
	if not chat.read([past,past]).is_empty() or chat.history != 1:
		push_error("Old RUTUBE messages did not stay in history")
		errors += 1
	var row := {"sent":Time.get_unix_time_from_system(),"id":"1","author":"42","name":"Миха","text":"!голос 2"}
	row.avatar = "https://pic.rtbcdn.ru/user/ab/123.jpg"
	var lines := chat.read([{},row,row])
	if lines.size() != 1 or lines[0].id != "rutube:42" or lines[0].text != "!голос 2":
		push_error("Chat did not deliver a unique vote")
		errors += 1
	if not chat.read([row]).is_empty():
		push_error("Repeated message was not ignored")
		errors += 1
	if chat.feed.size() != 2 or not chat.feed[0].past or chat.feed[1].past or chat.feed[1].text != "!голос 2":
		push_error("Overlay did not distinguish history from live messages")
		errors += 1
	if chat.refresh(29.0) or not chat.refresh(1.0) or chat.refresh(0.1):
		push_error("A quiet chat did not refresh once after thirty seconds")
		errors += 1
	if not lines[0].has("portrait") or not chat.feed.back().has("portrait"):
		push_error("RUTUBE did not attach the viewer portrait to radio and chat")
		errors += 1
	chat.free()
	print("RUTUBE failures ", errors)
	quit(errors)
