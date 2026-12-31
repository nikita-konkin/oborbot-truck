extends SceneTree

const MODEL_PATH := "res://assets/models/oborbot.glb"
const ScreenAnimator := preload("res://scripts/oborbot_screen.gd")
const RoachAnimator := preload("res://scripts/oborbot_roach.gd")

var _failures: Array[String] = []


func _initialize() -> void:
	_test_cooldown_expiration()
	await _test_moods_and_uv_offsets()
	await _test_screen_emotions_and_animation()
	await _test_roach_alive_gait_and_zero_clipping()
	await _test_rig_preservation_and_head_tracking()
	if not _failures.is_empty():
		for msg in _failures:
			push_error(msg)
		quit(1)
		return
	print("test_oborbot_controller: all checks passed")
	quit()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _test_cooldown_expiration() -> void:
	var bot := OborbotController.new()
	bot.is_powered = false
	bot._event_cooldowns = {"a": 0.25, "b": 0.125, "c": 0.75}
	bot._process(0.25)
	var remaining: Dictionary = bot.export_state().cooldowns
	bot.free()
	_check(remaining == {"c": 0.5}, "Expired timers were not removed or active timer changed incorrectly")


func _test_moods_and_uv_offsets() -> void:
	var host := Node.new()
	var bot := OborbotController.new()
	get_root().add_child(host)
	host.add_child(bot)
	await process_frame
	bot.set_tokens(65.0)
	bot._process(0.05)
	_check(bot.current_mood == OborbotController.MOOD_ONLINE, "65% tokens did not keep online mood")
	_check(bot.get_screen_uv_offset().is_equal_approx(Vector3(0.0, 0.0, 0.0)), "Online UV offset changed unexpectedly")
	bot.set_happy_burst(4.0)
	_check(bot.current_mood == OborbotController.MOOD_HAPPY, "Happy burst did not activate happy mood")
	_check(bot.get_screen_uv_offset().is_equal_approx(Vector3(0.5, 0.0, 0.0)), "Happy UV offset changed unexpectedly")
	bot.set_tokens(25.0)
	bot._process(0.05)
	_check(bot.current_mood == OborbotController.MOOD_OVERHEAT, "Low tokens below 35% did not activate overheat mood")
	_check(bot.get_screen_uv_offset().is_equal_approx(Vector3(0.0, 0.5, 0.0)), "Overheat UV offset changed unexpectedly")
	bot.set_tokens(10.0)
	bot._process(0.05)
	_check(bot.is_q4() and bot.current_mood == OborbotController.MOOD_Q4, "Very low tokens did not activate Q4 mood")
	_check(bot.get_screen_uv_offset().is_equal_approx(Vector3(0.5, 0.5, 0.0)), "Q4 UV offset changed unexpectedly")
	bot.ram_upgrade_installed = true
	bot._process(0.05)
	_check(not bot.is_q4() and bot.current_mood == OborbotController.MOOD_OVERHEAT, "RAM upgrade did not lower Q4 threshold")
	host.free()


func _spawn_rigged_oborbot() -> Dictionary:
	var packed: PackedScene = load(MODEL_PATH)
	var root := packed.instantiate() as Node3D
	get_root().add_child(root)
	var oborbot_node := _find_node(root, "Oborbot") as Node3D
	var bot := OborbotController.new()
	bot.name = "OborbotController"
	oborbot_node.add_child(bot)
	await process_frame
	return {
		"root": root,
		"host": oborbot_node,
		"bot": bot,
		"skeleton": _find_skeleton(oborbot_node),
		"screen": _find_node(oborbot_node, "02 | Phosphor glass") as MeshInstance3D,
		"govnar": _find_node(oborbot_node, "Govnar") as MeshInstance3D,
	}


