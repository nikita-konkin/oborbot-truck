extends SceneTree
## Verifies that computer quotes, scam losses, the advert and both endings are voiced.

const Ending := preload("res://scripts/ending.gd")
const Game := preload("res://scripts/main.gd")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var problems := PackedStringArray()
	var audio := AudioController.new()
	root.add_child(audio)
	for job in StoryDirector.MISSIONS:
		for stage in ["intro", "done"]:
			var line: Dictionary = job[stage + "_radio"]
			var speaker: String = StoryDirector.SPEAKER_IDS[line.speaker]
			var key: String = job.id + "_" + stage
			for safe in [false, true]:
				if audio.get_voice_stream(speaker, key, safe) == null:
					problems.append("Missing mission voice %s/%s in mode %s" % [speaker, key, safe])
	var shared := {
		"mikha": ["visor_quota"],
		"konkin": ["gnss_alert", "gnss_shop"],
		"ending": ["invitation"],
		"oborbot": ["reef_late_start", "reef_late", "reef_early", "reply_visor_quota"],
	}
	for speaker: String in shared:
		for key in shared[speaker]:
			if audio.get_voice_stream(speaker, key, false) == null:
				problems.append("Missing story voice %s/%s" % [speaker, key])
	for key: String in OborbotController.QUOTES:
		for safe in [false, true]:
			if audio.get_voice_stream("oborbot", key, safe) == null:
				problems.append("Quote %s has no voice in mode %s" % [key, "stream" if safe else "authentic"])
	for clip in ["offer", "city"] + range(16).map(func(guests: int) -> String: return "ring_%d" % guests):
		if audio.get_voice_stream("ending", clip, false) == null:
			problems.append("Ending page %s has no voice" % clip)
	for index in Game.SCAM_LOSSES.size():
		if audio.get_voice_stream("oborbot", "scam_loss_%d" % index, false) == null:
			problems.append("Scam loss %d has no voice" % index)
	if audio.get_voice_stream("grandfather", "advert", false) == null:
		problems.append("The advert of the American grandfather has no voice")
	problems.append_array(await _pages())
	for problem in problems:
		push_error(problem)
	quit(0 if problems.is_empty() else 1)


func _pages() -> PackedStringArray:
	var problems := PackedStringArray()
	var menu := GameMenu.new(GraphicsSettings.new())
	var story := StoryDirector.new()
	var world := WorldBuilder.new()
	var hud := HudController.new()
	var ending := Ending.new(menu, story, world, hud)
	var heard := []
	ending.told.connect(func(clip: String) -> void: heard.append(clip))
	root.add_child(menu)
	root.add_child(ending)
	for id: String in story.reputation:
		story.reputation[id] = 0
	story.reputation["konkin"] = 40
	story.reputation["galina"] = 40
	if ending.ring_clip() != "ring_12":
		problems.append("Guests at the crystal did not get their own line, got %s" % ending.ring_clip())
	ending.offer()
	if not heard.is_empty():
		problems.append("City Hall made an offer before arrival")
	story.mission_stage = "COMPLETE"
	ending.offer()
	menu.close()
	if heard != ["offer", ""]:
		problems.append("The offer did not start and stop with its page, got %s" % [heard])
	for node: Node in [ending, menu, story, world, hud]:
		node.free()
	return problems
