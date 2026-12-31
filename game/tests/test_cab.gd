extends SceneTree
## Checks that Mikha sits at the wheel of every vehicle with his mate beside
## him, that the head turns within reach and that a tap differs from a hold.

const STEP := 1.0 / 60.0
const VEHICLES := TruckController.VEHICLES

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_test_tap()
	_test_hold()
	_test_progress()
	_test_speed()
	_test_skid()
	_test_counter_steer()
	_test_stick()
	_test_release()
	_test_visible_wheel()
	_test_yaw_limit()
	_test_pitch_limit()
	_test_zoom()
	_test_bare_zoom()
	_test_optics_zoom()
	_test_helmet_off()
	_test_zoomed_look()
	_test_zoomed_road()
	_test_recenter()
	_test_recenter_zoom()
	await _test_mouse()
	var truck := TruckController.new()
	truck.freeze = true
	root.add_child(truck)
	truck.set_test_controls(0.0, 0.0)
	for index in VEHICLES.size():
		truck.setup_vehicle(index)
		await _still(truck)
		_test_driver(truck)
		_test_single_driver(truck)
		_test_roof(truck)
		_test_eye(truck)
		_test_mate(truck)
		for steer: float in [0.0, 0.3, -0.3]:
			truck.set_test_controls(0.0, steer)
			await _still(truck)
			_test_hands(truck, steer)
		truck.set_test_controls(0.0, 0.0)
	_test_switch(truck)
	truck.queue_free()
	_test_traffic()
	print("Cab failures ", _failures)
	quit(1 if _failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		printerr(message)


func _still(truck: TruckController) -> void:
	await physics_frame
	await process_frame
	truck._column.angle = -truck._input_steer * (SteeringColumn.HANDLEBAR_RAD if truck._steering_is_handlebar else SteeringColumn.TURN_RAD)
	truck._update_steering_visual()
	truck._animate_driver(0.0)


func _press(seconds: float, speed: float = 0.0, skid: bool = false, start: float = 0.0, axis: float = 1.0) -> float:
	var column := SteeringColumn.new()
	var steer := start
	for i in roundi(seconds / STEP):
		steer = column.advance(steer, axis, STEP, speed, skid)
	return steer


func _test_tap() -> void:
	_check(_press(0.1) < 0.12, "A short tap did not stay a slight correction")


func _test_hold() -> void:
	_check(_press(0.5) < 1.0 and _press(0.6) == 1.0, "Holding the key did not reach the lock in about 0.55 s")


func _test_progress() -> void:
	_check(_press(0.4) - _press(0.3) > 1.5 * _press(0.1), "The turn did not build up while the key was held")


func _test_speed() -> void:
	_check(_press(0.15, 25.0) < 0.75 * _press(0.15), "A correction at speed was not smaller than at a crawl")


func _test_skid() -> void:
	_check(is_equal_approx(_press(0.1, 15.0, true), 1.0 - exp(-SteeringColumn.FOLLOW * 0.1)), "Steering in a skid did not keep the quick answer")


func _test_counter_steer() -> void:
	_check(SteeringColumn.is_skid(1.0, 8.0, false, false) and not SteeringColumn.is_skid(-1.0, 8.0, false, false), "Steering into the slide was not told from steering out of it")


func _test_stick() -> void:
	_check(is_equal_approx(_press(0.1, 15.0, false, 0.0, 0.6), 0.6 * (1.0 - exp(-SteeringColumn.FOLLOW * 0.1))), "A half pushed stick did not answer in proportion")


func _test_release() -> void:
	_check(_press(0.35, 0.0, false, 1.0, 0.0) == 0.0, "The released wheel did not return to the middle")


func _test_visible_wheel() -> void:
	var column := SteeringColumn.new()
	column.turn(1.0, STEP, false, false)
	_check(absf(column.angle) <= SteeringColumn.HAND_SPEED * STEP + 0.0001, "The visible wheel was not bounded in speed")


func _test_yaw_limit() -> void:
	var view := CabView.new()
	view.look(Vector2(-9000.0, 0.0))
	view.snap()
	_check(is_equal_approx(view.basis().get_euler().y, CabView.YAW_LIMIT), "The head did not stop at the yaw limit")


func _test_pitch_limit() -> void:
	var view := CabView.new()
	view.look(Vector2(0.0, 9000.0))
	view.snap()
	_check(is_equal_approx(view.basis().get_euler().x, CabView.PITCH_DOWN), "The head did not stop at the lower pitch limit")


func _test_zoom() -> void:
	var view := CabView.new()
	view.zoom(-100.0)
	var near := view.fov
	view.zoom(100.0)
	_check(near == 60.0 and view.fov == 95.0, "The wheel did not keep the field of view within 60 and 95")


func _test_bare_zoom() -> void:
	var view := CabView.new()
	view.wear(false, true)
	view.zoom(-100.0)
	_check(view.fov == CabView.FOV_REST, "The wheel does not stay still without the helmet")


func _test_optics_zoom() -> void:
	var view := CabView.new()
	view.wear(true, true)
	view.zoom(-100.0)
	_check(view.fov == 20.0, "The bought optics do not bring the road four times closer")


func _test_helmet_off() -> void:
	var view := CabView.new()
	view.wear(true, true)
	view.zoom(-100.0)
	view.wear(false, true)
	_check(view.fov == CabView.FOV_REST, "Taking the helmet off does not drop the zoom")


func _test_zoomed_look() -> void:
	var view := CabView.new()
	view.wear(true, true)
	view.zoom(-100.0)
	view.look(Vector2(-200.0, 0.0))
	view.snap()
	_check(is_equal_approx(view.basis().get_euler().y, 200.0 * CabView.SENSITIVITY * 0.25), "The zoomed look does not slow down with the lens")


func _test_zoomed_road() -> void:
	var view := CabView.new()
	view.face(deg_to_rad(60.0))
	view.wear(true, true)
	view.zoom(-100.0)
	_check(view.basis().is_equal_approx(Basis.IDENTITY), "The full zoom does not look straight at the road")


func _test_recenter_zoom() -> void:
	var view := CabView.new()
	view.wear(true, true)
	view.zoom(-100.0)
	view.recenter()
	_check(view.fov == CabView.FOV_REST, "The middle click does not undo the zoom")


func _test_recenter() -> void:
	var view := CabView.new()
	var rest := view.basis()
	view.look(Vector2(300.0, 100.0))
	view.recenter()
	for i in 90:
		view.advance(STEP)
	_check(view.basis().is_equal_approx(rest), "The head did not come back to the road")


func _mouse_motion(x: float, y: float = 0.0) -> InputEventMouseMotion:
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(x, y)
	return motion


func _mouse_button(index: int, pressed: bool) -> InputEventMouseButton:
	var button := InputEventMouseButton.new()
	button.button_index = index
	button.pressed = pressed
	return button


func _test_mouse() -> void:
	var truck := TruckController.new()
	truck.freeze = true
	root.add_child(truck)

	# Cab: the head turns only while RMB is held and glides forward on release.
	truck.camera_mode = 1
	var aim := truck._view._aim
	truck._unhandled_input(_mouse_motion(-120.0))
	_check(truck._view._aim.is_equal_approx(aim), "Cab look without a held button turned the head")
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	_check(truck._view._aim.x > aim.x + 0.3, "Cab look with held RMB did not turn the head")
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, false))
	_check(truck._view._aim.is_equal_approx(truck._view._rest), "Releasing RMB did not aim the cab forward")

	# Releasing RMB recenters the gaze but keeps the helmet zoom.
	truck._view.wear(true, true)
	truck._view.zoom(-100.0)
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, false))
	_check(truck._view.fov == CabView.FOV_OPTICS, "Releasing RMB discarded the helmet zoom")
	truck._view.wear(false, true)

	# Chase: the camera turns only while RMB is held and recenters smoothly.
	truck.camera_mode = 0
	truck._cam_yaw = 0.0
	truck._cam_pitch = TruckController.CAM_REST_PITCH
	var yaw := truck._cam_yaw
	truck._unhandled_input(_mouse_motion(-120.0))
	_check(truck._cam_yaw == yaw, "Chase look without a held button turned the camera")
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	_check(truck._cam_yaw > yaw + 0.3, "Chase look with held RMB did not turn the camera")
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, false))
	_check(truck._cam_yaw > yaw + 0.3, "Releasing RMB snapped the chase camera to center")
	for i in 60:
		truck._update_chase_camera(STEP)
	_check(absf(truck._cam_yaw) < 0.1 and is_equal_approx(truck._cam_pitch, TruckController.CAM_REST_PITCH),
		"Chase camera did not recenter behind the truck")

	# Middle click resets the chase view and the wheel still zooms.
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, false))
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_MIDDLE, true))
	_check(is_zero_approx(truck._cam_yaw) and is_equal_approx(truck._cam_pitch, TruckController.CAM_REST_PITCH),
		"Middle click left the camera facing sideways")
	var dist := truck._cam_dist
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_WHEEL_UP, true))
	_check(truck._cam_dist < dist, "Wheel up did not zoom in")
	dist = truck._cam_dist
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_WHEEL_DOWN, true))
	_check(truck._cam_dist > dist, "Wheel down did not zoom out")

	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	truck.clear_inputs()
	for i in 60:
		truck._update_chase_camera(STEP)
	_check(absf(truck._cam_yaw) < 0.1, "Opening a panel during a drag left the camera sideways")
	truck.controls_enabled = false
	yaw = truck._cam_yaw
	truck._unhandled_input(_mouse_button(MOUSE_BUTTON_RIGHT, true))
	truck._unhandled_input(_mouse_motion(-120.0))
	_check(truck._cam_yaw == yaw, "An open panel turned the camera")
	truck.queue_free()
	await process_frame


