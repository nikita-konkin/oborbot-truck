class_name OborbotRoach
extends RefCounted
## Animates Govnar (Таранак), Oborbot's crowned cockroach, across the top of
## Oborbot's CRT cabinet with lifelike burst-pause darting, warm-CPU affinity,
## brow peeking, alternating 6-leg tripod gait, terrain-adaptive foot clearance,
## and twitching antennae while preserving the original Skeleton3D rig.

const MOOD_ONLINE := "online"
const MOOD_HAPPY := "happy"
const MOOD_OVERHEAT := "overheat"
const MOOD_Q4 := "glitch_q4"
const MOOD_OFF := "off"

const STATE_RESTING := "resting"
const STATE_ALERT := "alert"
const STATE_DARTING := "darting"
const STATE_PEEKING := "peeking"

const GOV_REST := Vector3(-0.071, 0.392, 0.065)
const HEAD_ORIGIN_Y := 0.182

const LID_CENTER := Vector2(0.0, 0.042)
const LID_HALF := Vector2(0.0695, 0.0395)
const LID_RADIUS := 0.011
const LID_TOP_Y := 0.3985
const DECK_Y := 0.3920

const ANTENNA_CENTER := Vector2(0.057, 0.036)
const ANTENNA_CLEAR := 0.055
const SHLYAPA_CENTER := Vector2(0.076, 0.058)
const SHLYAPA_CLEAR := 0.052

const PERCHES := {
	"home": {"pos": Vector2(-0.071, 0.065), "yaw": 0.12, "peek": false},
	"rear_left": {"pos": Vector2(-0.074, 0.024), "yaw": 0.45, "peek": false},
	"cpu_left": {"pos": Vector2(-0.036, 0.032), "yaw": -0.35, "peek": false},
	"cpu_rear": {"pos": Vector2(-0.016, 0.022), "yaw": 0.18, "peek": false},
	"cpu_center": {"pos": Vector2(-0.008, 0.044), "yaw": -0.22, "peek": false},
	"cpu_front": {"pos": Vector2(-0.010, 0.064), "yaw": 0.08, "peek": false},
	"brow_left": {"pos": Vector2(-0.066, 0.087), "yaw": -0.08, "peek": true},
	"brow_center": {"pos": Vector2(-0.004, 0.088), "yaw": 0.0, "peek": true},
	"brow_right": {"pos": Vector2(0.030, 0.088), "yaw": -0.24, "peek": true},
}

const NEIGHBORS := {
	"home": ["brow_left", "cpu_left", "cpu_front", "rear_left"],
	"rear_left": ["home", "cpu_left", "cpu_rear"],
	"cpu_left": ["home", "rear_left", "cpu_rear", "cpu_center", "cpu_front"],
	"cpu_rear": ["rear_left", "cpu_left", "cpu_center"],
	"cpu_center": ["cpu_left", "cpu_rear", "cpu_front", "brow_center"],
	"cpu_front": ["home", "cpu_left", "cpu_center", "brow_left", "brow_center", "brow_right"],
	"brow_left": ["home", "cpu_front", "brow_center"],
	"brow_center": ["brow_left", "cpu_front", "cpu_center", "brow_right"],
	"brow_right": ["brow_center", "cpu_front"],
}

var _skeleton: Skeleton3D = null
var _gov_bone: int = -1
var _mesh_instance: MeshInstance3D = null
var _live_mesh: ArrayMesh = null
var _mesh_rid: RID = RID()

var _rest_verts: PackedVector3Array = PackedVector3Array()
var _deformed_verts: PackedVector3Array = PackedVector3Array()
var _pos_bytes: PackedByteArray = PackedByteArray()

# Each leg: {side: int, index: int, tripod: int, pivot: Vector3, tip_local: Vector3, verts: PackedInt32Array, weights: PackedFloat32Array}
var _legs: Array[Dictionary] = []
var _antennae: Array[Dictionary] = []
var _feelers: Array[Dictionary] = []
var _all_leg_indices: PackedInt32Array = PackedInt32Array()
var _all_antenna_indices: PackedInt32Array = PackedInt32Array()
var _leg_lifts: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

