extends SceneTree

# Run with: Godot --headless --path game --script res://tests/world_sfx_preview.gd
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


# Hold a banked turn much longer than the old seat timer. Running this at
# physics rate matters because update_state consumes one physics tick.
func _ice_pass(audio: AudioController, capture: AudioEffectCapture) -> bool:
	audio._nature_call_cooldown = 999.0
	capture.clear_buffer()
	var start := Time.get_ticks_msec()
	while true:
		await physics_frame
		var t := (Time.get_ticks_msec() - start) / 1000.0
		if t >= 19.0: break
		var surface := "SNOW" if t < 2.0 else "OPEN_ICE"
		var slip := 0.81 * smoothstep(7.0, 7.6, t) * (1.0 - smoothstep(8.3, 9.0, t))
		var roll := 3.8 * smoothstep(10.0, 10.22, t)
		var speed := 53.0 * (1.0 - smoothstep(15.7, 17.4, t))
		audio.update_state(speed, 0.35, false, surface, t >= 9.4, slip, 0.54, false,
			false, 3, false, false, 0.0, 85.0, 0.0, roll)
	for player in [audio._tire_snow_player, audio._tire_ice_player, audio._tire_asphalt_player, audio._drift_skid_player]:
		if player.playing:
			push_error("Wheel noise still playing at rest: %s" % player.name)
			return false
	return _save_capture(capture, "ice_drive_preview.wav")


func run() -> void:
	var audio := AudioController.new()
	root.add_child(audio)
	if not audio._enabled:
		audio._initialize_players()
	audio.set_vehicle(3, false) # Ural-4320
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 20.0
	AudioServer.add_bus_effect(0, capture)

	# 1. Pure surface, drift, blizzard & winch transitions (15s, engines paused so every surface is crystal-clear).
	_mute_engines(true)
	if "--ice" in OS.get_cmdline_user_args():
		var ok := await _ice_pass(audio, capture)
		await _cleanup(audio)
		quit(0 if ok else 1)
		return
	capture.clear_buffer()
	var t0 := Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 15.0: break
		if t < 3.0:
			audio.update_state(55.0, 0.5, false, "SNOWDRIFT", false, 0.0, 0.5, false, false, 2, false, false, 0.0, 85.0, 0.0, 0.0, false, false, false)
		elif t < 6.0:
			audio.update_state(72.0, 0.5, false, "HIGHWAY", false, 0.0, 0.5, false, false, 4, false, false, 0.0, 85.0, 0.0, 0.0, false, false, false)
		elif t < 9.0:
			audio.update_state(62.0, 0.5, false, "OPEN_ICE", false, 0.0, 0.5, false, false, 3, false, false, 0.0, 85.0, 0.0, 0.0, false, false, false)
		elif t < 12.0:
			audio.update_state(58.0, 0.7, false, "OPEN_ICE", false, 0.85, 0.7, false, false, 3, false, false, 0.0, 85.0, 0.0, 0.0, false, false, false)
		else:
			audio.update_state(18.0, 0.3, false, "SNOW", true, 0.0, 0.3, false, false, 1, true, false, 0.0, 85.0, 0.0, 0.0, true, t >= 13.0, false)
		await process_frame
	if not _save_capture(capture, "surfaces_preview.wav"):
		quit(1)
		return

	# 2. Cabin & gameplay one-shot showcase (14.2s, quiet cab background).
	audio.update_state(0.0, 0.0, false, "SNOW", true, 0.0, 0.2, false, false, 1, false, false, 0.0, 85.0, 0.0, 0.0, false, false, false)
	audio._ambient_wind_player.stream_paused = true
	for _w in 20:
		await process_frame
	capture.clear_buffer()
	var cue_idx := 0
	var cues := [
		[0.2, "door"],
		[1.2, "switch"],
		[2.0, "seat1"],
		[3.2, "seat2"],
		[4.4, "bump"],
		[5.4, "wiper"],
		[7.3, "handbrake"],
		[8.2, "winch"],
		[9.3, "refuel"],
		[11.6, "cash"],
		[12.9, "lte"],
	]
	t0 = Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 14.2: break
		while cue_idx < cues.size() and t >= float(cues[cue_idx][0]):
			match String(cues[cue_idx][1]):
				"door": audio.play_cab_door()
				"switch": audio.play_switch_click()
				"seat1": audio.play_seat_squeak(true)
				"seat2": audio.play_seat_squeak()
				"bump": audio.play_suspension_thump()
				"wiper": audio.play_wiper_swipe()
				"handbrake": audio.play_handbrake_pull()
				"winch": audio.play_winch_click()
				"refuel": audio.play_refuel(false)
				"cash": audio.play_cash_payout()
				"lte": audio.play_lte_chime()
			cue_idx += 1
		await process_frame
	if not _save_capture(capture, "cabin_sfx_preview.wav"):
		quit(1)
		return

	# 3. Real in-cab Ural-4320 winter drive with engine + snow/ice + bump/seat creak + wipers + blizzard (12s).
	_mute_engines(false)
	audio._ambient_wind_player.stream_paused = false
	audio.set_vehicle(3, false)
	for _w2 in 10:
		await process_frame
	capture.clear_buffer()
	var wiper_fired := false
	var hb_fired := false
	t0 = Time.get_ticks_msec()
	while true:
		var t := (Time.get_ticks_msec() - t0) / 1000.0
		if t >= 12.0: break
		var surf := "SNOW" if t < 4.5 else ("OPEN_ICE" if t < 8.5 else "SNOWDRIFT")
		var drift := 0.72 if (t >= 5.5 and t < 7.5) else 0.0
		var jolt := 1.8 if (t >= 2.2 and t < 2.35) else 0.0
		var roll := 3.2 if (t >= 5.8 and t < 6.4) else 0.2
		var blizz := t >= 8.5
		var hb := t >= 10.6
		if t >= 3.6 and not wiper_fired:
			wiper_fired = true
			audio.play_wiper_swipe()
		if hb and not hb_fired:
			hb_fired = true
		var spd := 48.0 if t < 10.2 else lerpf(48.0, 0.0, (t - 10.2) / 1.8)
		audio.update_state(spd, 0.65 if t < 10.2 else 0.0, false, surf, true, drift, 0.62 if t < 10.2 else 0.22, false, hb, 3 if t < 10.2 else 1, false, false, 0.0, 85.0, jolt, roll, blizz, false, hb)
		await process_frame
	if not _save_capture(capture, "cab_ride_preview.wav"):
		quit(1)
		return

	await _cleanup(audio)
	quit()


func _cleanup(audio: AudioController) -> void:
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	for child in audio.get_children():
		if child is AudioStreamPlayer: child.stop()
	audio.queue_free()
	await create_timer(0.3).timeout
