class_name WinchController
extends Node3D
## WinchController lets any truck latch a steel winch cable onto forward trees,
## streetlight poles, ice hummocks, or a fallback ice-screw anchor and smoothly
## reel out of deep snowdrifts without destabilizing yaw torque.

var is_attached: bool = false
var is_pulling: bool = false
var anchor_pos: Vector3 = Vector3.ZERO
var current_dist: float = 0.0
var max_range: float = 34.0
var pull_multiplier: float = 1.0
var is_fallback_anchor: bool = false


func set_heavy_upgrade(enabled: bool) -> void:
	max_range = 55.0 if enabled else 34.0
	pull_multiplier = 1.45 if enabled else 1.0

var _cable_mesh: MeshInstance3D = null
var _anchor_beacon: MeshInstance3D = null


func _ready() -> void:
	_build_visuals()


func _build_visuals() -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.045
	cyl.bottom_radius = 0.045
	cyl.height = 1.0
	cyl.radial_segments = 8
	var cable_mat := StandardMaterial3D.new()
	cable_mat.albedo_color = Color(0.55, 0.58, 0.62)
	cable_mat.metallic = 0.75
	cable_mat.roughness = 0.35
	cable_mat.emission_enabled = true
	cable_mat.emission = Color(0.95, 0.65, 0.22)
	cable_mat.emission_energy_multiplier = 0.45
	cyl.material = cable_mat
	_cable_mesh = MeshInstance3D.new()
	_cable_mesh.name = "WinchCable"
	_cable_mesh.mesh = cyl
	_cable_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cable_mesh.visible = false
	add_child(_cable_mesh)

	var sphere := SphereMesh.new()
	sphere.radius = 0.22
	sphere.height = 0.44
	var beacon_mat := StandardMaterial3D.new()
	beacon_mat.albedo_color = Color(1.0, 0.68, 0.20)
	beacon_mat.emission_enabled = true
	beacon_mat.emission = Color(1.0, 0.62, 0.16)
	beacon_mat.emission_energy_multiplier = 2.8
	beacon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sphere.material = beacon_mat
	_anchor_beacon = MeshInstance3D.new()
	_anchor_beacon.name = "WinchAnchorBeacon"
	_anchor_beacon.mesh = sphere
	_anchor_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_anchor_beacon.visible = false
	add_child(_anchor_beacon)


func attach(truck: TruckController, world: WorldBuilder) -> bool:
	if truck == null:
		return false
	var bumper: Vector3 = truck.get_front_bumper_global_position()
	var forward: Vector3 = -truck.global_transform.basis.z
	var flat_fwd := Vector3(forward.x, 0.0, forward.z)
	if flat_fwd.length_squared() < 0.001:
		flat_fwd = Vector3(0.0, 0.0, -1.0)
	flat_fwd = flat_fwd.normalized()

	var road_pt := world.nearest_road_point(bumper) if world != null else bumper
	var truck_road_dist := Vector2(road_pt.x - bumper.x, road_pt.z - bumper.z).length()
	var best_score := INF
	if world != null:
		for cand in world.get_winch_anchors(bumper, max_range):
			var offset := cand - bumper
			var d := offset.length()
			offset.y = 0.0
			if d < 3.5 or d > max_range or offset.normalized().dot(flat_fwd) <= 0.20:
				continue
			var cand_road_d := world.distance_to_nearest_road(cand)
			var score := cand_road_d * 2.5 + d * 0.45
			if cand_road_d < truck_road_dist:
				score -= 5.0
			if score < best_score:
				best_score = score
				anchor_pos = cand

	is_fallback_anchor = best_score == INF
	if is_fallback_anchor:
		var target_xz := bumper + flat_fwd * 18.0
		if world != null and truck_road_dist > 3.5 and truck_road_dist < 160.0:
			var to_road := Vector3(road_pt.x - bumper.x, 0.0, road_pt.z - bumper.z).normalized()
			if to_road.dot(flat_fwd) > 0.05:
				var aim := flat_fwd.lerp(to_road, 0.72).normalized()
				var angle := flat_fwd.signed_angle_to(aim, Vector3.UP)
				var limit := acos(0.22)
				aim = flat_fwd.rotated(Vector3.UP, clampf(angle, -limit, limit))
				target_xz = bumper + aim * minf(18.0, truck_road_dist)
		var y := bumper.y - 0.35
		if world != null:
			if not world.interior.has_point(Vector2(target_xz.x, target_xz.z)):
				is_fallback_anchor = false
				return false
			y = world.sample_height(target_xz.x, target_xz.z) + 0.35
		anchor_pos = Vector3(target_xz.x, y, target_xz.z)

	is_attached = true
	current_dist = bumper.distance_to(anchor_pos)
	truck.winch_active = true
	truck.winch_dist_m = current_dist
	_update_cable_visual(bumper)
	return true


