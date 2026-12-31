extends SceneTree

# Run with: Godot --headless --path game --script res://tests/nature_audio_preview.gd
func _initialize() -> void:
	run.call_deferred()


func _save_capture(capture: AudioEffectCapture, filename: String) -> bool:
	var frames := capture.get_frames_available()
	if frames < AudioServer.get_mix_rate() * 4:
		push_error("Audio capture too short for %s: %d" % [filename, frames])
		return false
	var data := capture.get_buffer(frames)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(AudioServer.get_mix_rate())
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for j in frames:
		bytes.encode_s16(j * 2, clampi(roundi(data[j].x * 32767.0), -32768, 32767))
	wav.data = bytes
	var path := ProjectSettings.globalize_path("res://../tools/vehicle_audio/work/" + filename)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if wav.save_to_wav(path) != OK:
		push_error("Failed to save %s" % path)
		return false
	print(path)
	return true


func _mute_engines(muted: bool) -> void:
	AudioServer.set_bus_mute(AudioServer.get_bus_index("Engines"), muted)


func run() -> void:
	var audio := AudioController.new()
	root.add_child(audio)
	if not audio._enabled:
		audio._initialize_players()
	_mute_engines(true)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 18.0
	AudioServer.add_bus_effect(0, capture)

	# 1. Winter pine forest showcase (14s): day birds + tree creak + distant crow -> night owl -> in-cab muffling.
	audio._nature_call_cooldown = 999.0
	for _w in 12:
		audio.update_state(0.0, 0.0, false, "FOREST_TRAIL", false, 0.0, 0.2, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false, 12.0, 1.0)
		await process_frame
	capture.clear_buffer()
	var fired := {}
	var t0 := Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 14.0: break
		var in_cab := t >= 10.8
		var hour := 12.0 if t < 7.2 else 2.0
		if t >= 1.2 and not fired.has("birds"):
			fired["birds"] = true
			audio.play_nature_call("nature_winter_birds")
		if t >= 3.2 and not fired.has("creak"):
			fired["creak"] = true
			audio.play_nature_call("nature_wood_creak")
		if t >= 5.5 and not fired.has("crow"):
			fired["crow"] = true
			audio.play_nature_call("nature_winter_crow")
		if t >= 8.0 and not fired.has("owl"):
			fired["owl"] = true
			audio.play_nature_call("nature_night_owl")
		if t >= 11.6 and not fired.has("cab_creak"):
			fired["cab_creak"] = true
			audio.play_nature_call("nature_wood_creak")
		audio._nature_call_cooldown = 999.0
		audio.update_state(0.0, 0.0, false, "FOREST_TRAIL", in_cab, 0.0, 0.2, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false, hour, 1.0)
		await process_frame
	if not _save_capture(capture, "nature_forest_preview.wav"):
		quit(1)
		return

	# 2. Frozen Neva Bay open ice showcase (10s): ice groaning/singing + distant coastal gulls -> in-cab.
	for _w2 in 18:
		audio.update_state(0.0, 0.0, false, "OPEN_ICE", false, 0.0, 0.2, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false, 12.0, 0.0)
		await process_frame
	capture.clear_buffer()
	fired.clear()
	t0 = Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 10.0: break
		var in_cab := t >= 7.0
		if t >= 2.2 and not fired.has("gulls"):
			fired["gulls"] = true
			audio.play_nature_call("nature_gulls_distant")
		audio._nature_call_cooldown = 999.0
		audio.update_state(0.0, 0.0, false, "OPEN_ICE", in_cab, 0.0, 0.2, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false, 12.0, 0.0)
		await process_frame
	if not _save_capture(capture, "nature_bay_ice_preview.wav"):
		quit(1)
		return

	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	for child in audio.get_children():
		if child is AudioStreamPlayer: child.stop()
	audio.queue_free()
	await create_timer(0.3).timeout
	quit()
