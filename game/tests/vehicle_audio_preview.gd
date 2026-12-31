extends SceneTree

# Run with Godot --headless --path game --script res://tests/vehicle_audio_preview.gd
func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var audio := AudioController.new()
	root.add_child(audio)
	if not audio._enabled:
		audio._initialize_players()
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 11.0
	AudioServer.add_bus_effect(0, capture)
	for i in TruckController.VEHICLES.size():
		if not OS.get_cmdline_user_args().is_empty() and str(i) not in OS.get_cmdline_user_args(): continue
		var spec: Dictionary = TruckController.VEHICLES[i]
		var top := minf(75.0, spec.max_kmh)
		audio.set_vehicle(i, true)
		capture.clear_buffer()
		var start := Time.get_ticks_msec()
		while true:
			var t := (Time.get_ticks_msec() - start) / 1000.0
			if t >= 10.0: break
			var electric: bool = spec.electric
			var gear := 1
			var speed := 0.0
			var load := 0.0
			var rpm := 0.20
			var dip := 0.0
			if t >= 2.3 and t < 7.8:
				var phase := (t - 2.3) / 5.5
				gear = clampi(int(phase * 5.0) + 1, 1, 5)
				var gear_phase := fposmod(phase * 5.0, 1.0)
				if electric:
					rpm = lerpf(0.25, 0.95, phase)
				else:
					rpm = lerpf(0.46, 1.0, gear_phase)
					if gear_phase < 0.055: dip = 1.0 - gear_phase / 0.055
				speed = lerpf(8.0, top, phase)
				load = 0.78
			elif t >= 7.8:
				var brake_phase := (t - 7.8) / 2.2
				speed = lerpf(top, 0.0, brake_phase)
				load = 0.0
				rpm = lerpf(0.95, 0.20, brake_phase)
			audio.update_state(speed, load, electric, "SNOW", false, 0.0, rpm, false, t >= 7.8, gear, false, false, dip, spec.max_kmh)
			await process_frame
		var frames := capture.get_frames_available()
		if frames < AudioServer.get_mix_rate() * 6:
			push_error("Audio capture too short: %d" % frames)
			quit(1)
			return
		var data := capture.get_buffer(frames)
		var wav := AudioStreamWAV.new()
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate = int(AudioServer.get_mix_rate())
		var bytes := PackedByteArray()
		bytes.resize(frames * 2)
		for j in frames:
			bytes.encode_s16(j * 2, clampi(roundi(data[j].x * 32767), -32768, 32767))
		wav.data = bytes
		var path := ProjectSettings.globalize_path("res://../tools/vehicle_audio/work/" + audio._vehicle_ids[i] + "_preview.wav")
		DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if wav.save_to_wav(path) != OK:
			quit(1)
			return
		print(path)
	AudioServer.remove_bus_effect(0, AudioServer.get_bus_effect_count(0) - 1)
	for child in audio.get_children():
		if child is AudioStreamPlayer: child.stop()
	audio.queue_free()
	await create_timer(0.3).timeout
	quit()
