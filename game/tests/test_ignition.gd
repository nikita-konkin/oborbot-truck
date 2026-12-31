extends SceneTree
## Checks the startup sequence while the main menu owns the pause.


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var script := load("res://scripts/ignition.gd") as GDScript
	if script == null:
		quit(1)
		return
	paused = true
	for key in [KEY_ESCAPE, KEY_SPACE, KEY_ENTER, KEY_NONE]:
		var splash: Control = script.new()
		root.add_child(splash)
		var digit := InputEventKey.new()
		digit.keycode = KEY_7
		digit.pressed = true
		root.push_input(digit)
		if splash.is_queued_for_deletion() or not root.is_input_handled():
			printerr("A digit skipped the title or reached the service menu")
			quit(1)
			return
		if key == KEY_NONE:
			var click := InputEventMouseButton.new()
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = true
			root.push_input(click)
		else:
			var event := InputEventKey.new()
			event.keycode = key
			event.pressed = true
			root.push_input(event)
		if not splash.is_queued_for_deletion() or not paused:
			printerr("Skipping the title failed to leave the menu paused")
			quit(1)
			return
		await process_frame
	var intro: Control = script.new()
	root.add_child(intro)
	await create_timer(5.5).timeout
	if is_instance_valid(intro) or not paused:
		printerr("The title did not return to the paused menu on its own")
		quit(1)
		return
	print("Title checks passed")
	quit()
