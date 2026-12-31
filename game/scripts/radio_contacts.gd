class_name RadioContacts
extends RefCounted
## People on the radio who are not rivals: their names and the first take of every line.

const PATH := "res://data/radio_contacts.json"
const INTACT_PCT := 90.0

var _data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func label(id: String) -> String:
	return _data.profiles[id].label


func line(id: String, event: String) -> Dictionary:
	return _data.events[id + "/" + event][0]


func oborbot_reply() -> String:
	return _data.oborbot_reply
