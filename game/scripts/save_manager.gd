class_name SaveManager
extends RefCounted
## SaveManager performs verified atomic-style JSON saves with backup recovery
## and schema validation so interrupted writes or malformed files never wipe
## player progress.

const LEGACY_PATH := "user://save.json"
const DIRECTORY := "user://campaign-v2"
const DEFAULT_PATH := DIRECTORY + "/save.json"
const SCHEMA_VERSION := 1


func prepare() -> bool:
	if DirAccess.dir_exists_absolute(DIRECTORY):
		return true
	var staging := DIRECTORY + "-%d" % Time.get_ticks_usec()
	if DirAccess.make_dir_absolute(staging) != OK:
		return false
	for suffix in ["", ".bak"]:
		var source := LEGACY_PATH + String(suffix)
		if FileAccess.file_exists(source):
			var target := staging.path_join(source.get_file())
			if DirAccess.copy_absolute(source, target) != OK or FileAccess.get_sha256(source) != FileAccess.get_sha256(target):
				return false
	return DirAccess.rename_absolute(staging, DIRECTORY) == OK


func save_game(state: Dictionary, path: String = DEFAULT_PATH) -> bool:
	if path == DEFAULT_PATH and not prepare():
		return false
	var status := health(path)
	if status == "newer":
		return false
	var data := state.duplicate(true)
	data["schema_version"] = SCHEMA_VERSION
	data["saved_at"] = Time.get_datetime_string_from_system(true)
	var payload := JSON.stringify(data)

	var tmp_path := path + ".tmp"
	var tmp := FileAccess.open(tmp_path, FileAccess.WRITE)
	if tmp == null:
		return false
	var ok := tmp.store_string(payload)
	tmp.flush()
	var err := tmp.get_error()
	tmp.close()
	if not ok or err != OK:
		return false
	# Verify written temp file parses cleanly before replacing production save.
	if _read_valid_dict(tmp_path).is_empty():
		return false

	var abs_dst := ProjectSettings.globalize_path(path)
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var abs_bak := ProjectSettings.globalize_path(path + ".bak")
	if status == "good":
		if FileAccess.file_exists(path + ".bak") and DirAccess.remove_absolute(abs_bak) != OK:
			return false
		if DirAccess.rename_absolute(abs_dst, abs_bak) != OK:
			return false
	elif FileAccess.file_exists(path) and DirAccess.remove_absolute(abs_dst) != OK:
		return false
	if DirAccess.rename_absolute(abs_tmp, abs_dst) != OK:
		if status == "good":
			DirAccess.rename_absolute(abs_bak, abs_dst)
		return false
	return not _read_valid_dict(path).is_empty()


func load_game(path: String = DEFAULT_PATH) -> Dictionary:
	match health(path):
		"good":
			return _read_valid_dict(path)
		"backup":
			return _read_valid_dict(path + ".bak")
	return {}


func health(path: String = DEFAULT_PATH) -> String:
	if not has_save(path):
		return "none"
	var primary := _read(path)
	var backup := _read(path + ".bak")
	if _newer(primary) or _newer(backup):
		return "newer"
	if _valid(primary):
		return "good"
	return "backup" if _valid(backup) else "broken"


func set_aside(path: String = DEFAULT_PATH) -> String:
	if health(path) == "newer":
		return ""
	var stem := "%s-%s-%d" % [path.get_file().get_basename(), Time.get_datetime_string_from_system().replace(":", "-"), Time.get_ticks_usec()]
	var kept := ""
	for suffix: String in [".bak", ""]:
		if not FileAccess.file_exists(path + suffix):
			continue
		var file: String = stem + ".json" + suffix
		if DirAccess.rename_absolute(ProjectSettings.globalize_path(path + suffix), ProjectSettings.globalize_path(path.get_base_dir().path_join(file))) != OK:
			return ""
		kept = file
	return kept


func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")


func delete_save(path: String = DEFAULT_PATH) -> bool:
	var ok := true
	for p in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(p):
			if DirAccess.remove_absolute(ProjectSettings.globalize_path(p)) != OK:
				ok = false
	return ok


func _read_valid_dict(path: String) -> Dictionary:
	var data := _read(path)
	return data if _valid(data) and not _newer(data) else {}


func _read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text := file.get_as_text()
	file.close()
	var json := JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		return {}
	return json.data


func _newer(data: Dictionary) -> bool:
	var story: Variant = data.get("story")
	return int(data.get("schema_version", 0)) > SCHEMA_VERSION or (story is Dictionary and int(story.get("campaign_version", 0)) > 2)


func _valid(data: Dictionary) -> bool:
	return int(data.get("schema_version", 0)) == SCHEMA_VERSION and (data.get("economy") is Dictionary or data.get("career") is Dictionary or data.get("story") is Dictionary)