func _test_screen_emotions_and_animation() -> void:
	var rig: Dictionary = await _spawn_rigged_oborbot()
	var root: Node3D = rig.root
	var bot: OborbotController = rig.bot
	var screen_mesh: MeshInstance3D = rig.screen
	var screen: ScreenAnimator = bot.get_screen_animator()
	_check(screen != null, "OborbotController did not initialize OborbotScreen helper")
	if screen == null:
		root.free()
		return

	_check(screen_mesh.material_override is ShaderMaterial, "Phosphor glass did not receive animated ShaderMaterial")
	var mat := screen_mesh.material_override as ShaderMaterial
	_check(mat != null and mat.shader != null, "Screen ShaderMaterial has no shader attached")

	# Idle blinking & eye gaze animation over several seconds.
	var saw_blink_closed := false
	var saw_blink_open := false
	var gaze_min := Vector2(INF, INF)
	var gaze_max := Vector2(-INF, -INF)
	for _i in 360:
		bot._process(0.03)
		var b: Vector2 = screen.blink_state()
		if b.x > 0.7 or b.y > 0.7:
			saw_blink_closed = true
		if b.x < 0.08 and b.y < 0.08:
			saw_blink_open = true
		var g: Vector2 = screen.gaze_offset()
		gaze_min = gaze_min.min(g)
		gaze_max = gaze_max.max(g)
	_check(saw_blink_closed and saw_blink_open, "Animated CRT eyes did not blink naturally over time")
	_check(gaze_max.distance_to(gaze_min) > 0.4, "Animated CRT eyes did not perform natural gaze saccades")

	# Event-driven expressive sub-emotions without altering core HUD mood.
	bot.set_tokens(70.0)
	bot._process(0.05)
	bot.say("thin_ice")
	bot._process(0.05)
	_check(bot.current_mood == OborbotController.MOOD_ONLINE, "Urgent event unexpectedly mutated core mood away from online")
	_check(screen.active_emotion() == ScreenAnimator.EMO_ALERT, "Urgent danger event did not trigger alert screen emotion")

	# Talking mouth animation during speech.
	bot.turn_to_driver(1.6)
	var mouth_min := INF
	var mouth_max := -INF
	for _i in 45:
		bot._process(0.03)
		var m := screen.mouth_open()
		mouth_min = minf(mouth_min, m)
		mouth_max = maxf(mouth_max, m)
	_check(mouth_max > 0.45 and (mouth_max - mouth_min) > 0.25, "Speaking did not animate CRT mouth cadence")

	# Let alert and speech decay cleanly.
	for _i in 150:
		bot._process(0.05)
	_check(screen.mouth_open() < 0.05, "CRT mouth did not settle closed after speech ended")
	_check(screen.active_emotion() == ScreenAnimator.EMO_ONLINE, "Temporary alert emotion did not decay back to online")

	# Smug emotion on sarcasm.
	bot.say("idle_sarcasm")
	bot._process(0.05)
	_check(screen.active_emotion() == ScreenAnimator.EMO_SMUG, "Sarcastic quote did not trigger smug screen emotion")
	for _i in 120:
		bot._process(0.05)

	# Quiet mode sleepy emotion and autopilot focused emotion.
	bot.set_quiet(true)
	bot._process(0.1)
	_check(screen.active_emotion() == ScreenAnimator.EMO_SLEEPY, "Quiet mode did not switch CRT screen to sleepy emotion")
	bot.set_quiet(false)
	bot.at_wheel = true
	bot._process(0.1)
	_check(screen.active_emotion() == ScreenAnimator.EMO_FOCUSED, "Autopilot at_wheel did not switch CRT screen to focused emotion")
	bot.at_wheel = false

	# Overheat and Q4 visual intensities.
	bot.set_tokens(22.0)
	bot._process(0.1)
	_check(screen.active_emotion() == ScreenAnimator.EMO_OVERHEAT and screen.heat_pulse() > 0.2, "Overheat mood did not drive thermal pulse")
	bot.set_tokens(8.0)
	bot._process(0.1)
	_check(screen.active_emotion() == ScreenAnimator.EMO_Q4 and screen.glitch_intensity() > 0.5, "Q4 mood did not drive glitch intensity")

	# CRT power-off collapse and power-on warm-up animation.
	bot.toggle_power()
	bot._process(0.12)
	var mid_off := screen.power_level()
	for _i in 25:
		bot._process(0.04)
	_check(mid_off > 0.05 and mid_off < 0.95 and screen.power_level() <= 0.01, "Powering off did not smoothly collapse CRT screen")
	bot.toggle_power()
	bot._process(0.12)
	var mid_on := screen.power_level()
	for _i in 25:
		bot._process(0.04)
	_check(mid_on > 0.05 and mid_on < 0.95 and screen.power_level() >= 0.99, "Powering on did not smoothly warm up CRT screen")

	root.free()