var _state: String = STATE_RESTING
var _state_timer: float = 2.6
var _current_perch: String = "home"
var _route: Array[String] = []
var _route_index: int = 0
var _mid_pause_timer: float = 0.0
var _mid_pause_done: bool = false

var _pos_xz: Vector2 = Vector2(GOV_REST.x, GOV_REST.z)
var _pos_y: float = GOV_REST.y
var _yaw: float = 0.0
var _pitch: float = 0.0
var _roll: float = 0.0
var _speed: float = 0.0
var _target_speed: float = 0.19
var _turn_rate: float = 0.0
var _gait_phase: float = 0.0
var _clock: float = 0.0
var _wiggle_seed: float = 0.0
var _startle_energy: float = 0.0
var _idle_yaw_target: float = 0.0
var _idle_look_timer: float = 1.6
var _dart_curve_sign: float = 1.0
var _seg_start: Vector2 = Vector2(GOV_REST.x, GOV_REST.z)
var _seg_end: Vector2 = Vector2(GOV_REST.x, GOV_REST.z)
var _seg_progress: float = 1.0
var _seg_length: float = 0.01

var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 3233) -> void:
	_rng.seed = seed_value


func bind(skeleton: Skeleton3D, govnar_mesh: MeshInstance3D) -> void:
	_skeleton = skeleton
	_mesh_instance = govnar_mesh
	if _skeleton != null:
		_gov_bone = _skeleton.find_bone("govnar_root")
	if _mesh_instance != null and _mesh_instance.mesh != null:
		_prepare_instance_mesh(_mesh_instance)
		_classify_chitin_parts()
	_sync_pose_and_mesh()


func step(delta: float, mood: String, powered: bool) -> void:
	_clock += delta
	_startle_energy = maxf(0.0, _startle_energy - delta * 0.75)

	match _state:
		STATE_RESTING:
			_step_resting(delta, mood, powered)
		STATE_ALERT:
			_step_alert(delta)
		STATE_DARTING:
			_step_darting(delta)
		STATE_PEEKING:
			_step_peeking(delta, mood, powered)

	var motion_rate := _speed * 215.0 + absf(_turn_rate) * 16.0
	if motion_rate > 0.2:
		_gait_phase = fmod(_gait_phase + delta * motion_rate, TAU)
	else:
		_gait_phase = lerpf(_gait_phase, roundf(_gait_phase / PI) * PI, 1.0 - exp(-delta * 10.0))

	_update_surface_pose(delta)
	_sync_pose_and_mesh()


func notify_mood(mood: String) -> void:
	if mood == MOOD_Q4 or mood == MOOD_OFF:
		_startle_energy = 1.0
		if _state == STATE_RESTING or _state == STATE_PEEKING:
			var shelter := "rear_left" if _current_perch != "rear_left" else "home"
			trigger_dart(shelter, true)
	elif mood == MOOD_OVERHEAT:
		if _state == STATE_RESTING and not _current_perch.begins_with("cpu_"):
			_state_timer = minf(_state_timer, 1.1)


func notify_impulse(strength: float = 0.7) -> void:
	_startle_energy = clampf(_startle_energy + strength, 0.0, 1.2)
	if strength >= 0.75 and (_state == STATE_RESTING or _state == STATE_PEEKING):
		trigger_dart(choose_next_perch(MOOD_ONLINE), true)


func trigger_dart(target_id: String, immediate: bool = false) -> void:
	if not PERCHES.has(target_id):
		return
	_route = _plan_route(_current_perch, target_id)
	if _route.size() <= 1:
		var goal: Vector2 = PERCHES[target_id].pos
		if _pos_xz.distance_to(goal) < 0.004:
			_current_perch = target_id
			_enter_arrival_state(target_id)
			return
		_route = [_current_perch, target_id]
	_route_index = 1
	_mid_pause_done = false
	_mid_pause_timer = 0.0
	_target_speed = _rng.randf_range(0.16, 0.24) * (1.2 if _startle_energy > 0.4 else 1.0)
	_setup_segment(_route[_route_index])
	if immediate:
		_state = STATE_DARTING
		_state_timer = 0.0
	else:
		_state = STATE_ALERT
		_state_timer = _rng.randf_range(0.24, 0.52)