func _test_driver(truck: TruckController) -> void:
	_check(truck.has_driver_skeleton() and truck.get_driver_anim_state().ik_ready, truck.vehicle_name + " has no driver ready at the wheel")


func _test_single_driver(truck: TruckController) -> void:
	var count := truck._visual.find_children("*", "Skeleton3D", true, false).filter(func(node: Node) -> bool:
		return (node as Skeleton3D).find_bone("UpperArm.R") >= 0).size()
	_check(count == 1, "%s does not have exactly one driver but %d" % [truck.vehicle_name, count])


func _test_roof(truck: TruckController) -> void:
	var crown := truck._eye_local + Vector3.UP * 0.12
	_check(_distance(truck, crown, Vector3.UP) > 0.03, truck.vehicle_name + " does not leave room above the driver")


func _test_eye(truck: TruckController) -> void:
	_check(_distance(truck, truck._eye_local, Vector3.FORWARD) > 0.4, truck.vehicle_name + " does not leave the road ahead of the eyes clear")


func _distance(truck: TruckController, from: Vector3, way: Vector3) -> float:
	var nearest := INF
	for part: MeshInstance3D in truck._visual.get_children().filter(func(node: Node) -> bool:
			return node.name in [&"Cab", &"Cabin", &"Instruments", &"SteeringWheel", &"Handlebar"]):
		var hit := part.mesh.generate_triangle_mesh().intersect_ray(part.transform.affine_inverse() * from, part.basis.inverse() * way)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(part.transform * hit.position))
	return nearest