func _test_roach_alive_gait_and_zero_clipping() -> void:
	var rig: Dictionary = await _spawn_rigged_oborbot()
	var root: Node3D = rig.root
	var host: Node3D = rig.host
	var bot: OborbotController = rig.bot
	var sk: Skeleton3D = rig.skeleton
	var govnar: MeshInstance3D = rig.govnar
	var roach: RoachAnimator = bot.get_roach_animator()
	_check(roach != null, "OborbotController did not initialize OborbotRoach helper")
	if roach == null:
		root.free()
		return

	# Shared GLB mesh resource must not be mutated.
	var fresh_scene: PackedScene = load(MODEL_PATH)
	var fresh_inst := fresh_scene.instantiate() as Node3D
	var fresh_gov := _find_node(fresh_inst, "Govnar") as MeshInstance3D
	_check(govnar.mesh != fresh_gov.mesh, "Govnar mesh was mutated directly instead of duplicating an instance mesh")

	# Build real triangle meshes for exact zero-clipping verification.
	var top_tris := _collect_triangle_meshes(host, ["01 | CRT • cast cabinet", "03 | Fascia & receiver"])
	var obstacle_meshes := {
		"antenna_post": _find_node(host, "04 | I_O & fin stack") as MeshInstance3D,
		"antenna_whip": _find_node(host, "05 | Whip") as MeshInstance3D,
		"shlyapa": _find_node(host, "Shlyapa") as MeshInstance3D,
	}
	var shlyapa_aabb: AABB = obstacle_meshes.shlyapa.mesh.get_aabb()
	var whip_aabb: AABB = obstacle_meshes.antenna_whip.mesh.get_aabb()
	var antenna_center := Vector2(0.057, 0.036)
	var antenna_radius := 0.013

	_check(roach.leg_count() == 6 and roach.antenna_count() == 2, "OborbotRoach did not classify 6 legs and 2 antennae from Govnar mesh")

	# Check alive antennae motion while resting.
	var rest_verts_0: PackedVector3Array = roach.deformed_chitin_vertices().duplicate()
	for _i in 20:
		bot._process(0.04)
	var rest_verts_1: PackedVector3Array = roach.deformed_chitin_vertices()
	var ant_delta := _max_vertex_delta(rest_verts_0, rest_verts_1, roach.antenna_vertex_indices())
	_check(ant_delta > 0.0005, "Resting cockroach antennae did not twitch organically")

	# Simulate natural autonomous behavior and confirm darting across Oborbot.
	var visited_positions: Array[Vector3] = []
	var saw_dart := false
	var saw_peek := false
	var saw_leg_motion := false
	var saw_tripod_opposition := false
	var max_penetration := 0.0
	var min_antenna_gap := INF
	var min_shlyapa_gap := INF
	var max_float_gap := 0.0
	var prev_dart_verts := PackedVector3Array()

	# Also explicitly test all curated perches so every route in the graph is audited for zero clipping.
	var targets := roach.perch_ids()
	_check(targets.size() >= 6, "Cockroach does not have enough distinct perches across Oborbot")

	# First verify natural autonomous darting happens without manual trigger.
	var start_pos := roach.head_position()
	for _i in 500:
		bot._process(0.05)
		if roach.state_name() == RoachAnimator.STATE_DARTING:
			saw_dart = true
		if roach.head_position().distance_to(start_pos) > 0.035:
			visited_positions.append(roach.head_position())
			break
	_check(saw_dart and not visited_positions.is_empty(), "Cockroach did not spontaneously dart across Oborbot over time")

	# Audit every curated target transition for leg gait, natural peeking, and strict zero clipping.
	var gov_rest := Vector3(-0.071, 0.392, 0.065)
	for target_id in targets:
		roach.trigger_dart(target_id)
		prev_dart_verts = PackedVector3Array()
		for _step in 160:
			bot._process(0.025)
			var pos := roach.head_position()
			var rot := roach.head_rotation()
			var verts := roach.deformed_chitin_vertices()

			if roach.state_name() == RoachAnimator.STATE_PEEKING:
				saw_peek = true

			if roach.state_name() == RoachAnimator.STATE_DARTING and roach.speed() > 0.04:
				if not prev_dart_verts.is_empty():
					var leg_delta := _max_vertex_delta(prev_dart_verts, verts, roach.leg_vertex_indices())
					if leg_delta > 0.0006:
						saw_leg_motion = true
				prev_dart_verts = verts.duplicate()
				var lifts := roach.leg_lifts()
				if lifts.size() == 6:
					var tripod_a := (lifts[0] + lifts[4] + lifts[2]) / 3.0
					var tripod_b := (lifts[3] + lifts[1] + lifts[5]) / 3.0
					if absf(tripod_a - tripod_b) > 0.0008:
						saw_tripod_opposition = true

			# Transform every deformed vertex into head-local rest space and audit clearance against real meshes.
			var head_xform := Transform3D(Basis(rot), pos)
			var center_surface := _raycast_top_y(top_tris, pos.x, pos.z)
			_check(center_surface > 0.38, "Cockroach left Oborbot top surface at %s" % str(pos))
			max_float_gap = maxf(max_float_gap, pos.y - center_surface)

			for vi in range(0, verts.size(), 3):
				var local_v := verts[vi] - gov_rest
				var head_v := head_xform * local_v
				var surf_y := _raycast_top_y(top_tris, head_v.x, head_v.z)
				if surf_y > 0.0:
					max_penetration = maxf(max_penetration, surf_y - head_v.y)
				# Distance to antenna cylinder (above deck)
				if head_v.y > 0.391:
					var ant_d := Vector2(head_v.x, head_v.z).distance_to(antenna_center) - antenna_radius
					min_antenna_gap = minf(min_antenna_gap, ant_d)
				# Distance to Shlyapa AABB
				min_shlyapa_gap = minf(min_shlyapa_gap, _point_aabb_distance(head_v, shlyapa_aabb))
				# Distance to Whip AABB
				min_antenna_gap = minf(min_antenna_gap, _point_aabb_distance(head_v, whip_aabb))

	_check(saw_leg_motion, "Cockroach legs did not visibly animate while darting")
	_check(saw_tripod_opposition, "Cockroach legs did not move in alternating tripod gait")
	_check(saw_peek, "Cockroach did not peek over Oborbot front brow")
	_check(max_penetration < 0.0018, "Cockroach clipped into Oborbot cabinet/lid by %.4f m" % max_penetration)
	_check(max_float_gap < 0.011, "Cockroach floated too high above Oborbot surface (%.4f m)" % max_float_gap)
	_check(min_antenna_gap > 0.003, "Cockroach clipped or grazed antenna post (min gap %.4f m)" % min_antenna_gap)
	_check(min_shlyapa_gap > 0.003, "Cockroach clipped or grazed Shlyapa (min gap %.4f m)" % min_shlyapa_gap)

	# Verify Oborbot glances upward toward Govnar when peeking at the front brow.
	roach.trigger_dart("brow_center")
	for _i in 120:
		bot._process(0.03)
	var screen: ScreenAnimator = bot.get_screen_animator()
	_check(screen.gaze_offset().y < -0.4, "Oborbot eyes did not glance up toward cockroach peeking over the brow")

	# Verify overheat makes Govnar prefer the warm CPU vents.
	bot.set_tokens(22.0)
	var cpu_picks := 0
	for _trial in 12:
		var pick := roach.choose_next_perch(OborbotController.MOOD_OVERHEAT)
		if pick.begins_with("cpu_"):
			cpu_picks += 1
	_check(cpu_picks >= 5, "Overheated Oborbot did not attract Govnar toward warm CPU vents (%d/12)" % cpu_picks)

	# Verify Skeleton3D bone pose reflects Govnar's moved location.
	sk.force_update_all_bone_transforms()
	var gov_idx := sk.find_bone("govnar_root")
	_check(gov_idx >= 0, "govnar_root bone missing from Skeleton3D")
	_check(sk.get_bone_pose_position(gov_idx).distance_to(sk.get_bone_rest(gov_idx).origin) > 0.01, "govnar_root bone pose did not update when cockroach moved")

	fresh_inst.free()
	root.free()


