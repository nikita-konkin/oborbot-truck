extends SceneTree

func _init() -> void:
	var story := StoryDirector.new()
	var world := WorldBuilder.new()
	world.load_data()
	var economy := EconomyState.new()
	var career := CareerManager.new()
	var before := [economy.rubles, career.player_deliveries, career.player_rating]
	var errors := []
	for index in StoryDirector.MISSIONS.size():
		var mission := StoryDirector.MISSIONS[index]
		story.from_save_dict({"campaign_version": 2, "current_mission_idx": index, "mission_stage": "IDLE"})
		if story.replay(index, Vector3.ZERO, world):
			errors.append("unplayed")
		story.from_save_dict({"campaign_version": 2, "current_mission_idx": 12, "mission_stage": "TO_LAKHTA", "delivery_day": 9})
		var progress := story.to_save_dict()
		if not story.replay(index, world.poi_position(mission.from_poi), world):
			errors.append(mission.id)
			continue
		if story.replay(0, Vector3.ZERO, world):
			errors.append("overlap")
		for stage in 6:
			story.from_save_dict(JSON.parse_string(JSON.stringify(story.to_save_dict())))
			if story.active_mission.get("id") != mission.id:
				errors.append("save")
				break
			var point := world.above_ground(world.poi_position(story.active_target_poi()), 0.0)
			story.step(0.02, point, 0.0, world, economy, career)
			if not story.replaying():
				break
		if story.to_save_dict() != progress or story.active_target_poi() != "kpp_lakhta":
			errors.append("progress " + mission.id)
	story.from_save_dict({"campaign_version": 2, "current_mission_idx": 12, "mission_stage": "COMPLETE", "ending": "ring"})
	story.replay(11, Vector3.ZERO, world)
	story.from_save_dict(story.to_save_dict())
	story.cancel_replay()
	if story.mission_stage != "COMPLETE" or story.ending != "ring" or story.has_order():
		errors.append("ending")
	story.from_save_dict({"campaign_version": 2, "current_mission_idx": 2, "mission_stage": "IDLE"})
	story.replay(0, Vector3.ZERO, world)
	story.cancel_replay()
	if not story.start_next_mission(Vector3.ZERO, world) or story.active_mission.index != 3 or story.replay(0, Vector3.ZERO, world):
		errors.append("next")
	if before != [economy.rubles, career.player_deliveries, career.player_rating]:
		errors.append("payout")
	world.free()
	story.free()
	career.free()
	print("Replay failures ", errors)
	quit(0 if errors.is_empty() else 1)