func choose_next_perch(mood: String) -> String:
	var candidates: Array[String] = []
	var weights: Array[float] = []
	for id: String in PERCHES.keys():
		if id == _current_perch:
			continue
		var w := 1.0
		if mood == MOOD_OVERHEAT and id.begins_with("cpu_"):
			w = 4.2
		elif mood == MOOD_HAPPY and id.begins_with("brow_"):
			w = 2.6
		elif (mood == MOOD_Q4 or mood == MOOD_OFF) and (id == "rear_left" or id == "home"):
			w = 3.5
		elif id.begins_with("brow_"):
			w = 1.65
		elif id == "home":
			w = 1.4
		candidates.append(id)
		weights.append(w)
	var total := 0.0
	for w in weights:
		total += w
	var pick := _rng.randf() * total
	var acc := 0.0
	for i in candidates.size():
		acc += weights[i]
		if pick <= acc:
			return candidates[i]
	return candidates[0] if not candidates.is_empty() else "home"


func screen_attention() -> float:
	if _state == STATE_PEEKING:
		return 1.0
	if _pos_xz.y > 0.075 and _state == STATE_DARTING:
		return 0.72
	return 0.0


func state_name() -> String:
	return _state


func head_position() -> Vector3:
	return Vector3(_pos_xz.x, _pos_y, _pos_xz.y)


func head_rotation() -> Quaternion:
	return Quaternion.from_euler(Vector3(_pitch, _yaw, _roll))


func speed() -> float:
	return _speed


func gait_phase() -> float:
	return _gait_phase


func leg_count() -> int:
	return _legs.size()


func antenna_count() -> int:
	return _antennae.size()


func leg_lifts() -> Array[float]:
	return _leg_lifts


func perch_ids() -> Array[String]:
	var ids: Array[String] = []
	for key in PERCHES.keys():
		ids.append(String(key))
	return ids


func deformed_chitin_vertices() -> PackedVector3Array:
	return _deformed_verts


func leg_vertex_indices() -> PackedInt32Array:
	return _all_leg_indices


func antenna_vertex_indices() -> PackedInt32Array:
	return _all_antenna_indices


func surface_height_at(x: float, z: float) -> float:
	var deck := DECK_Y
	if z > 0.095:
		var t_front := clampf((z - 0.095) / 0.016, 0.0, 1.0)
		deck -= pow(t_front, 1.55) * 0.0055
	elif z < 0.010:
		deck -= clampf((0.010 - z) / 0.012, 0.0, 1.0) * 0.0022
	if absf(x) > 0.096:
		deck -= clampf((absf(x) - 0.096) / 0.016, 0.0, 1.0) * 0.0025

	var q := Vector2(absf(x - LID_CENTER.x), absf(z - LID_CENTER.y)) - (LID_HALF - Vector2(LID_RADIUS, LID_RADIUS))
	var dist := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - LID_RADIUS
	var lid_blend := smoothstep(0.0025, -0.0035, dist)
	return maxf(deck, lerpf(deck, LID_TOP_Y, lid_blend))


func _step_resting(delta: float, mood: String, powered: bool) -> void:
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 16.0))
	_idle_look_timer -= delta
	if _idle_look_timer <= 0.0:
		_idle_look_timer = _rng.randf_range(1.4, 3.6)
		var base_yaw: float = float(PERCHES[_current_perch].yaw)
		_idle_yaw_target = base_yaw + _rng.randf_range(-0.42, 0.42)
	var prev_yaw := _yaw
	_yaw = lerp_angle(_yaw, _idle_yaw_target, 1.0 - exp(-delta * 5.0))
	_turn_rate = (_yaw - prev_yaw) / maxf(delta, 0.001)

	_state_timer -= delta
	if _state_timer <= 0.0:
		var next_id := choose_next_perch(mood if powered else MOOD_OFF)
		trigger_dart(next_id, false)


