extends SceneTree


func _init() -> void:
	var failures := 0
	for day in [1, 13, 14]:
		var career := CareerManager.new()
		career.day_number = day
		var story := StoryDirector.new()
		story.current_mission_idx = StoryDirector.MISSIONS.size() - 1
		story.active_mission = StoryDirector.MISSIONS[-1]
		story.mission_stage = "LOADED"
		var economy := EconomyState.new()
		var before := economy.rubles
		story._finish_delivery(economy, career)
		var restored := StoryDirector.new()
		restored.from_save_dict(JSON.parse_string(JSON.stringify(story.to_save_dict())))
		if restored.get("delivery_day") != day or restored.active_target_poi() != "kpp_lakhta" or economy.rubles != before + 12000:
			printerr("New Year delivery lost its date or payment on day ", day)
			failures += 1
		story.free()
		restored.free()
		career.free()
	print("Calendar failures ", failures)
	quit(1 if failures else 0)
