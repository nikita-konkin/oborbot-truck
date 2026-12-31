extends SceneTree
## Records the mixed sound and checks that world noises come from the side they happen on.

const AHEAD := Vector3(0, 0, -20)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var problems := PackedStringArray()
	problems.append_array(_passing())
	problems.append_array(await _sides())
	for problem in problems:
		push_error(problem)
	quit(0 if problems.is_empty() else 1)


func _passing() -> PackedStringArray:
	var problems := PackedStringArray()
	var traffic := TrafficManager.new()
	var truck := Node3D.new()
	root.add_child(truck)
	root.add_child(traffic)
	traffic.player = truck
	var motion := Vector3(0, 0, -20)
	var reach := 40.0 * (TrafficManager.PASSBY_LEAD_S - 0.05)
	var car := _car(traffic, Vector3(-4, 0, -reach), 20.0)
	if traffic.passing_body(motion) != car.body:
		problems.append("An oncoming car did not start its sound before drawing level")
	car.body.position.z = -reach * 3.0
	if traffic.passing_body(motion) != null:
		problems.append("A distant car did not stay silent")
	car.body.position = Vector3(-40, 0, -reach)
	if traffic.passing_body(motion) != null:
		problems.append("A car on another road did not stay silent")
	car.body.position = Vector3(-4, 0, reach)
	if traffic.passing_body(motion) != null:
		problems.append("A car already behind did not stay silent")
	traffic.free()
	truck.free()
	return problems


func _car(traffic: TrafficManager, place: Vector3, speed: float) -> TrafficManager.Vehicle:
	var car := TrafficManager.Vehicle.new()
	car.body = Node3D.new()
	car.body.rotation.y = PI
	car.body.position = place
	car.speed = speed
	traffic.add_child(car.body)
	traffic._vehicles.append(car)
	return car


func _sides() -> PackedStringArray:
	var problems := PackedStringArray()
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.make_current()
	var audio := AudioController.new()
	root.add_child(audio)
	if not audio._enabled:
		audio._initialize_players()
	for bus in ["Engines", "CabRadio"]:
		AudioServer.set_bus_mute(AudioServer.get_bus_index(bus), true)
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 4.0
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	audio.play_dps_siren(Vector3(25, 0, -2))
	var right := await _balance(capture, 0.7)
	await create_timer(1.3).timeout
	audio.play_dps_siren(Vector3(-25, 0, -2))
	var left := await _balance(capture, 0.7)
	if right < 6.0:
		problems.append("A siren on the right did not sound from the right, got %.1f dB" % right)
	if left > -6.0:
		problems.append("A siren on the left did not sound from the left, got %.1f dB" % left)
	await create_timer(1.0).timeout
	var car := Node3D.new()
	root.add_child(car)
	car.position = Vector3(-25, 0, -3)
	audio.play_traffic_passby(120.0, car)
	await create_timer(0.4).timeout
	var before := await _balance(capture, 0.5)
	car.position = Vector3(25, 0, -3)
	await create_timer(0.1).timeout
	var after := await _balance(capture, 0.5)
	if before > -6.0 or after < 6.0:
		problems.append("A passing car did not carry its sound along, got %.1f then %.1f dB" % [before, after])
	car.free()
	AudioServer.remove_bus_effect(0, slot)
	audio.free()
	camera.free()
	await create_timer(0.35).timeout
	return problems


func _balance(capture: AudioEffectCapture, seconds: float) -> float:
	capture.clear_buffer()
	await create_timer(seconds).timeout
	var energy := Vector2(1e-12, 1e-12)
	for frame in capture.get_buffer(capture.get_frames_available()):
		energy += frame * frame
	return 10.0 * log(energy.y / energy.x) / log(10.0)
