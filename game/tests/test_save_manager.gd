extends SceneTree
## Проверяет, что повреждённые сохранения откладываются, а не перезаписываются.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_absent_save_is_reported_as_none()
	_valid_save_is_reported_as_good()
	_damaged_primary_is_reported_as_backup()
	_damaged_pair_is_reported_as_broken()
	_damaged_pair_survives_being_set_aside()
	_set_aside_leaves_no_active_save()
	_future_version_is_not_damaged()
	_future_profile_rejects_writes()
	_newer_campaign_rejects_writes()
	_unknown_primary_does_not_restore_backup()
	_import_is_isolated()
	print("Save manager failures ", failures)
	quit(1 if failures else 0)


func _absent_save_is_reported_as_none() -> void:
	_check(SaveManager.new().health(_path()) == "none", "Absent save was not reported as none")


func _valid_save_is_reported_as_good() -> void:
	var path := _path()
	SaveManager.new().save_game({"economy": {"rubles": randi()}}, path)
	_check(SaveManager.new().health(path) == "good", "Valid save was not reported as good")


func _damaged_primary_is_reported_as_backup() -> void:
	var path := _path()
	SaveManager.new().save_game({"economy": {"rubles": randi()}}, path)
	SaveManager.new().save_game({"economy": {"rubles": randi()}}, path)
	_write(path, "{обрыв")
	_check(SaveManager.new().health(path) == "backup", "Backup was not offered for a damaged save")


func _damaged_pair_is_reported_as_broken() -> void:
	var path := _path()
	_write(path, "{обрыв")
	_write(path + ".bak", "")
	_check(SaveManager.new().health(path) == "broken", "Two damaged files were not reported")


func _damaged_pair_survives_being_set_aside() -> void:
	var path := _path()
	var text := "{обрыв %d" % randi()
	_write(path, text)
	_write(path + ".bak", "")
	var kept: String = SaveManager.new().set_aside(path)
	_check(FileAccess.get_file_as_string("user://" + kept) == text, "Damaged save was lost")


func _set_aside_leaves_no_active_save() -> void:
	var path := _path()
	_write(path, "{обрыв")
	_write(path + ".bak", "")
	SaveManager.new().set_aside(path)
	_check(not SaveManager.new().has_save(path), "Damaged save still blocks a new game")


func _path() -> String:
	return "user://probe_%d.json" % randi()


func _future_version_is_not_damaged() -> void:
	var path := _path()
	_write(path, JSON.stringify({"schema_version": 99, "story": {}}))
	_check(SaveManager.new().health(path) == "newer", "A newer profile was treated as damaged")


func _future_profile_rejects_writes() -> void:
	var path := _path()
	var newer := JSON.stringify({"schema_version": 99, "economy": {"rubles": randi()}})
	_write(path, newer)
	SaveManager.new().save_game({"economy": {}}, path)
	_check(FileAccess.get_file_as_string(path) == newer, "A newer profile was overwritten")


func _newer_campaign_rejects_writes() -> void:
	var path := _path()
	_write(path, JSON.stringify({"schema_version": 1, "story": {"campaign_version": 3}}))
	_check(not SaveManager.new().save_game({"story": {}}, path), "An unsupported campaign was replaced")


func _unknown_primary_does_not_restore_backup() -> void:
	var path := _path()
	_write(path, JSON.stringify({"schema_version": 99, "story": {}}))
	_write(path + ".bak", JSON.stringify({"schema_version": 1, "story": {}}))
	_check(SaveManager.new().load_game(path).is_empty(), "An older backup replaced future progress")


func _import_is_isolated() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		return
	var saves := SaveManager.new()
	var legacy := "user://save.json"
	var stage := {"campaign_version": 2, "current_mission_idx": 10, "mission_stage": "SIGNAL", "signal_stop": "arfa"}
	var folder := ProjectSettings.globalize_path(SaveManager.DIRECTORY)
	if DirAccess.dir_exists_absolute(folder) or saves.has_save(legacy):
		return
	saves.save_game({"story": stage}, legacy)
	saves.prepare()
	saves.save_game({"story": {"current_mission_idx": 10, "mission_stage": "COMPLETE"}}, legacy)
	_check(saves.load_game().story.get("signal_stop") == "arfa", "An old launch skipped Arfa and the final delivery")


func _write(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