func _step_alert(delta: float) -> void:
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 20.0))
	var aim := _seg_end - _pos_xz
	var prev_yaw := _yaw
	if aim.length_squared() > 0.000001:
		var target_yaw := atan2(aim.x, aim.y)
		_yaw = lerp_angle(_yaw, target_yaw, 1.0 - exp(-delta * 14.0))
	_turn_rate = (_yaw - prev_yaw) / maxf(delta, 0.001)
	_state_timer -= delta
	if _state_timer <= 0.0:
		_state = STATE_DARTING


func _step_darting(delta: float) -> void:
	if _mid_pause_timer > 0.0:
		_mid_pause_timer = maxf(0.0, _mid_pause_timer - delta)
		_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 24.0))
		_turn_rate = 0.0
		return

	var remaining := (1.0 - _seg_progress) * _seg_length
	var desired_speed := _target_speed
	if remaining < 0.018:
		desired_speed = maxf(0.045, _target_speed * (remaining / 0.018))
	_speed = lerpf(_speed, desired_speed, 1.0 - exp(-delta * 18.0))

	var step_dist := _speed * delta
	var prev_pos := _pos_xz
	_seg_progress = minf(1.0, _seg_progress + step_dist / maxf(_seg_length, 0.001))

	var lin := _seg_start.lerp(_seg_end, _seg_progress)
	var dir := (_seg_end - _seg_start).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var arc := sin(_seg_progress * PI) * minf(_seg_length * 0.14, 0.009) * _dart_curve_sign
	var candidate := _push_clear_of_obstacles(lin + perp * arc)
	_pos_xz = candidate

	var move_vec := _pos_xz - prev_pos
	var prev_yaw := _yaw
	if move_vec.length_squared() > 0.00000004:
		var move_yaw := atan2(move_vec.x, move_vec.y)
		_yaw = lerp_angle(_yaw, move_yaw, 1.0 - exp(-delta * 20.0))
	_turn_rate = (_yaw - prev_yaw) / maxf(delta, 0.001)

	# Classic cockroach brief mid-dart freeze-check.
	if not _mid_pause_done and _seg_progress > 0.44 and _seg_progress < 0.58 and _seg_length > 0.04 and _rng.randf() < 0.35:
		_mid_pause_done = true
		_mid_pause_timer = _rng.randf_range(0.14, 0.32)
		return

	if _seg_progress >= 1.0:
		_current_perch = _route[_route_index]
		_route_index += 1
		if _route_index < _route.size():
			_setup_segment(_route[_route_index])
			if _rng.randf() < 0.38:
				_mid_pause_timer = _rng.randf_range(0.12, 0.28)
		else:
			_enter_arrival_state(_current_perch)


func _step_peeking(delta: float, mood: String, powered: bool) -> void:
	_speed = lerpf(_speed, 0.0, 1.0 - exp(-delta * 18.0))
	var peek_yaw: float = float(PERCHES[_current_perch].yaw) + sin(_clock * 1.4) * 0.16
	var prev_yaw := _yaw
	_yaw = lerp_angle(_yaw, peek_yaw, 1.0 - exp(-delta * 7.0))
	_turn_rate = (_yaw - prev_yaw) / maxf(delta, 0.001)
	_state_timer -= delta
	if _state_timer <= 0.0:
		var next_id := choose_next_perch(mood if powered else MOOD_OFF)
		trigger_dart(next_id, false)


func _enter_arrival_state(perch_id: String) -> void:
	_speed = 0.0
	_turn_rate = 0.0
	if bool(PERCHES[perch_id].peek):
		_state = STATE_PEEKING
		_state_timer = _rng.randf_range(2.0, 4.2)
	else:
		_state = STATE_RESTING
		_idle_yaw_target = float(PERCHES[perch_id].yaw)
		_state_timer = _rng.randf_range(4.2, 9.5)


func _setup_segment(next_perch: String) -> void:
	_seg_start = _pos_xz
	_seg_end = PERCHES[next_perch].pos
	_seg_length = maxf(0.002, _seg_start.distance_to(_seg_end))
	_seg_progress = 0.0
	_dart_curve_sign = 1.0 if _rng.randf() < 0.5 else -1.0
	_wiggle_seed = _rng.randf_range(0.0, TAU)


