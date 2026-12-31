extends SceneTree

# Run with: Godot --headless --path game --script res://tests/highway_radio_preview.gd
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


func run() -> void:
	var audio := AudioController.new()
	root.add_child(audio)
	if not audio._enabled:
		audio._initialize_players()
	audio.set_vehicle(3, false) # Ural-4320
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 22.0
	AudioServer.add_bus_effect(0, capture)

	# 1. Highway + Tunnel S-1 reverb + traffic pass-by + DPS siren + RF jammer + crash/cargo + KAMAZ reverse beeper (12s).
	for _w in 12:
		await process_frame
	capture.clear_buffer()
	var fired := {}
	var t0 := Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 12.0: break
		var in_tunnel := t >= 1.2 and t < 4.2
		var rf := t >= 5.2 and t < 7.2
		var reversing := t >= 9.0 and t < 11.4
		if t >= 4.4 and not fired.has("pass"):
			fired["pass"] = true
			audio.play_traffic_passby(110.0)
		if t >= 5.5 and not fired.has("dps"):
			fired["dps"] = true
			audio.play_dps_siren()
		if t >= 7.3 and not fired.has("crash"):
			fired["crash"] = true
			audio.play_crash_bump(5.5)
			audio.play_cargo_rattle()
		if t >= 8.8 and not fired.has("kamaz"):
			fired["kamaz"] = true
			audio.set_vehicle(4, false) # KAMAZ-54901 for reverse beeper
		if t >= 11.2 and not fired.has("warn"):
			fired["warn"] = true
			audio.play_dash_warning()
		var spd := 8.0 if reversing else 70.0
		audio.update_state(spd, 0.55, false, "HIGHWAY", false, 0.0, 0.58, false, false, 4, false, reversing, 0.0, 115.0, 0.0, 0.0, false, false, false, in_tunnel, rf, true, false)
		await process_frame
	if not _save_capture(capture, "highway_events_preview.wav"):
		quit(1)
		return

	# 2. Cab Radio «Зимнее Радио 2033» (Synthwave -> Lo-Fi) + Live Mikha voice ducking showcase (16s).
	audio.set_vehicle(0, false)
	audio.set_radio_station(1)
	for _w2 in 15:
		await process_frame
	capture.clear_buffer()
	fired.clear()
	t0 = Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 16.0: break
		if t >= 2.6 and not fired.has("mikha1"):
			fired["mikha1"] = true
			audio.play_mikha_voice("vr_visor_on", false, 0.0)
		if t >= 8.6 and not fired.has("st2"):
			fired["st2"] = true
			audio.play_switch_click()
			audio.set_radio_station(2)
		if t >= 10.6 and not fired.has("mikha2"):
			fired["mikha2"] = true
			audio.play_mikha_voice("drift_bank", false, 0.0)
		audio.update_state(46.0, 0.45, false, "SNOW", true, 0.0, 0.45, false, false, 3, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false)
		await process_frame
	if not _save_capture(capture, "cab_radio_ducking_preview.wav"):
		quit(1)
		return

	audio.set_radio_station(0)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	for child in audio.get_children():
		if child is AudioStreamPlayer: child.stop()
	audio.queue_free()
	await create_timer(0.3).timeout
	quit()
