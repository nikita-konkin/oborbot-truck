class_name TrailerController
extends RigidBody3D
## Couples a semi-trailer to a tractor and simulates its six wheels.

const BankRide := preload("res://scripts/bank_ride.gd")
const PLOUGHED := 0.5
const WORLD_LAYER := 1
const VehicleLights := preload("res://scripts/vehicle_lights.gd")
const VehicleLabels := preload("res://scripts/vehicle_labels.gd")
const TRANSPORT := "res://assets/models/transport/%s.glb"
const BODIES := {
	"curtain": [6200, Vector3(2.35, 2.40, 9.6), Vector3(0, 2.55, 0.2)],
	"flatbed": [5800, Vector3(2.58, 2.84, 13.62), Vector3(0, 2.64, -0.02)],
	"lowboy": [8900, Vector3(2.76, 2.97, 13.62), Vector3(0, 2.29, 0.05)],
	"reefer": [7900, Vector3(2.59, 2.86, 13.96), Vector3(0, 2.65, -0.11)],
	"container": [6800, Vector3(2.52, 2.86, 12.56), Vector3(0, 2.65, 0.14)],
	"tanker": [7100, Vector3(2.51, 2.84, 12.8), Vector3(0, 2.64, 0.1)],
	"logs": [6500, Vector3(2.54, 2.66, 13.16), Vector3(0, 2.55, 0.04)],
}


## Tracks suspension and rotation at one axle end.
class Wheel:
	var node: MeshInstance3D = null
	var ray: RayCast3D = null
	var rest_pos: Vector3 = Vector3.ZERO
	var radius: float = 0.50
	var spin: float = 0.0
	var compression: float = 0.0
	var prev_compression: float = 0.0
	var visual_offset: float = 0.0
	var was_grounded: bool = true


var kind := "curtain"
var is_coupled: bool = false
var coupled_tractor: TruckController = null

var suspension_travel: float = 0.20
var suspension_sag: float = 0.10
var max_visual_droop: float = 0.022
var suspension_stiffness: float = 55000.0
var suspension_damping: float = 7500.0

var _visual: Node3D = null
var _wheels: Array[Wheel] = []
var _kingpin: Node3D = null
var _joint: Generic6DOFJoint3D = null
var _chassis_collider: CollisionShape3D = null
var _lamps: VehicleLights
var _banks: BankRide


func _ready() -> void:
	collision_layer = 2
	collision_mask = WORLD_LAYER | MovingHull.LAYER
	linear_damp = 0.35
	angular_damp = 2.4
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.65, 0.3)
	_chassis_collider = CollisionShape3D.new()
	_chassis_collider.name = "TrailerChassisCollider"
	add_child(_chassis_collider)
	_build()


func fit(model: String) -> void:
	if model == kind:
		return
	var tractor := coupled_tractor
	var pin := get_kingpin_global_position()
	uncouple()
	for wheel in _wheels:
		wheel.ray.free()
	_visual.free()
	kind = model
	_build()
	if tractor:
		couple_to(tractor)
	else:
		global_position += pin - get_kingpin_global_position()


func _build() -> void:
	var body: Array = BODIES[kind]
	mass = body[0]
	var wheel_scale := 1.0 / 6.0
	suspension_stiffness = (mass * 9.81 * wheel_scale) / maxf(suspension_sag, 0.05)
	suspension_damping = sqrt(suspension_stiffness * mass * wheel_scale) * 1.15
	var box := BoxShape3D.new()
	box.size = body[1]
	_chassis_collider.shape = box
	_chassis_collider.position = body[2]
	var model := "trailer_" + kind
	var path := "res://assets/models/vehicles/trailer_curtain.glb" if kind == "curtain" else TRANSPORT % model
	_visual = load(path).instantiate()
	_visual.name = "Visual"
	add_child(_visual)
	VehicleLabels.apply_trailer(_visual, kind)
	if kind != "curtain":
		TransportModel.finish(_visual, 0, false)
	if model in Transport.LOADS:
		var loadout: Array = Transport.LOADS[model]
		var cargo: Node3D = load(TRANSPORT % loadout[0]).instantiate()
		TransportModel.finish(cargo, 6, false)
		cargo.position = loadout[1]
		_visual.add_child(cargo)
	if kind != "curtain":
		for part: MeshInstance3D in _visual.find_children("*", "MeshInstance3D", true, false):
			part.visibility_range_end = 0
	_discover_nodes()
	_banks = BankRide.new(_wheels.size())
	_lamps = VehicleLights.new(_visual, path)
	_lamps.add_tail_spots(_visual)