func _test_mate(truck: TruckController) -> void:
	var bot := truck.oborbot.get_parent() as Node3D
	var place := truck._visual.global_transform.affine_inverse() * bot.global_transform
	var gaze := (truck._eye_local - place.origin) * Vector3(1.0, 0.0, 1.0)
	_check(place.basis.z.angle_to(gaze) < deg_to_rad(25.0), truck.vehicle_name + " does not turn the screen of Oborbot to the driver")


func _test_hands(truck: TruckController, steer: float) -> void:
	var gap := maxf(_grip_gap(truck, "L"), _grip_gap(truck, "R"))
	_check(gap < 0.04, "%s does not keep the hands on the wheel at %.1f, gap %.3f m" % [truck.vehicle_name, steer, gap])


func _grip_gap(truck: TruckController, side: String) -> float:
	var sk := truck._driver_skeleton
	var knuckle := truck._sk_to_visual * sk.get_bone_global_pose(sk.find_bone("Digit3_2." + side)).origin
	var point := truck._steering_node.transform.affine_inverse() * knuckle
	if not truck._steering_is_handlebar:
		return Vector2(Vector2(point.x, point.z).length() - DriverSeat._rim_radius(truck._steering_node), point.y).length()
	point.x = absf(point.x)
	var half := DriverSeat.HANDLEBAR_AXIS * 0.5
	return point.distance_to(Geometry3D.get_closest_point_to_segment(point, DriverSeat.HANDLEBAR_GRIP - half, DriverSeat.HANDLEBAR_GRIP + half))


func _test_switch(truck: TruckController) -> void:
	var start := Time.get_ticks_usec()
	for i in 10:
		DriverSeat.seat(truck._visual, 14, truck._steering_node).free()
	var cost := (Time.get_ticks_usec() - start) / 10000.0
	print("Seating the driver takes %.2f ms" % cost)
	_check(cost < 50.0, "Seating the driver does not fit in 50 ms")


func _test_traffic() -> void:
	var traffic := TrafficManager.new()
	var visual: Node = load(VEHICLES[0].path).instantiate()
	traffic._optimize_traffic_visual(visual, TrafficManager.Vehicle.new())
	var crew := visual.find_children("*", "Skeleton3D", true, false).filter(func(node: Node) -> bool:
		return not visual.get_node(NodePath(String(visual.get_path_to(node)).get_slice("/", 0))).is_queued_for_deletion())
	_check(crew.is_empty(), "Traffic bodies do not drive without Mikha")
	visual.free()
	traffic.free()
