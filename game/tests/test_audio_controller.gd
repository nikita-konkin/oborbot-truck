extends SceneTree
## Checks that vehicle setup stays silent until the first unpaused gameplay frame.

func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var sound := AudioController.new()
	root.add_child(sound)
	if DisplayServer.get_name() == "headless":
		sound._initialize_players()
	var failures := 0
	for player in sound.get_children():
		if player is AudioStreamPlayer and player.bus == &"Engines" and player.playing:
			printerr("Engine layer started during loading: ", player.name)
			failures += 1
	paused = true
	sound.set_vehicle(0, false)
	await process_frame
	await process_frame
	if sound._engine_idle_player.playing or sound._startup_player.playing:
		printerr("Motor started behind the menu")
		failures += 1
	paused = false
	await process_frame
	await process_frame
	if not sound._engine_idle_player.playing:
		printerr("Engine did not start after entering the game")
		failures += 1
	sound.set_vehicle(1, true)
	await process_frame
	await process_frame
	if not sound._startup_player.playing or not sound._engine_idle_player.playing:
		printerr("Switching vehicles lost the starter or idle sound")
		failures += 1
	sound.set_radio_station(2)
	await create_timer(0.35).timeout
	sound.set_radio_station(6)
	if not sound.radio_station_label().contains("Неон 2033") or not sound._radio_player.playing:
		printerr("Spacewave station did not start")
		failures += 1
	sound.set_radio_station(2)
	await create_timer(0.08).timeout
	if sound._radio_player.get_playback_position() < 0.25:
		printerr("Changing stations restarted the broadcast")
		failures += 1
	sound.set_radio_station(0)
	sound.queue_free()
	await process_frame
	await create_timer(0.12).timeout
	print("Motor failures ", failures)
	quit(1 if failures else 0)