func _push_clear_of_obstacles(p: Vector2) -> Vector2:
	var out := Vector2(clampf(p.x, -0.078, 0.036), clampf(p.y, 0.018, 0.090))
	var d_ant := out - ANTENNA_CENTER
	if d_ant.length() < ANTENNA_CLEAR:
		var n := d_ant.normalized() if d_ant.length_squared() > 0.000001 else Vector2(-1.0, 0.0)
		out = ANTENNA_CENTER + n * ANTENNA_CLEAR
	var d_fly := out - SHLYAPA_CENTER
	if d_fly.length() < SHLYAPA_CLEAR:
		var n := d_fly.normalized() if d_fly.length_squared() > 0.000001 else Vector2(-1.0, 0.5).normalized()
		out = SHLYAPA_CENTER + n * SHLYAPA_CLEAR
	return Vector2(clampf(out.x, -0.078, 0.036), clampf(out.y, 0.018, 0.090))


func _plan_route(from_id: String, to_id: String) -> Array[String]:
	if from_id == to_id:
		return [from_id]
	var queue: Array[Array] = [[from_id]]
	var visited: Dictionary = {from_id: true}
	while not queue.is_empty():
		var path: Array = queue.pop_front()
		var last: String = String(path[-1])
		for nb: String in NEIGHBORS.get(last, []):
			if visited.has(nb):
				continue
			var next_path: Array = path.duplicate()
			next_path.append(nb)
			if nb == to_id:
				var typed: Array[String] = []
				for step_id in next_path:
					typed.append(String(step_id))
				return typed
			visited[nb] = true
			queue.append(next_path)
	return [from_id, to_id]


func _update_surface_pose(delta: float) -> void:
	var fwd := Vector2(sin(_yaw), cos(_yaw))
	var right := Vector2(cos(_yaw), -sin(_yaw))
	var p_front := _pos_xz + fwd * 0.014
	var p_back := _pos_xz - fwd * 0.014
	var p_right := _pos_xz + right * 0.016
	var p_left := _pos_xz - right * 0.016

	var y_c := surface_height_at(_pos_xz.x, _pos_xz.y)
	var y_f := surface_height_at(p_front.x, p_front.y)
	var y_b := surface_height_at(p_back.x, p_back.y)
	var y_r := surface_height_at(p_right.x, p_right.y)
	var y_l := surface_height_at(p_left.x, p_left.y)

	# Keep the abdomen and thorax strictly clear of both cabinet deck and raised CPU lid.
	var body_clear_y := maxf(y_c, maxf((y_f + y_b) * 0.5, (y_l + y_r) * 0.5))
	var stride_bob := absf(sin(_gait_phase)) * 0.0007 * clampf(_speed * 8.0, 0.0, 1.0)
	var breath_bob := sin(_clock * 3.1) * 0.00018
	var target_y := body_clear_y + 0.0004 + stride_bob + breath_bob

	var slope_pitch := clampf(-atan2(y_f - y_b, 0.028), -0.34, 0.34)
	var slope_roll := clampf(atan2(y_r - y_l, 0.032), -0.26, 0.26)
	if _state == STATE_PEEKING:
		slope_pitch += 0.14
	elif _state == STATE_ALERT:
		slope_pitch -= 0.06
	elif _state == STATE_DARTING:
		slope_roll += sin(_gait_phase) * 0.045 * clampf(_speed * 6.0, 0.0, 1.0)

	var blend := 1.0 - exp(-delta * 18.0)
	_pos_y = lerpf(_pos_y, target_y, blend)
	# Never let smoothed Y lag underneath the hard surface below the body!
	var hard_floor := maxf(y_c, maxf(y_f, y_b) - 0.0022) + 0.0003
	if _pos_y < hard_floor:
		_pos_y = hard_floor
	_pitch = lerpf(_pitch, slope_pitch, blend)
	_roll = lerpf(_roll, slope_roll, blend)