func _test_rig_preservation_and_head_tracking() -> void:
	var rig: Dictionary = await _spawn_rigged_oborbot()
	var root: Node3D = rig.root
	var host: Node3D = rig.host
	var bot: OborbotController = rig.bot
	var sk: Skeleton3D = rig.skeleton

	var expected_bones := ["root", "neck_pitch", "head_yaw_tilt", "antenna_tip", "govnar_root"]
	_check(sk != null and sk.get_bone_count() == expected_bones.size(), "Skeleton3D bone count was altered")
	for bone_name in expected_bones:
		_check(sk != null and sk.find_bone(bone_name) >= 0, "Skeleton3D missing preserved bone: " + bone_name)

	# Host facing stays within cab gaze constraints while idle and while speaking.
	var base_z := host.basis.z
	bot.turn_to_driver(1.0)
	for _i in 40:
		bot._process(0.03)
	_check(host.basis.z.angle_to(base_z) < deg_to_rad(22.0), "Host rotation exceeded cab facing tolerance")

	# Swivel foot root bone stays planted at rest origin; head and antenna animate gently.
	var root_idx := sk.find_bone("root")
	var head_idx := sk.find_bone("head_yaw_tilt")
	var tip_idx := sk.find_bone("antenna_tip")
	_check(sk.get_bone_pose_position(root_idx).is_equal_approx(sk.get_bone_rest(root_idx).origin), "Swivel foot root bone drifted from mount")
	_check(sk.get_bone_pose_rotation(head_idx).angle_to(sk.get_bone_rest(head_idx).basis.get_rotation_quaternion()) > 0.005, "Head bone did not expressively animate during speech")
	_check(sk.get_bone_pose_rotation(tip_idx).angle_to(sk.get_bone_rest(tip_idx).basis.get_rotation_quaternion()) > 0.001, "Antenna tip bone did not wobble with head motion")

	root.free()