func detach(truck: TruckController = null) -> void:
	is_attached = false
	is_pulling = false
	current_dist = 0.0
	is_fallback_anchor = false
	if _cable_mesh != null:
		_cable_mesh.visible = false
	if _anchor_beacon != null:
		_anchor_beacon.visible = false
	if truck != null:
		truck.winch_active = false
		truck.winch_dist_m = 0.0


func toggle(truck: TruckController, world: WorldBuilder) -> bool:
	if is_attached:
		detach(truck)
		return false
	return attach(truck, world)


func step(truck: TruckController, reeling: bool, _delta: float) -> void:
	is_pulling = false
	if not is_attached or truck == null:
		return
	var bumper: Vector3 = truck.get_front_bumper_global_position()
	var to_anchor: Vector3 = anchor_pos - bumper
	var dist: float = to_anchor.length()
	current_dist = dist
	truck.winch_active = true
	truck.winch_dist_m = dist

	if dist < 2.8 or dist > max_range + 8.0:
		detach(truck)
		return

	_update_cable_visual(bumper)

	# Auto-reel only on explicit V reel or positive forward throttle (never while reversing/braking).
	var forward_reeling := reeling or truck.forward_throttle() > 0.12
	if forward_reeling:
		var dir: Vector3 = to_anchor / maxf(dist, 0.001)
		var pull_dir := dir
		if dir.y > -0.15 and dir.y < 0.03:
			pull_dir = Vector3(dir.x, 0.03, dir.z).normalized()
		var approach_speed: float = truck.linear_velocity.dot(pull_dir)
		var speed_scale := clampf(1.0 - maxf(approach_speed - 5.0, 0.0) / 4.5, 0.0, 1.0)
		var dist_taper := clampf((dist - 2.8) / 4.0, 0.2, 1.0)
		var pull_mag := minf(truck.mass * 14.0 * pull_multiplier, 115000.0) * speed_scale * dist_taper
		if pull_mag > 1.0:
			is_pulling = true
			# 75% central pull + 25% bumper steering component prevents violent yaw spin.
			truck.apply_central_force(pull_dir * (pull_mag * 0.75))
			truck.apply_force(pull_dir * (pull_mag * 0.25), bumper - truck.global_position)


func _update_cable_visual(bumper: Vector3) -> void:
	if _cable_mesh == null or _anchor_beacon == null:
		return
	var delta_vec := anchor_pos - bumper
	var dist := delta_vec.length()
	if dist < 0.05:
		_cable_mesh.visible = false
		return
	_cable_mesh.visible = true
	_anchor_beacon.visible = true
	_anchor_beacon.global_position = anchor_pos

	var dir := delta_vec / dist
	var up := Vector3.UP
	if absf(dir.dot(up)) > 0.98:
		up = Vector3.FORWARD
	var right := up.cross(dir).normalized()
	var ortho_up := dir.cross(right).normalized()
	# CylinderMesh axis is +Y; align local +Y with dir and scale local Y by dist.
	var basis := Basis(right, dir, ortho_up)
	_cable_mesh.global_transform = Transform3D(basis.scaled_local(Vector3(1.0, dist, 1.0)), (bumper + anchor_pos) * 0.5)
