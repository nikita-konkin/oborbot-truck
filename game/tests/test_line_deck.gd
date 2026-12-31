extends SceneTree
## Verifies that repeated events change their lines and that every take is voiced.


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var problems := PackedStringArray()
	problems.append_array(_repeats())
	problems.append_array(_gaps())
	for problem in problems:
		push_error(problem)
	quit(0 if problems.is_empty() else 1)


func _repeats() -> PackedStringArray:
	var problems := PackedStringArray()
	var deck := LineDeck.new({"миха/ёж": [{"text": "два"}, {"text": "три", "safe": "три мягко", "reply": "ага"}]})
	var previous := ""
	for lap in 40:
		var heard := {}
		for turn in 3:
			var take := deck.deal("миха/ёж", {"text": "раз"}, true)
			if take.clip == previous:
				problems.append("The same line did not wait for another one")
			previous = take.clip
			heard[take.clip] = take.text
		if heard != {"ёж": "раз", "ёж.2": "два", "ёж.3": "три мягко"}:
			problems.append("One lap did not cover every take, got %s" % heard)
	if deck.deal("миха/лось", {"text": "один"}, false).clip != "лось":
		problems.append("An event without extra takes did not keep its only line")
	return problems


func _gaps() -> PackedStringArray:
	var problems := PackedStringArray()
	var audio := AudioController.new()
	root.add_child(audio)
	var takes: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LineDeck.PATH))
	for key: String in takes:
		var speaker := key.get_slice("/", 0)
		var event := key.get_slice("/", 1)
		for index in takes[key].size():
			var take: Dictionary = takes[key][index]
			var clip := "%s.%d" % [event, index + 2]
			var needed := {"text": [speaker, clip, false], "safe": [speaker, clip, true], "reply": ["oborbot", "reply_" + clip, false], "safe_reply": ["oborbot", "reply_" + clip, true]}
			for part: String in needed:
				if take.has(part) and audio.get_voice_stream(needed[part][0], needed[part][1], needed[part][2]) == null:
					problems.append("Take %s of %s is not voiced" % [clip, part])
	for index in StoryDirector.CHATTER.size():
		for safe in [false, true]:
			if audio.get_voice_stream(StoryDirector.SPEAKER_IDS[StoryDirector.CHATTER[index].speaker], "chatter_%d" % index, safe) == null:
				problems.append("Radio line %d is not voiced" % index)
	for event: String in MikhaDialogue.EXCHANGES:
		if not event.begins_with("m0") and audio.get_voice_stream("mikha", "solo_" + event, false) == null:
			problems.append("Solo line %s is not voiced" % event)
	var spoken := {}
	audio.speech_started.connect(func(label: String, text: String, _duration: float):
		if label == "Миха":
			spoken[text] = true
	)
	for turn in 4:
		audio.play_dialogue("snowdrift", false, 0.0)
	if spoken.size() != 4:
		problems.append("Four snowdrifts did not get four different lines")
	audio.play_dialogue("horn", false, 60.0)
	if audio.play_dialogue("horn", false, 60.0):
		problems.append("A resting event did not stay silent")
	audio.free()
	return problems