func _discover_nodes() -> void:
	_wheels.clear()
	_kingpin = null
	for child in _visual.get_children():
		if child is MeshInstance3D and child.name.begins_with("Wheel_"):
			var wheel := Wheel.new()
			wheel.node = child
			wheel.rest_pos = child.position
			wheel.radius = _radius_from_aabb(child.mesh.get_aabb(), 0.50)
			var ray := RayCast3D.new()
			ray.position = wheel.rest_pos + Vector3(0.0, suspension_sag, 0.0)
			ray.target_position = Vector3(0.0, -(wheel.radius + suspension_travel), 0.0)
			ray.collision_mask = WORLD_LAYER
			ray.collide_with_areas = false
			ray.collide_with_bodies = true
			add_child(ray)
			wheel.ray = ray
			wheel.compression = suspension_sag
			wheel.prev_compression = suspension_sag
			wheel.visual_offset = 0.0
			wheel.was_grounded = true
			_wheels.append(wheel)
		elif child.name == "Kingpin":
			_kingpin = child
	if _kingpin == null:
		_kingpin = _find_named(_visual, "Kingpin")


func _radius_from_aabb(aabb: AABB, fallback: float) -> float:
	var radius := -aabb.position.y
	if radius > 0.02 and radius < 2.0:
		return radius
	return fallback


func _find_named(root: Node, target: String) -> Node3D:
	if root.name == target:
		return root as Node3D
	for child in root.get_children():
		var found := _find_named(child, target)
		if found != null:
			return found
	return null


func _physics_process(delta: float) -> void:
	if _wheels.is_empty():
		return
	var on := is_coupled and coupled_tractor.headlights_on
	var braking := is_coupled and coupled_tractor.is_braking()
	_lamps.set_state(on, braking)
	_apply_suspension(delta)
	_apply_lateral_grip()
	_apply_anti_roll()
	_apply_drag()
	_update_wheel_visuals(delta)
	_safety_check()


func _apply_suspension(delta: float) -> void:
	var world := coupled_tractor.world if is_coupled else null
	_banks.clear()
	for index in _wheels.size():
		var wheel := _wheels[index]
		var ray: RayCast3D = wheel.ray
		ray.target_position.y = -(wheel.radius + suspension_travel + _banks.lift(index))
		ray.force_raycast_update()
		if ray.is_colliding():
			var hit: Vector3 = ray.get_collision_point()
			var ray_origin_world: Vector3 = to_global(ray.position)
			var hit_dist: float = ray_origin_world.distance_to(hit) - _banks.climb(self, index, hit, world, delta)
			var rest_len: float = wheel.radius + suspension_travel
			var compression: float = clampf(rest_len - hit_dist, 0.0, suspension_travel)
			var comp_vel: float = clampf((compression - wheel.compression) / maxf(delta, 0.005), -3.5, 3.5)
			wheel.prev_compression = wheel.compression
			wheel.compression = compression
			wheel.was_grounded = true
			var spring: float = suspension_stiffness * compression
			var damping: float = suspension_damping * comp_vel
			var max_wheel_force: float = mass * 9.81 * 1.15
			var force: float = clampf(spring + damping, 0.0, max_wheel_force)
			var normal: Vector3 = ray.get_collision_normal()
			if normal.length_squared() < 0.01 or normal.y < 0.1:
				normal = Vector3.UP
			apply_force(normal * force, hit - global_position)
		else:
			wheel.prev_compression = wheel.compression
			wheel.compression = move_toward(wheel.compression, suspension_sag - max_visual_droop, 0.55 * delta)
			wheel.was_grounded = false
	_banks.drag(self, PLOUGHED)


func _apply_lateral_grip() -> void:
	var count: float = maxf(1.0, float(_wheels.size()))
	var grip: float = 6.5
	var com_world: Vector3 = to_global(center_of_mass)
	var per_wheel_cap: float = mass * 1.8 * (6.0 / count)
	for wheel in _wheels:
		if not wheel.ray.is_colliding():
			continue
		var contact: Vector3 = wheel.ray.get_collision_point()
		var force_world := Vector3(contact.x, com_world.y - 0.10, contact.z)
		var offset := force_world - global_position
		var velocity_at_contact := linear_velocity + angular_velocity.cross(offset)
		var forward: Vector3 = -global_transform.basis.z
		var right := Vector3.UP.cross(forward).normalized()
		var lateral_vel: float = velocity_at_contact.dot(right)
		var lateral_force := clampf(-lateral_vel * grip * (mass / count) * 0.55, -per_wheel_cap, per_wheel_cap)
		apply_force(right * lateral_force, offset)


func _apply_anti_roll() -> void:
	var forward: Vector3 = -global_transform.basis.z
	var right_axis: Vector3 = global_transform.basis.x
	var roll_err: float = clampf(right_axis.y, -0.85, 0.85)
	var roll_vel: float = angular_velocity.dot(forward)
	apply_torque(forward * (roll_err * mass * 22.0 - roll_vel * mass * 5.5))


func _apply_drag() -> void:
	var parking := not is_coupled or (coupled_tractor.is_handbraking and coupled_tractor.axis_lock_linear_x)
	var slow := Vector2(linear_velocity.x, linear_velocity.z).length() < 0.45
	TruckController.set_parking_hold(self, parking and slow and _wheels.any(func(w: Wheel) -> bool: return w.was_grounded))
	if not is_coupled:
		linear_velocity.x *= 0.88
		linear_velocity.z *= 0.88
		angular_velocity *= 0.85
		return
	var speed := linear_velocity.length()
	if speed > 0.4:
		apply_central_force(-linear_velocity.normalized() * mass * 0.35)