func _sync_pose_and_mesh() -> void:
	if _skeleton != null and _gov_bone >= 0:
		_skeleton.set_bone_pose_position(_gov_bone, Vector3(_pos_xz.x, _pos_y - HEAD_ORIGIN_Y, _pos_xz.y))
		_skeleton.set_bone_pose_rotation(_gov_bone, head_rotation())
	if not _rest_verts.is_empty():
		_deform_chitin_appendages()


func _deform_chitin_appendages() -> void:
	var n := _rest_verts.size()
	for i in n:
		_deformed_verts[i] = _rest_verts[i]

	var stride_amp := clampf(_speed * 6.2 + absf(_turn_rate) * 0.22, 0.0, 1.0)
	var head_basis := Basis(head_rotation())
	var head_origin := head_position()

	# 1. Six articulated legs in alternating tripod gait + terrain-adaptive clearance.
	for li in _legs.size():
		var leg_data: Dictionary = _legs[li]
		var side: int = int(leg_data.side)
		var tripod: int = int(leg_data.tripod)
		var pivot: Vector3 = leg_data.pivot
		var tip_local: Vector3 = leg_data.tip_local
		var verts: PackedInt32Array = leg_data.verts
		var weights: PackedFloat32Array = leg_data.weights

		var phase := _gait_phase + (PI if tripod == 1 else 0.0)
		var swing_sin := sin(phase)
		var stride_cos := cos(phase)
		var gait_lift := maxf(0.0, swing_sin) * 0.0042 * stride_amp
		var stride_yaw := stride_cos * 0.34 * stride_amp * float(side)
		var idle_fidget := sin(_clock * 2.2 + float(li) * 1.3) * 0.015 * (1.0 - stride_amp)

		# Compute exact world-in-head foot clearance above the real surface at this leg's tip!
		var tip_head := head_origin + head_basis * tip_local
		var surf_y := surface_height_at(tip_head.x, tip_head.z)
		var terrain_lift := maxf(0.0, (surf_y + 0.0006) - tip_head.y)
		var total_lift := gait_lift + terrain_lift
		if li < _leg_lifts.size():
			_leg_lifts[li] = gait_lift

		for k in verts.size():
			var idx := verts[k]
			var w := weights[k]
			var rel := _rest_verts[idx] - pivot
			var yaw_ang := (stride_yaw + idle_fidget) * w
			var cy := cos(yaw_ang)
			var sy := sin(yaw_ang)
			var rx := rel.x * cy - rel.z * sy
			var rz := rel.x * sy + rel.z * cy
			var ry := rel.y + total_lift * w
			# Slight knee arch when lifting in swing phase.
			if gait_lift > 0.0002:
				ry += sin(w * PI) * gait_lift * 0.35
			_deformed_verts[idx] = pivot + Vector3(rx, ry, rz)

	# 2. Expressive continuously-alive antennae (whip flex from base to tip).
	var ant_energy := 1.0 + _startle_energy * 1.4 + (0.9 if _state == STATE_ALERT or _state == STATE_PEEKING else 0.0) + stride_amp * 0.7
	for ai in _antennae.size():
		var ant: Dictionary = _antennae[ai]
		var side: int = int(ant.side)
		var pivot: Vector3 = ant.pivot
		var verts: PackedInt32Array = ant.verts
		var weights: PackedFloat32Array = ant.weights
		var f1 := 5.4 if side < 0 else 6.1
		var f2 := 13.5 if side < 0 else 11.8
		var yaw_wave := (sin(_clock * f1 + float(side)) * 0.14 + sin(_clock * f2) * 0.055 * ant_energy)
		var pitch_wave := (cos(_clock * (f1 * 0.78) + float(side) * 0.6) * 0.12 + sin(_clock * (f2 * 0.9)) * 0.05 * ant_energy)
		if _state == STATE_DARTING:
			yaw_wave -= float(side) * 0.14
		for k in verts.size():
			var idx := verts[k]
			var flex := pow(weights[k], 1.35)
			var rel := _rest_verts[idx] - pivot
			var a_y := yaw_wave * flex
			var a_x := pitch_wave * flex
			var cy := cos(a_y)
			var sy := sin(a_y)
			var cx := cos(a_x)
			var sx := sin(a_x)
			var x1 := rel.x * cy - rel.z * sy
			var z1 := rel.x * sy + rel.z * cy
			var y2 := rel.y * cx - z1 * sx
			var z2 := rel.y * sx + z1 * cx
			_deformed_verts[idx] = pivot + Vector3(x1, y2, z2)

	# 3. Subtle lively feeler/palp twitches.
	for fi in _feelers.size():
		var fl: Dictionary = _feelers[fi]
		var side: int = int(fl.side)
		var pivot: Vector3 = fl.pivot
		var verts: PackedInt32Array = fl.verts
		var weights: PackedFloat32Array = fl.weights
		var twitch := sin(_clock * (11.5 + float(fi) * 2.3)) * 0.16 * ant_energy
		for k in verts.size():
			var idx := verts[k]
			var w := weights[k]
			var rel := _rest_verts[idx] - pivot
			var a := twitch * w * float(side)
			var c := cos(a)
			var s := sin(a)
			_deformed_verts[idx] = pivot + Vector3(rel.x * c - rel.z * s, rel.y + absf(twitch) * 0.0005 * w, rel.x * s + rel.z * c)

	# Upload deformed positions to surface 0 in-place (float32 XYZ tightly packed at offset 0).
	if _mesh_rid.is_valid() and _pos_bytes.size() == n * 12:
		for i in n:
			var v := _deformed_verts[i]
			var off := i * 12
			_pos_bytes.encode_float(off, v.x)
			_pos_bytes.encode_float(off + 4, v.y)
			_pos_bytes.encode_float(off + 8, v.z)
		RenderingServer.mesh_surface_update_vertex_region(_mesh_rid, 0, 0, _pos_bytes)


