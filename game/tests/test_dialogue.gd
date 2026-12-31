extends SceneTree
## Verifies dialogue assets and records an incoming call during a question.

func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var audio := AudioController.new()
	root.add_child(audio)
	for index in 3:
		audio._voice_queue.append({"important": false, "event_key": "chatter_" + str(index)})
	audio.play_dialogue("snowdrift", false, 0.0)
	if not audio._voice_streams.is_empty():
		push_error("Full queue did not prevent loading discarded speech")
		quit(1)
		return
	audio._voice_queue.clear()
	for key in MikhaDialogue.EXCHANGES:
		for mode in [false, true]:
			if not audio.play_dialogue(key, mode, 0.0):
				push_error("Missing dialogue for " + key)
				quit(1)
				return
	audio._voice_player = AudioStreamPlayer.new()
	audio.add_child(audio._voice_player)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 30.0
	AudioServer.add_bus_effect(0, capture)
	var speakers: Array[String] = []
	audio.speech_started.connect(func(label: String, text: String, _duration: float):
		speakers.append(label)
		print(label, " — ", text)
	)
	audio.play_dialogue("snowdrift", false, 0.0)
	await create_timer(0.7).timeout
	audio.enqueue_voice("galina", "sos", false, 0, "", "Галина", "SOS", "", true)
	audio.play_dialogue("dps_fine", false, 0, true)
	var deadline := Time.get_ticks_msec() + 27000
	while (audio.queue_size() or audio._voice_player.playing) and Time.get_ticks_msec() < deadline:
		await process_frame
	await create_timer(0.2).timeout
	var frames := capture.get_buffer(capture.get_frames_available())
	AudioServer.remove_bus_effect(0, 0)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(AudioServer.get_mix_rate())
	var bytes := PackedByteArray()
	bytes.resize(frames.size() * 2)
	for i in frames.size():
		bytes.encode_s16(2 * i, clampi(roundi(frames[i].x * 32767), -32768, 32767))
	wav.data = bytes
	var path := ProjectSettings.globalize_path("user://dialogue_preview.wav")
	var ok := speakers == ["Миха", "Оборбот", "Галина", "Миха", "Оборбот"] and not audio._voice_player.playing and wav.save_to_wav(path) == OK
	audio.queue_free()
	await process_frame
	quit(0 if ok else 1)
