class_name WheelEffects
extends Node3D
## World-space spray and a fixed-size history of paired rear tire prints.

const UiArt := preload("res://scripts/ui_art.gd")
const WINTER_SURFACES := ["SNOW", "SNOWDRIFT", "OPEN_ICE", "THIN_ICE", "FOREST_TRAIL"]
const TRACK_CAPACITY := 480
const TRACK_STEP := 0.85

var truck: TruckController = null
var world: WorldBuilder = null

var _sprays: Array[GPUParticles3D] = []
var _exhaust: GPUParticles3D = null
var _smoke: Array[GPUParticles3D] = []
var _burning := false
var _tracks := MultiMesh.new()
var _stamped: int = 0
var _last_axle := Vector3.INF
var _last_yaw: float = 0.0


func _ready() -> void:
	_build_tracks()
	_build_sprays()
	_build_exhaust()
	_build_smoke()


func clear_tracks() -> void:
	_stamped = 0
	_last_axle = Vector3.INF
	if _tracks.instance_count > 0:
		_tracks.visible_instance_count = 0


func stamped_track_count() -> int:
	return _stamped


func _physics_process(delta: float) -> void:
	_update_exhaust(delta)
	var left: TruckController.Wheel = null
	var right: TruckController.Wheel = null
	var burning := is_instance_valid(truck) and truck.is_burning_out
	var sliding := is_instance_valid(truck) and (truck.is_drifting or truck.is_handbraking or burning)
	var on_winter := is_instance_valid(truck) and truck.surface in WINTER_SURFACES
	if is_instance_valid(truck) and is_instance_valid(world) and (on_winter or sliding):
		# Use the live suspension rays, including after a vehicle swap or a jump.
		for wheel in truck._wheels:
			if wheel.node.name == &"Wheel_RL":
				left = wheel
			elif wheel.node.name == &"Wheel_RR":
				right = wheel
	if left == null or right == null or not left.ray.is_colliding() or not right.ray.is_colliding():
		_last_axle = Vector3.INF
		for spray in _sprays + _smoke:
			spray.emitting = false
		_burning = false
		return

	var a := left.ray.get_collision_point()
	var b := right.ray.get_collision_point()
	var yaw := truck.global_rotation.y
	var heading := Basis(Vector3.UP, yaw)
	var intensity := clampf((truck.speed_kmh - 8.0) / 55.0, 0.0, 1.0)
	if truck.surface == "SNOWDRIFT":
		intensity = clampf(intensity + 0.35, 0.0, 1.0)
	if sliding:
		intensity = clampf(maxf(intensity, 0.48) + truck.drift_intensity * 0.65, 0.0, 1.0)
	for i in _sprays.size():
		var spray := _sprays[i]
		var contact := a if i == 0 else b
		spray.global_transform = Transform3D(heading, contact + heading * Vector3(0, 0.12, 0.25))
		spray.amount_ratio = lerpf(spray.amount_ratio, intensity, 1.0 - exp(-delta * 9.0))
		spray.emitting = (on_winter and (truck.speed_kmh > 8.0 or burning)) or (sliding and truck.speed_kmh > 14.0)
		_smoke[i].global_transform = spray.global_transform
		_smoke[i].emitting = burning
	if burning and not _burning:
		_stamp(Vector3(a.x, 0.0, a.z), heading)
		_stamp(Vector3(b.x, 0.0, b.z), heading)
	_burning = burning

	var axle := (a + b) * 0.5
	axle.y = 0.0
	if not _last_axle.is_finite() or _last_axle.distance_to(axle) > 6.0:
		# Never draw a connecting line across a teleport or a stretch of asphalt.
		_last_axle = axle
		_last_yaw = yaw
		return
	var distance := _last_axle.distance_to(axle)
	var half_width := absf((b - a).dot(heading.x)) * 0.5
	var flat_vel := Vector3(truck.linear_velocity.x, 0.0, truck.linear_velocity.z)
	var travel_yaw := atan2(-flat_vel.x, -flat_vel.z) if (sliding and flat_vel.length() > 3.5) else yaw
	# Retain the fraction of a step left over, even on a slow physics frame.
	while distance >= TRACK_STEP:
		_last_axle = _last_axle.lerp(axle, TRACK_STEP / distance)
		_last_yaw = lerp_angle(_last_yaw, travel_yaw, TRACK_STEP / distance)
		var rotation_basis := Basis(Vector3.UP, _last_yaw)
		var axle_side := heading.x * half_width
		_stamp(_last_axle - axle_side, rotation_basis)
		_stamp(_last_axle + axle_side, rotation_basis)
		distance -= TRACK_STEP


func _stamp(pos: Vector3, heading: Basis) -> void:
	pos.y = world.sample_height(pos.x, pos.z) + 0.04
	_tracks.set_instance_transform(_stamped % TRACK_CAPACITY, Transform3D(heading, pos))
	_stamped += 1
	_tracks.visible_instance_count = mini(_stamped, TRACK_CAPACITY)


func _build_tracks() -> void:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tread := UiArt.load_texture("res://assets/textures/tire_tread.png")
	if tread != null:
		mat.albedo_texture = tread
		mat.albedo_color = Color(1.0, 1.0, 1.0, 0.82)
	else:
		mat.albedo_color = Color(0.10, 0.17, 0.23, 0.54)
	mat.roughness = 0.96
	# Forest trail ribbons sit 5 cm above the terrain. Lift only the drawn face.
	mat.grow = true
	mat.grow_amount = 0.02
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.46, 0.96)
	plane.material = mat
	_tracks.transform_format = MultiMesh.TRANSFORM_3D
	_tracks.mesh = plane
	_tracks.instance_count = TRACK_CAPACITY
	_tracks.visible_instance_count = 0
	var instance := MultiMeshInstance3D.new()
	instance.name = "TireTracks"
	instance.top_level = true
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	instance.multimesh = _tracks
	add_child(instance)


func _build_sprays() -> void:
	for side: String in ["Left", "Right"]:
		var spray := preload("res://scenes/spray.tscn").instantiate() as GPUParticles3D
		spray.name = "SnowSpray" + side
		add_child(spray)
		_sprays.append(spray)


func _build_exhaust() -> void:
	_exhaust = preload("res://scenes/exhaust.tscn").instantiate() as GPUParticles3D
	add_child(_exhaust)


func _build_smoke() -> void:
	for i in 2:
		var smoke := preload("res://scenes/smoke.tscn").instantiate() as GPUParticles3D
		smoke.name = "TyreSmoke%d" % i
		add_child(smoke)
		_smoke.append(smoke)


func _update_exhaust(delta: float) -> void:
	if _exhaust == null:
		return
	if not is_instance_valid(truck) or truck.is_electric:
		_exhaust.emitting = false
		return
	var heading := Basis(Vector3.UP, truck.global_rotation.y)
	var pipe_pos := truck.global_position + heading * Vector3(-0.82, 0.56, 1.95)
	_exhaust.global_transform = Transform3D(heading, pipe_pos)
	var load_ratio := clampf(0.26 + truck.throttle_load * 0.74, 0.26, 1.0)
	_exhaust.amount_ratio = lerpf(_exhaust.amount_ratio, load_ratio, 1.0 - exp(-delta * 6.0))
	_exhaust.emitting = true
