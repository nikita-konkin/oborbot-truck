class_name Journal
extends RefCounted
## Message log of the last two hundred radio lines, notices and viewer chat.

signal changed

const MAX_ENTRIES := 200
const RADIO := "рация"
const VOICE := "миха/оборбот"
const NOTICE := "уведомление"
const VIEWERS := "зрители"
const KINDS: Array[String] = [RADIO, VOICE, NOTICE, VIEWERS]
const FILTERS: Array[Dictionary] = [
	{"id": "all", "title": "Все"},
	{"id": "radio", "title": "Рация"},
	{"id": "notice", "title": "Уведомления"},
	{"id": "viewers", "title": "Зрители"},
]

var entries: Array[Dictionary] = []
var unread: int = 0


func push(kind: String, who: String, text: String, time: float = 0.0) -> Dictionary:
	var entry_kind := kind if kind in KINDS else RADIO
	if who.strip_edges().is_empty() and text.strip_edges().is_empty():
		return {}
	if not entries.is_empty():
		var last: Dictionary = entries.back()
		if String(last.kind) == entry_kind and String(last.who).to_lower() == who.to_lower() and String(last.text) == text:
			last.count = int(last.count) + 1
			changed.emit()
			return last
	var entry := {
		"time": time if is_finite(time) else 0.0,
		"kind": entry_kind,
		"who": who,
		"text": text,
		"count": 1,
	}
	entries.append(entry)
	unread = mini(unread + 1, MAX_ENTRIES)
	while entries.size() > MAX_ENTRIES:
		entries.pop_front()
	changed.emit()
	return entry


func mark_read() -> void:
	unread = 0


func clear() -> void:
	entries.clear()
	unread = 0
	changed.emit()


func filtered(filter: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry in entries:
		var kind := String(entry.kind)
		var keep := filter == "all" or filter.is_empty()
		if filter == "radio":
			keep = kind == RADIO or kind == VOICE
		elif filter == "notice":
			keep = kind == NOTICE
		elif filter == "viewers":
			keep = kind == VIEWERS
		if keep:
			out.append(entry)
	return out


func to_save_dict() -> Dictionary:
	var kept: Array[Dictionary] = []
	for entry in entries:
		if String(entry.kind) == VIEWERS:
			continue
		kept.append(entry.duplicate())
	while kept.size() > MAX_ENTRIES:
		kept.pop_front()
	return {"entries": kept, "unread": mini(unread, kept.size())}


func from_save_dict(data: Variant) -> void:
	entries.clear()
	unread = 0
	if not data is Dictionary:
		changed.emit()
		return
	var saved: Variant = data.get("entries")
	if saved is Array:
		for item in saved:
			if not item is Dictionary or entries.size() >= MAX_ENTRIES:
				continue
			var kind: Variant = item.get("kind")
			var who: Variant = item.get("who")
			var text: Variant = item.get("text")
			if not kind is String or String(kind) not in KINDS or String(kind) == VIEWERS:
				continue
			if not who is String or not text is String:
				continue
			if String(who).strip_edges().is_empty() and String(text).strip_edges().is_empty():
				continue
			var time: Variant = item.get("time")
			var stamp := float(time) if (time is int or time is float) and is_finite(float(time)) else 0.0
			var count: Variant = item.get("count")
			var times := maxi(1, int(count)) if count is int or count is float else 1
			entries.append({"time": stamp, "kind": String(kind), "who": String(who), "text": String(text), "count": times})
	var seen: Variant = data.get("unread")
	if seen is int or seen is float:
		unread = clampi(int(seen), 0, entries.size())
	changed.emit()
