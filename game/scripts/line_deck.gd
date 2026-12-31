class_name LineDeck
extends RefCounted
## Deals takes of a line like cards, so an event uses all of them before repeating one.

const PATH := "res://data/dialogue_takes.json"

var _takes: Dictionary
var _decks: Dictionary = {}
var _last: Dictionary = {}


func _init(takes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))) -> void:
	_takes = takes


func deal(key: String, first: Dictionary, safe: bool) -> Dictionary:
	var takes: Array = [first] + _takes.get(key, [])
	if _decks.get(key, []).is_empty():
		_decks[key] = _shuffled(takes.size(), int(_last.get(key, -1)))
	var index: int = _decks[key].pop_back()
	_last[key] = index
	var take: Dictionary = takes[index]
	var soft := safe and take.has("safe")
	var soft_reply := safe and take.has("safe_reply")
	return {
		"clip": key.get_slice("/", 1) + ("" if index == 0 else ".%d" % (index + 1)),
		"text": take.safe if soft else take.text,
		"safe": soft,
		"reply": take.safe_reply if soft_reply else take.get("reply", ""),
		"safe_reply": soft_reply,
	}


func _shuffled(size: int, last: int) -> Array:
	var deck := range(size)
	deck.shuffle()
	if size > 1 and deck.back() == last:
		deck.push_front(deck.pop_back())
	return deck