func _update_wheel_visuals(delta: float) -> void:
	var forward_speed: float = linear_velocity.dot(-global_transform.basis.z)
	# Grounded wheels follow the actual spring stroke. A delayed or shorter
	# animation sinks into the mesh on bumps and leaves a gap under loaded axles.
	for wheel in _wheels:
		if wheel.was_grounded:
			wheel.visual_offset = wheel.compression - suspension_sag
		else:
			wheel.visual_offset = lerpf(wheel.visual_offset, -max_visual_droop, 1.0 - exp(-delta * 9.0))
		wheel.node.position = wheel.rest_pos + Vector3.UP * wheel.visual_offset
		wheel.spin -= (forward_speed / wheel.radius) * delta
		wheel.node.basis = Basis(Vector3.RIGHT, wheel.spin)


func reset_suspension_history() -> void:
	TruckController.set_parking_hold(self, false)
	_banks = BankRide.new(_wheels.size())
	for wheel in _wheels:
		wheel.compression = suspension_sag
		wheel.prev_compression = suspension_sag
		wheel.visual_offset = 0.0
		wheel.was_grounded = true


func set_active(enabled: bool) -> void:
	if not enabled:
		uncouple()
	visible = enabled
	freeze = not enabled
	set_physics_process(enabled)
	collision_layer = 2 if enabled else 0
	collision_mask = WORLD_LAYER | MovingHull.LAYER if enabled else 0
	for wheel in _wheels:
		if wheel.ray != null and is_instance_valid(wheel.ray):
			wheel.ray.enabled = enabled
	if enabled:
		reset_suspension_history()


func _safety_check() -> void:
	var p := global_position
	if not is_finite(p.x) or not is_finite(p.y) or not is_finite(p.z) or p.y < -200.0:
		if is_coupled and coupled_tractor != null:
			teleport_with_tractor(coupled_tractor)


func _kingpin_local_position() -> Vector3:
	if _kingpin != null:
		return _kingpin.position
	return Vector3(0.0, 1.15, -4.15)


func couple_to(tractor: TruckController) -> bool:
	if tractor == null or not tractor.has_fifth_wheel():
		return false
	set_active(true)
	uncouple()
	var fifth_world: Vector3 = tractor.get_fifth_wheel_global_position()
	var tractor_basis: Basis = tractor.global_transform.basis
	var trailer_origin: Vector3 = fifth_world - tractor_basis * _kingpin_local_position()
	var xform := Transform3D(tractor_basis, trailer_origin)
	global_transform = xform
	linear_velocity = tractor.linear_velocity
	angular_velocity = tractor.angular_velocity
	reset_suspension_history()
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, tractor.linear_velocity)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, tractor.angular_velocity)

	var joint := Generic6DOFJoint3D.new()
	joint.name = "FifthWheelJoint"
	var parent_node: Node = get_parent() if get_parent() != null else tractor.get_parent()
	if parent_node == null:
		return false
	parent_node.add_child(joint)
	joint.global_transform = Transform3D(tractor_basis, fifth_world)
	joint.node_a = tractor.get_path()
	joint.node_b = get_path()
	joint.exclude_nodes_from_collision = true

	joint.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	joint.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	joint.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	joint.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	joint.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	joint.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)

	joint.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -deg_to_rad(10.0))
	joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(10.0))
	joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -deg_to_rad(62.0))
	joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(62.0))
	joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, -deg_to_rad(8.0))
	joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, deg_to_rad(8.0))

	_joint = joint
	is_coupled = true
	coupled_tractor = tractor
	tractor.trailer_coupled = true
	return true


func uncouple() -> void:
	if _joint != null and is_instance_valid(_joint):
		if _joint.get_parent() != null:
			_joint.get_parent().remove_child(_joint)
		_joint.queue_free()
	_joint = null
	if coupled_tractor != null and is_instance_valid(coupled_tractor):
		coupled_tractor.trailer_coupled = false
	is_coupled = false
	coupled_tractor = null


func has_active_joint() -> bool:
	return _joint != null and is_instance_valid(_joint) and _joint.get_parent() != null


func measure_wheel_ground_gap() -> float:
	var worst_gap := -1.0
	for wheel in _wheels:
		if wheel.ray == null or not wheel.ray.enabled:
			continue
		wheel.ray.force_raycast_update()
		if not wheel.ray.is_colliding():
			continue
		var hit_y: float = wheel.ray.get_collision_point().y
		var visual_center_y: float = to_global(wheel.node.position).y
		var bottom_y: float = visual_center_y - wheel.radius
		worst_gap = maxf(worst_gap, absf(bottom_y - hit_y))
	return worst_gap


func teleport_with_tractor(tractor: TruckController) -> void:
	if tractor == null or not tractor.has_fifth_wheel():
		return
	var was_coupled := is_coupled
	uncouple()
	if was_coupled:
		couple_to(tractor)


func wheel_count() -> int:
	return _wheels.size()


func has_kingpin() -> bool:
	return _kingpin != null


func get_kingpin_global_position() -> Vector3:
	if _kingpin != null:
		return _kingpin.global_position
	return to_global(_kingpin_local_position())