func _prepare_instance_mesh(mesh_inst: MeshInstance3D) -> void:
	var src := mesh_inst.mesh
	if src == null or src.get_surface_count() == 0:
		return
	var dup := ArrayMesh.new()
	for s in src.get_surface_count():
		var arrays := src.surface_get_arrays(s)
		if s == 0:
			dup.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, 0)
		else:
			dup.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		dup.surface_set_material(s, src.surface_get_material(s))
	# Generous custom AABB covering the whole top of Oborbot's head so Govnar is never frustum-culled.
	dup.custom_aabb = AABB(Vector3(-0.16, 0.34, -0.06), Vector3(0.32, 0.14, 0.22))
	mesh_inst.mesh = dup
	_live_mesh = dup
	_mesh_rid = dup.get_rid()
	var surf0 := dup.surface_get_arrays(0)
	_rest_verts = (surf0[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	_deformed_verts = _rest_verts.duplicate()
	_pos_bytes.resize(_rest_verts.size() * 12)


func _classify_chitin_parts() -> void:
	_legs.clear()
	_antennae.clear()
	_feelers.clear()
	_all_leg_indices = PackedInt32Array()
	_all_antenna_indices = PackedInt32Array()
	if _live_mesh == null or _rest_verts.is_empty():
		return

	var arr := _live_mesh.surface_get_arrays(0)
	var indices: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var n := _rest_verts.size()

	var pos_to_id: Dictionary = {}
	var v_group := PackedInt32Array()
	v_group.resize(n)
	var adj: Array = []
	for i in n:
		var v := _rest_verts[i]
		var key := Vector3i(roundi(v.x * 10000.0), roundi(v.y * 10000.0), roundi(v.z * 10000.0))
		if not pos_to_id.has(key):
			pos_to_id[key] = adj.size()
			adj.append([])
		v_group[i] = pos_to_id[key]

	for t in range(0, indices.size(), 3):
		var a := v_group[indices[t]]
		var b := v_group[indices[t + 1]]
		var c := v_group[indices[t + 2]]
		adj[a].append(b); adj[a].append(c)
		adj[b].append(a); adj[b].append(c)
		adj[c].append(a); adj[c].append(b)

	var visited := PackedByteArray()
	visited.resize(adj.size())
	var comp_id := PackedInt32Array()
	comp_id.resize(adj.size())
	var num_comps := 0
	for i in adj.size():
		if visited[i] != 0:
			continue
		var stack: Array[int] = [i]
		visited[i] = 1
		while not stack.is_empty():
			var cur: int = stack.pop_back()
			comp_id[cur] = num_comps
			for nb in adj[cur]:
				if visited[nb] == 0:
					visited[nb] = 1
					stack.append(nb)
		num_comps += 1

	var raw_legs: Array[Dictionary] = []
	for c in num_comps:
		var verts := PackedInt32Array()
		var mn := Vector3(INF, INF, INF)
		var mx := Vector3(-INF, -INF, -INF)
		var center := Vector3.ZERO
		for i in n:
			if comp_id[v_group[i]] == c:
				verts.append(i)
				var rel := _rest_verts[i] - GOV_REST
				mn = mn.min(rel)
				mx = mx.max(rel)
				center += rel
		if verts.is_empty():
			continue
		center /= float(verts.size())

		# Classify by exact anatomical bounds relative to GOV_REST.
		if mn.x < -0.005 and mx.x > 0.005:
			# Abdomen sits across X=0; stays rigid with govnar_root.
			continue
		var side := -1 if center.x < 0.0 else 1
		if mn.y > 0.020:
			# Antenna (high Y, extends outward and forward).
			var pivot := GOV_REST + Vector3(float(side) * 0.006, 0.025, 0.018)
			var weights := _compute_weights(verts, pivot)
			_antennae.append({"side": side, "pivot": pivot, "verts": verts, "weights": weights})
			for idx in verts:
				_all_antenna_indices.append(idx)
		elif mn.y > 0.010 and mn.z > 0.019:
			# Mouth feeler / palp.
			var pivot := GOV_REST + Vector3(float(side) * 0.002, 0.017, 0.022)
			var weights := _compute_weights(verts, pivot)
			_feelers.append({"side": side, "pivot": pivot, "verts": verts, "weights": weights})
		else:
			# Articulated leg! Find hip pivot (closest vertex to centerline) and foot tip (lowest Y).
			var hip := _rest_verts[verts[0]]
			var tip := _rest_verts[verts[0]]
			var best_hip_x := INF
			var best_tip_y := INF
			for idx in verts:
				var v := _rest_verts[idx]
				var ax := absf(v.x - GOV_REST.x)
				if ax < best_hip_x:
					best_hip_x = ax
					hip = v
				if v.y < best_tip_y:
					best_tip_y = v.y
					tip = v
			var weights := _compute_weights(verts, hip)
			raw_legs.append({
				"side": side,
				"z_center": center.z,
				"pivot": hip,
				"tip_local": tip - GOV_REST,
				"verts": verts,
				"weights": weights,
			})

	# Order legs deterministically: Left (front=0, mid=1, rear=2), Right (front=3, mid=4, rear=5).
	raw_legs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if int(a.side) != int(b.side):
			return int(a.side) < int(b.side)
		return float(a.z_center) > float(b.z_center)
	)
	for i in raw_legs.size():
		var item := raw_legs[i]
		var side_i: int = int(item.side)
		var slot := i % 3
		# Alternating tripod gait: {L0, R1, L2} = tripod 0; {R0, L1, R2} = tripod 1.
		var tripod := (slot + (0 if side_i < 0 else 1)) % 2
		item["index"] = slot
		item["tripod"] = tripod
		_legs.append(item)
		for idx in (item.verts as PackedInt32Array):
			_all_leg_indices.append(idx)


func _compute_weights(verts: PackedInt32Array, pivot: Vector3) -> PackedFloat32Array:
	var max_d := 0.0001
	for idx in verts:
		max_d = maxf(max_d, _rest_verts[idx].distance_to(pivot))
	var w := PackedFloat32Array()
	w.resize(verts.size())
	for k in verts.size():
		w[k] = clampf(_rest_verts[verts[k]].distance_to(pivot) / max_d, 0.0, 1.0)
	return w