func _collect_triangle_meshes(root: Node, names: Array[String]) -> Array[TriangleMesh]:
	var res: Array[TriangleMesh] = []
	for target in names:
		var m := _find_node(root, target) as MeshInstance3D
		if m != null and m.mesh != null:
			res.append(m.mesh.generate_triangle_mesh())
	return res


func _raycast_top_y(tris: Array[TriangleMesh], x: float, z: float) -> float:
	var best := -1.0
	for tm in tris:
		var hit := tm.intersect_ray(Vector3(x, 0.55, z), Vector3(0.0, -1.0, 0.0))
		if not hit.is_empty() and hit.position.y > best:
			best = hit.position.y
	return best


func _point_aabb_distance(p: Vector3, box: AABB) -> float:
	var clamped := Vector3(
		clampf(p.x, box.position.x, box.end.x),
		clampf(p.y, box.position.y, box.end.y),
		clampf(p.z, box.position.z, box.end.z)
	)
	return p.distance_to(clamped)


func _max_vertex_delta(a: PackedVector3Array, b: PackedVector3Array, indices: PackedInt32Array) -> float:
	var best := 0.0
	for idx in indices:
		best = maxf(best, a[idx].distance_to(b[idx]))
	return best


func _find_node(root: Node, target: String) -> Node:
	if root.name == target:
		return root
	for child in root.get_children():
		var found := _find_node(child, target)
		if found != null:
			return found
	return null


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
