class_name TruckController
extends RigidBody3D
## TruckController is a RigidBody3D with a custom per-wheel RayCast3D
## spring-damper suspension and an arcade-leaning tire model. It live-swaps
## vehicles, discovers their wheel / steering / Oborbot nodes, and
## drives both the first-person cab and third-person chase cameras.

signal vehicle_changed(index: int)
signal vehicle_locked_attempted(index: int)
signal reset_requested
signal horn_honked()
signal gear_shifted(new_gear: String)
signal cab_switch_toggled(kind: String)

const BankRide := preload("res://scripts/bank_ride.gd")
const WORLD_LAYER := 1
const VehicleLights := preload("res://scripts/vehicle_lights.gd")
const UiArt := preload("res://scripts/ui_art.gd")
const CabInstruments := preload("res://scripts/cab_instruments.gd")
const CabProps := preload("res://scripts/cab_props.gd")
const VehicleLabels := preload("res://scripts/vehicle_labels.gd")
const TEST_SPEED_MULT := 1.0
const HANDBRAKE_TAP_S := 0.3
const BURNOUT_MAX_SPEED_MPS := 2.5
const BURNOUT_SPIN_RAD_S := 32.0
const MAX_SPEED_MPS := 36.0
const GEAR_FRACTIONS := [0.20, 0.42, 0.65, 0.86, 1.0]
const GEAR_TORQUE := [1.45, 1.18, 0.98, 0.84, 0.72]
const SHIFT_DURATION := 0.55
const CRASH_JOLT := 9.0
const CRASH_SPEED_MPS := 2.5
const HORN_DURATION := 0.42
const LOW_GEAR_MAX_SPEED_MPS := 10.0
const MAP_EDGE_FALL_M := 4.0
const CAM_REST_PITCH := 0.26
const CAM_RECENTER_RATE := 6.0

const Fleet := preload("res://scripts/fleet.gd")
const VEHICLES: Array = [
	{"name": "ЗИЛ-130 «Драндулет»", "drive": "4×2", "path": "res://assets/models/drandulet_with_crew.glb", "mass": 4200.0, "radius": 0.51, "max_kmh": 90.0, "electric": false, "all_wheel": false},
	{"name": "Электротрицикл «Рейс-Э»", "drive": "3×2", "path": "res://assets/models/vehicles/rutrike_reys.glb", "mass": 750.0, "radius": 0.29, "max_kmh": 45.0, "electric": true, "all_wheel": false},
	{"name": "ГАЗон NEXT", "drive": "4×2", "path": "res://assets/models/vehicles/gazon_next.glb", "mass": 4800.0, "radius": 0.45, "max_kmh": 110.0, "electric": false, "all_wheel": false},
	{"name": "Урал-4320", "drive": "6×6", "path": "res://assets/models/vehicles/ural_4320.glb", "mass": 7800.0, "radius": 0.56, "max_kmh": 85.0, "electric": false, "all_wheel": true},
	{"name": "КАМАЗ-54901 К5", "drive": "4×2", "path": "res://assets/models/vehicles/kamaz_54901.glb", "mass": 7200.0, "radius": 0.52, "max_kmh": 115.0, "electric": false, "all_wheel": false},
	{"name": "УАЗ-452 «Буханка»", "drive": "4×4", "path": "res://assets/models/vehicles/uaz_452.glb", "mass": 2450.0, "radius": 0.389, "max_kmh": 100.0, "electric": false, "all_wheel": true},
	{"name": "Электрофургон «Е-Транзит»", "drive": "4×2", "path": "res://assets/models/vehicles/ford_etransit_ev.glb", "mass": 3100.0, "radius": 0.36, "max_kmh": 120.0, "electric": true, "all_wheel": false},
] + Fleet.MODELS

const DEEP_SNOW_M := 1.0
const SINK_M := 0.4
const FRONT_WHEEL_NAMES := ["Wheel_FL", "Wheel_FR", "Wheel_F"]
const TuningVisuals := preload("res://scripts/tuning_visuals.gd")
# Per-vehicle roll softness scaled by true principal roll inertia (heavier/taller trucks roll more; light Rutrike & low-CG EV stay flatter).
const VEHICLE_ROLL_SOFTNESS := [1.05, 0.35, 1.12, 1.18, 1.22, 0.92, 0.65]


class Wheel:
	var node: MeshInstance3D = null
	var ray: RayCast3D = null
	var rest_pos: Vector3 = Vector3.ZERO
	var factory_pos: Vector3 = Vector3.ZERO
	var radius: float = 0.5
	var front: bool = false
	var driven: bool = false
	var spin: float = 0.0
	var compression: float = 0.0
	var prev_compression: float = 0.0
	var visual_offset: float = 0.0
	var was_grounded: bool = true


var economy: EconomyState = null
var world: WorldBuilder = null
var oborbot: OborbotController = null

var current_vehicle_index: int = 0
var vehicle_name: String = ""
var drive_label: String = ""
var max_speed_kmh: float = 90.0
var is_electric: bool = false
var is_all_wheel: bool = false
var controls_enabled: bool = true

var speed_kmh: float = 0.0
var throttle_load: float = 0.0
var last_jolt: float = 0.0
var surface: String = "SNOWDRIFT"
var snow_depth_m: float = 0.0
var _sink := 0.0
var _banks: BankRide
var low_gear: bool = false
var current_gear_idx: int = 1
var rpm_norm: float = 0.2
var has_dflash_turbo: bool = false
var turbo_active: bool = false
var turbo_heat_pct: float = 0.0
var _turbo_overheated := false
var _shift_dip_ttl := 0.0
var _shift_anim_ttl := 0.0
var _horn_anim_ttl := 0.0
var headlights_on: bool = true
var camera_mode: int = 0
var trailer_coupled: bool = false
var winch_active: bool = false
var winch_dist_m: float = 0.0
var drift_angle_deg: float = 0.0
var is_drifting: bool = false
var drift_intensity: float = 0.0
var is_handbraking: bool = false
var body_roll_deg: float = 0.0
var has_wheel_contact: bool = true
var body_pitch_deg: float = 0.0
var cargo_load_ratio: float = 0.0
var _base_mass: float = 4200.0
var _base_com: Vector3 = Vector3(0.0, 0.44, 0.0)
var _inertia_pitch: float = 10000.0
var _inertia_yaw: float = 11000.0
var _inertia_roll: float = 2000.0
var _base_engine_force: float = 24000.0
var _base_brake_force: float = 32000.0
var _base_suspension_stiffness: float = 60000.0
var _base_suspension_damping: float = 8000.0
var _base_max_speed_kmh: float = 90.0
const Parts := preload("res://scripts/parts.gd")
const Wheelie := preload("res://scripts/wheelie.gd")
var _wheelie := Wheelie.new()

var max_steer: float = 0.46
var engine_force: float = 24000.0
var brake_force: float = 32000.0
var suspension_stiffness: float = 60000.0
var suspension_damping: float = 8000.0
var suspension_travel: float = 0.24
var suspension_sag: float = 0.12
var max_visual_droop: float = 0.055
var ride_height := 0.0
var _prev_vertical_vel: float = 0.0
var _prev_flat_vel := Vector2.ZERO

var _chassis_collider: CollisionShape3D = null
var vehicle_select_guard: Callable = Callable()
var grip_modifier: float = 1.0
var pull_modifier: float = 1.0
var has_studded_tires: bool = false
var has_tire_chains: bool = false
var _tire_grip := 1.0
var _tire_bite := 1.0
var has_roof_lightbar: bool = false
var _lightbar_spot: SpotLight3D = null

var _input_throttle: float = 0.0
var _input_steer: float = 0.0
var _input_handbrake: bool = false
var _lever := false
var is_burning_out := false
var _pulled := 0
var _smooth_steer: float = 0.0
var _smooth_lat_g: float = 0.0
var _weight_shift: float = 0.0
var _drift_hold_ttl: float = 0.0
var _test_override: bool = false

var _visual: Node3D = null
var _wheels: Array[Wheel] = []
var _steering_node: Node3D = null
var _steering_rest_basis: Basis = Basis()
var _steering_is_handlebar: bool = false
var _michael: Node3D = null
var _driver_skeleton: Skeleton3D
var _bone_rest_rots: Dictionary[int, Quaternion] = {}
var _bone_axes: Dictionary[int, Quaternion] = {}
var _ik_ready: bool = false
var _sk_to_visual: Transform3D = Transform3D.IDENTITY
var _grip_l_wheel := Transform3D.IDENTITY
var _grip_r_wheel := Transform3D.IDENTITY
var _eye_local := Vector3(-0.48, 2.05, -0.86)
var _b_chest := -1
var _b_neck := -1
var _b_head := -1
var _b_uarm_l := -1
var _b_farm_l := -1
var _b_hand_l := -1
var _b_uarm_r := -1
var _b_farm_r := -1
var _b_hand_r := -1
var _oborbot_pad: Node3D = null
var _fifth_wheel: Node3D = null
var _front_bumper_local: Vector3 = Vector3(0.0, 0.85, -3.0)
var _instruments: CabInstruments
var _camera: Camera3D = null
var _cam_yaw: float = 0.0
var _cam_pitch: float = CAM_REST_PITCH
var _cam_dist: float = 8.5
var _cam_rotating := false
var _cam_recenter := false
var _view := CabView.new()
var _column := SteeringColumn.new()
var _headlights: Array[SpotLight3D] = []
var _tail_lights: Array[SpotLight3D] = []
var _lamps: VehicleLights


func _ready() -> void:
	collision_layer = 2
	collision_mask = WORLD_LAYER | MovingHull.LAYER
	contact_monitor = true
	max_contacts_reported = 8
	linear_damp = 0.16
	angular_damp = 1.05
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.42, 0.0)
	_chassis_collider = CollisionShape3D.new()
	_chassis_collider.name = "ChassisCollider"
	var box := BoxShape3D.new()
	box.size = Vector3(2.1, 1.3, 5.4)
	_chassis_collider.shape = box
	_chassis_collider.position = Vector3(0.0, 1.35, 0.0)
	add_child(_chassis_collider)
	_camera = Camera3D.new()
	_camera.name = "Camera"
	_camera.current = true
	_camera.fov = 70.0
	_camera.far = 16000.0
	add_child(_camera)
	setup_vehicle(0)


func setup_vehicle(index: int) -> void:
	set_parking_hold(self, false)
	_lever = false
	is_burning_out = false
	current_vehicle_index = index
	current_gear_idx = 1
	rpm_norm = 0.2
	turbo_active = false
	turbo_heat_pct = 0.0
	_turbo_overheated = false
	_shift_dip_ttl = 0.0
	_shift_anim_ttl = 0.0
	_horn_anim_ttl = 0.0
	_driver_skeleton = null
	_bone_rest_rots.clear()
	_bone_axes.clear()
	var spec: Dictionary = VEHICLES[index]
	vehicle_name = String(spec.name)
	drive_label = String(spec.drive)
	max_speed_kmh = float(spec.get("max_kmh", 90.0))
	is_electric = bool(spec.electric)
	is_all_wheel = bool(spec.all_wheel)
	mass = float(spec.mass)
	# Realistic per-vehicle acceleration tuned to real top speeds (1.0x, no test boost).
	var accel_base := 5.8 if is_electric else (4.6 if mass >= 6400.0 else 5.2)
	engine_force = mass * accel_base * TEST_SPEED_MULT
	brake_force = mass * 12.5
	max_steer = 0.34 if index == 1 else 0.46
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0.0, 0.32 if index == 1 else 0.42, 0.0)
	var box_size := Vector3(2.05, 1.25, 5.2)
	if _chassis_collider != null:
		var box := BoxShape3D.new()
		if index == 1:
			box_size = Vector3(1.20, 1.23, 3.12)
			_chassis_collider.position = Vector3(0.0, 0.84, 0.08)
		elif index == 2:
			box_size = Vector3(2.30, 2.40, 6.30)
			_chassis_collider.position = Vector3(0.0, 1.89, -0.15)
		elif index == 4:
			box_size = Vector3(2.46, 0.80, 6.11)
			_chassis_collider.position = Vector3(0.0, 0.94, -0.07)
		elif index == 3:
			box_size = Vector3(2.43, 1.75, 7.19)
			_chassis_collider.position = Vector3(0.0, 1.66, 0.01)
		elif index == 5:
			box_size = Vector3(1.90, 1.52, 4.26)
			_chassis_collider.position = Vector3(0.0, 1.25, 0.0)
		elif spec.has("size"):
			box_size = spec["size"]
			_chassis_collider.position = Vector3(0, spec.height, 0)
		elif index == 6:
			box_size = Vector3(2.0, 2.18, 5.87)
			_chassis_collider.position = Vector3(0.0, 1.60, 0.0)
		else:
			box_size = Vector3(2.05, 1.25, 5.2)
			_chassis_collider.position = Vector3(0.0, 1.25, 0.0)
		box.size = box_size
		_chassis_collider.shape = box
		var cab := get_node_or_null("TractorCab") as CollisionShape3D
		var tractor := index == 4 or spec.has("cab")
		if tractor and cab == null:
			cab = CollisionShape3D.new()
			cab.name = "TractorCab"
			add_child(cab)
		if tractor:
			var upper := BoxShape3D.new()
			upper.size = spec.get("cab", Vector3(2.40, 2.48, 2.65))
			cab.shape = upper
			cab.position = spec.get("center", Vector3(0, 2.58, -1.74))
		if cab != null:
			cab.disabled = not tractor
	_update_principal_inertia(box_size)

	var saved_oborbot_state: Dictionary = {}
	if oborbot != null and is_instance_valid(oborbot):
		saved_oborbot_state = oborbot.export_state()

	if _visual != null:
		_visual.queue_free()
	for old_wheel in _wheels:
		if old_wheel.ray != null and is_instance_valid(old_wheel.ray):
			old_wheel.ray.queue_free()
	_visual = null
	_instruments = null
	_wheels.clear()
	_headlights.clear()
	_tail_lights.clear()
	_steering_node = null
	_michael = null
	_driver_skeleton = null
	_bone_rest_rots.clear()
	_bone_axes.clear()
	_b_chest = -1
	_b_neck = -1
	_b_head = -1
	_b_uarm_l = -1
	_b_farm_l = -1
	_b_hand_l = -1
	_b_uarm_r = -1
	_b_farm_r = -1
	_b_hand_r = -1
	_oborbot_pad = null
	_fifth_wheel = null
	trailer_coupled = false
	oborbot = null

	var packed: PackedScene = load(String(spec.path))
	if packed == null:
		return
	_visual = packed.instantiate()
	_visual.name = "Visual"
	add_child(_visual)

	_discover_nodes(spec)
	_banks = BankRide.new(_wheels.size())
	var wheel_scale := 1.0 / maxf(1.0, float(_wheels.size()))
	var avg_radius := 0.45
	var avg_z := 0.0
	if not _wheels.is_empty():
		avg_radius = 0.0
		for wheel in _wheels:
			avg_radius += wheel.radius
			avg_z += wheel.rest_pos.z
		avg_radius /= float(_wheels.size())
		avg_z /= float(_wheels.size())
	# Place COM.z at exact wheel centroid so every wheel (including 3-wheel trike & 6x6 Ural) carries equal 1/N static load.
	_base_mass = mass
	_base_com = Vector3(0.0, 0.30 if index == 1 else 0.44, avg_z)
	cargo_load_ratio = 0.0
	center_of_mass = _base_com
	suspension_travel = clampf(avg_radius * 0.44, 0.12, 0.16) if index == 1 else clampf(avg_radius * 0.56, 0.22, 0.30)
	suspension_sag = suspension_travel * 0.5
	max_visual_droop = clampf(avg_radius * 0.06, 0.016, 0.024)
	for wheel in _wheels:
		wheel.ray.position = wheel.rest_pos + Vector3(0.0, suspension_sag, 0.0)
		wheel.ray.target_position = Vector3(0.0, -(wheel.radius + suspension_travel), 0.0)
		wheel.compression = suspension_sag
		wheel.prev_compression = suspension_sag
		wheel.visual_offset = 0.0
	# Exact 50%-sag static equilibrium with balanced truck leaf-spring damping (taut on small turns, plush on bumps & cargo).
	suspension_stiffness = (mass * 9.81 * wheel_scale) / maxf(suspension_sag, 0.04)
	var damp_ratio := 0.80 if index == 1 else 0.68
	suspension_damping = sqrt(suspension_stiffness * mass * wheel_scale) * damp_ratio
	_ensure_oborbot(saved_oborbot_state)
	_attach_cab_decals()
	_instruments = CabInstruments.new(_visual, spec.path, is_electric)
	_instruments.update(self)
	VehicleLabels.apply(_visual, String(spec.path))
	_spawn_lights()
	set_roof_lightbar(has_roof_lightbar)
	_base_engine_force = engine_force
	_base_brake_force = brake_force
	_base_suspension_stiffness = suspension_stiffness
	_base_suspension_damping = suspension_damping
	_base_max_speed_kmh = max_speed_kmh
	has_studded_tires = false
	has_tire_chains = false
	_tire_grip = 1.0
	_tire_bite = 1.0
	ride_height = 0.0
	_wheelie = Wheelie.new()
	vehicle_changed.emit(index)


## Speed in m/s, pull and braking in m/s², and grip on the race surface.
func figures(ice: bool) -> Vector4:
	return Vector4(minf(max_speed_kmh / 3.6, MAX_SPEED_MPS), engine_force * pull_modifier / mass, brake_force / mass, grip_modifier * (_tire_grip if ice else 1.0))


func apply_tuning(installed: Dictionary) -> void:
	var ratios := Parts.ratios(installed, current_vehicle_index)
	engine_force = _base_engine_force * ratios.pull
	brake_force = _base_brake_force * ratios.brakes
	suspension_stiffness = _base_suspension_stiffness * ratios.springs
	suspension_damping = _base_suspension_damping * ratios.springs
	max_speed_kmh = _base_max_speed_kmh * ratios.speed
	has_studded_tires = installed.get("wheels") == 1
	has_tire_chains = installed.get("wheels") == 2
	_tire_grip = ratios.grip
	_tire_bite = ratios.bite
	ride_height = ratios.lift
	_stand(ratios.lift - suspension_sag * (1.0 - 1.0 / ratios.springs))
	TuningVisuals.apply(_visual, current_vehicle_index, installed)
	TuningVisuals.lights(_visual, headlights_on)


func _stand(reach: float) -> void:
	for wheel in _wheels:
		wheel.rest_pos = wheel.factory_pos + Vector3.DOWN * reach
		wheel.ray.position = wheel.rest_pos + Vector3.UP * suspension_sag
		wheel.node.position = wheel.rest_pos + Vector3.UP * wheel.visual_offset


func _update_principal_inertia(box_size: Vector3) -> void:
	# Exact principal moments of inertia for a cuboid chassis so angular response is identical across 750 kg trikes and 7800 kg trucks.
	_inertia_pitch = maxf(mass * (box_size.y * box_size.y + box_size.z * box_size.z) / 12.0, 120.0)
	_inertia_yaw = maxf(mass * (box_size.x * box_size.x + box_size.z * box_size.z) / 12.0, 120.0)
	_inertia_roll = maxf(mass * (box_size.x * box_size.x + box_size.y * box_size.y) / 12.0, 80.0)


func set_cargo_load_kg(weight_kg: float) -> void:
	var added := clampf(maxf(0.0, weight_kg) * 0.35, 0.0, _base_mass * 0.45)
	mass = _base_mass + added
	cargo_load_ratio = clampf(added / maxf(_base_mass * 0.45, 1.0), 0.0, 1.0)
	if _chassis_collider != null and _chassis_collider.shape is BoxShape3D:
		_update_principal_inertia((_chassis_collider.shape as BoxShape3D).size)
	# Heavy bed cargo gently shifts COM rearward & slightly higher so rear leaf springs sag realistically without bottoming out.
	var rear_shift := (0.12 if current_vehicle_index == 1 else 0.26) * cargo_load_ratio
	var lift_shift := (0.06 if current_vehicle_index == 1 else 0.14) * cargo_load_ratio
	center_of_mass = _base_com + Vector3(0.0, lift_shift, rear_shift)


func _discover_nodes(spec: Dictionary) -> void:
	var default_radius: float = float(spec.radius)
	var all_wheel: bool = bool(spec.all_wheel)
	for child in _visual.get_children():
		if child is MeshInstance3D and child.name.begins_with("Wheel_"):
			var wheel := Wheel.new()
			wheel.node = child
			wheel.rest_pos = child.position
			wheel.factory_pos = child.position
			wheel.radius = _radius_from_aabb(child.mesh.get_aabb(), default_radius)
			wheel.front = child.name in FRONT_WHEEL_NAMES
			wheel.driven = all_wheel or not wheel.front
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
		if child.name == "SteeringWheel" or child.name == "Handlebar":
			_steering_node = child
			_steering_rest_basis = child.transform.basis
			_steering_is_handlebar = child.name == "Handlebar"
		if child.name == "Michael":
			_michael = child
		if child.name == "OborbotPad":
			_oborbot_pad = child
		if child.name == "FifthWheel":
			_fifth_wheel = child
	# The short cabs put the original upper rim inside the instrument panel.
	# Set the column reach before computing the driver's grip transforms.
	if String(spec.path).get_file() in ["gaz_53.glb", "chevrolet_coe.glb"]:
		_steering_node.position.z += 0.084
	DriverSeat.prepare()
	if _michael == null and _steering_node != null:
		_michael = DriverSeat.seat(_visual, current_vehicle_index, _steering_node)
	_discover_driver()
	var min_z := -1.5
	if not _wheels.is_empty():
		min_z = 1e9
		for wheel in _wheels:
			min_z = minf(min_z, wheel.rest_pos.z)
	if spec.has("size"):
		_front_bumper_local = Vector3(0.0, spec.radius * 1.5, -spec["size"].z * 0.5 - 0.05)
	elif current_vehicle_index == 1:
		_front_bumper_local = Vector3(0.0, 0.55, min_z - 0.65)
	else:
		_front_bumper_local = Vector3(0.0, 0.85, min_z - 1.35)


func _discover_driver() -> void:
	_ik_ready = false
	for node in _visual.find_children("*", "Skeleton3D", true, false):
		var sk := node as Skeleton3D
		if sk.get_bone_count() < 40 or sk.find_bone("UpperArm.R") < 0:
			continue
		_driver_skeleton = sk
		_b_chest = sk.find_bone("Chest")
		_b_neck = sk.find_bone("Neck")
		_b_head = sk.find_bone("Head")
		_b_uarm_l = sk.find_bone("UpperArm.L")
		_b_farm_l = sk.find_bone("Forearm.L")
		_b_hand_l = sk.find_bone("Hand.L")
		_b_uarm_r = sk.find_bone("UpperArm.R")
		_b_farm_r = sk.find_bone("Forearm.R")
		_b_hand_r = sk.find_bone("Hand.R")
		_sk_to_visual = _transform_relative_to(sk, _visual)
		_eye_local = DriverSeat.eye(sk, _sk_to_visual)
		var cab_basis := _sk_to_visual.basis
		for idx in [_b_chest, _b_head, _b_uarm_l, _b_farm_l, _b_hand_l, _b_uarm_r, _b_farm_r, _b_hand_r]:
			if idx >= 0:
				_bone_rest_rots[idx] = sk.get_bone_pose_rotation(idx)
				var axes := cab_basis * sk.get_bone_global_pose(idx).basis
				_bone_axes[idx] = axes.orthonormalized().get_rotation_quaternion()
		if _steering_node != null and _b_uarm_l >= 0 and _b_farm_l >= 0 and _b_hand_l >= 0 and _b_uarm_r >= 0 and _b_farm_r >= 0 and _b_hand_r >= 0:
			var sw_inv := _steering_node.transform.affine_inverse() * _sk_to_visual
			_grip_l_wheel = (sw_inv * sk.get_bone_global_pose(_b_hand_l)).orthonormalized()
			_grip_r_wheel = (sw_inv * sk.get_bone_global_pose(_b_hand_r)).orthonormalized()
			_ik_ready = true
		break


func _transform_relative_to(node: Node3D, ancestor: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur != ancestor:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf


func has_driver_skeleton() -> bool:
	return is_instance_valid(_driver_skeleton)


func trigger_horn() -> void:
	_horn_anim_ttl = HORN_DURATION
	horn_honked.emit()


func get_driver_anim_state() -> Dictionary:
	return {"has_skeleton": has_driver_skeleton(), "ik_ready": _ik_ready, "steer": _smooth_steer,
		"shift_t": _shift_anim_ttl, "horn_t": _horn_anim_ttl, "gear": gear_label()}


func _pose_driver_bone(idx: int, angles: Vector3) -> void:
	if idx < 0:
		return
	# Convert cab-space motions to the mirrored local axes of each imported bone.
	var axes := _bone_axes[idx]
	var offset := axes.inverse() * Quaternion.from_euler(angles) * axes
	_driver_skeleton.set_bone_pose_rotation(idx, (_bone_rest_rots[idx] * offset).normalized())


func _solve_arm_ik(b_upper: int, b_fore: int, b_hand: int, target_sk: Transform3D, side: float, grasp: float) -> void:
	for bone: int in [b_upper, b_fore, b_hand]:
		_driver_skeleton.set_bone_pose_rotation(bone, _bone_rest_rots[bone])
	DriverSeat.reach(_driver_skeleton, b_upper, b_fore, b_hand, target_sk.origin, DriverSeat.elbow_pole(side))
	DriverSeat.grasp(_driver_skeleton, b_hand, target_sk.basis, grasp)


func _wheel_grip_target_sk(base_grip_wheel: Transform3D, wheel_angle: float, is_left: bool) -> Transform3D:
	var turned := absf(wheel_angle)
	var side := signf(wheel_angle)
	var leads := (wheel_angle < 0.0) == is_left
	var ang := side * minf(turned, 1.38)
	var lift := 0.0
	if leads and turned > 0.8:
		var cycle := clampf((turned - 0.8) / 1.6, 0.0, 1.0)
		ang = side * lerpf(0.8, -0.35, sin(cycle * PI * 0.5))
		lift = 0.048 * sin(cycle * PI)
	var sw_rest := Transform3D(_steering_rest_basis, _steering_node.position)
	var held := Transform3D(Basis(Vector3.UP, ang), Vector3(0.0, lift, 0.0)) * base_grip_wheel
	return _sk_to_visual.affine_inverse() * sw_rest * held


func _animate_driver(delta: float) -> void:
	_shift_anim_ttl = maxf(0.0, _shift_anim_ttl - delta)
	_horn_anim_ttl = maxf(0.0, _horn_anim_ttl - delta)
	if not has_driver_skeleton():
		return
	var horn := sin(PI * _horn_anim_ttl / HORN_DURATION)
	horn *= horn
	var phase := _shift_anim_ttl / SHIFT_DURATION
	var reach := sin(PI * phase)
	reach *= reach * (1.0 - horn)
	var tug := reach * sin(TAU * phase)
	var wheel_angle := _column.angle
	var steer := -wheel_angle / (SteeringColumn.HANDLEBAR_RAD if _steering_is_handlebar else SteeringColumn.TURN_RAD)
	_pose_driver_bone(_b_chest, Vector3(-0.045 * reach - 0.025 * horn, -0.045 * steer, -0.065 * steer))
	_pose_driver_bone(_b_head, Vector3(-0.08 * reach - 0.035 * horn, -0.22 * steer, -0.04 * steer))
	if _ik_ready and _steering_node != null:
		var left_target := _wheel_grip_target_sk(_grip_l_wheel, wheel_angle, true)
		var right_target := _wheel_grip_target_sk(_grip_r_wheel, wheel_angle, false)
		var sw_rest := Transform3D(_steering_rest_basis, _steering_node.position)
		if horn > 0.001:
			# Press directly onto the center horn button of the ZIL steering wheel.
			var horn_target := _sk_to_visual.affine_inverse() * (sw_rest * Vector3(0.0, 0.055, 0.0))
			right_target.origin = right_target.origin.lerp(horn_target, horn)
		elif reach > 0.001:
			# Reach smoothly down-right to the ZIL floor gear-shift lever and throw the gear.
			var shift_visual := _steering_node.position + Vector3(0.42, -0.34, 0.10 + 0.09 * tug)
			var shift_target := _sk_to_visual.affine_inverse() * shift_visual
			right_target.origin = right_target.origin.lerp(shift_target, reach)
		_solve_arm_ik(_b_uarm_l, _b_farm_l, _b_hand_l, left_target, -1.0, 1.0)
		_solve_arm_ik(_b_uarm_r, _b_farm_r, _b_hand_r, right_target, 1.0, (1.0 - horn) * (1.0 - reach))
	else:
		var right := steer * (1.0 - horn) * (1.0 - reach)
		_pose_driver_bone(_b_uarm_l, Vector3(0.23 * steer, 0.0, -0.08 * steer))
		_pose_driver_bone(_b_farm_l, Vector3(0.15 * steer, 0.0, -0.09 * steer))
		_pose_driver_bone(_b_hand_l, Vector3(0.0, -0.08 * steer, -0.32 * steer))
		_pose_driver_bone(_b_uarm_r, Vector3(-0.23 * right - 0.54 * reach - 0.09 * horn,
			0.16 * reach + 0.25 * horn, -0.08 * right))
		_pose_driver_bone(_b_farm_r, Vector3(-0.15 * right - 0.43 * reach + 0.22 * tug - 0.13 * horn,
			0.16 * reach + 0.38 * horn, -0.09 * right))
		_pose_driver_bone(_b_hand_r, Vector3(0.24 * reach - 0.26 * horn, -0.08 * right + 0.16 * tug,
			-0.32 * right + 0.19 * reach + 0.12 * horn))


func _radius_from_aabb(aabb: AABB, fallback: float) -> float:
	var radius := -aabb.position.y
	if radius > 0.02 and radius < 2.0:
		return radius
	return fallback


func _ensure_oborbot(saved_state: Dictionary = {}) -> void:
	var oborbot_node: Node3D = _find_named(_visual, "Oborbot")
	if oborbot_node == null and _oborbot_pad != null:
		var instance: Node3D = CabMate.MODEL.instantiate()
		_oborbot_pad.add_child(instance)
		oborbot_node = _find_named(instance, "Oborbot")
	if oborbot_node != null:
		if _oborbot_pad != null:
			CabMate.place(oborbot_node, _oborbot_pad, _eye_local, current_vehicle_index)
			_view.face(CabMate.bearing(_oborbot_pad, _eye_local))
		oborbot = OborbotController.new()
		oborbot.name = "OborbotController"
		oborbot_node.add_child(oborbot)
		if not saved_state.is_empty():
			oborbot.import_state(saved_state)


func _attach_cab_decals() -> void:
	if _oborbot_pad == null:
		return
	_mount_cab_decal("PassPrigorod2033", Vector3(-0.165, 0.052, 0.042), Vector3(-0.22, -0.18, 0.03), Vector2(0.125, 0.078), UiArt.load_texture(UiArt.PASS_STICKER))
	_mount_cab_decal("DashMemo2033", Vector3(0.0, 0.009, 0.135), Vector3(-1.32, 0.0, -0.04), Vector2(0.102, 0.060), UiArt.load_texture(UiArt.DASH_MEMO))
	CabProps.populate(_oborbot_pad, _steering_is_handlebar)


func _mount_cab_decal(node_name: String, pos: Vector3, rot: Vector3, size_xy: Vector2, tex: Texture2D) -> void:
	if tex == null or _oborbot_pad.get_node_or_null(node_name) != null:
		return
	var quad := QuadMesh.new()
	quad.size = size_xy
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.65
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.20
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_oborbot_pad.add_child(mi)


func _find_named(root: Node, target: String) -> Node3D:
	if root.name == target:
		return root as Node3D
	for child in root.get_children():
		var found := _find_named(child, target)
		if found != null:
			return found
	return null


func _spawn_lights() -> void:
	_lamps = VehicleLights.new(_visual, VEHICLES[current_vehicle_index].path)
	for side: float in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.transform = _lamps.head_transform(side)
		light.light_color = _lamps.color
		light.spot_range = 89.0
		light.spot_angle = 25.0
		light.spot_attenuation = 0.18
		light.spot_angle_attenuation = 1.0
		light.light_specular = 0.18
		light.light_volumetric_fog_energy = 1.85
		light.shadow_enabled = true
		_visual.add_child(light)
		_lamps.add_scatter(light)
		_headlights.append(light)
	_tail_lights = _lamps.add_tail_spots(_visual)
	_update_lights()

	# Keep the dash lamp off the road, even when local shadows are disabled.
	for part in _visual.get_children():
		if part.name not in [&"Cabin", &"Instruments", &"SteeringWheel", &"Handlebar", &"Michael", &"OborbotPad", &"Oborbot"]:
			continue
		if part is MeshInstance3D:
			part.layers |= VehicleLights.CAB_LAYER
		for mesh in part.find_children("*", "MeshInstance3D", true, false):
			mesh.layers |= VehicleLights.CAB_LAYER
	var interior := OmniLight3D.new()
	interior.name = "CabLamp"
	interior.light_cull_mask = VehicleLights.CAB_LAYER
	interior.light_volumetric_fog_energy = 0.0
	interior.light_color = Color(1.0, 0.76, 0.48)
	interior.omni_range = 1.65
	interior.light_energy = 0.48
	interior.position = _steering_node.position + Vector3(0.28, 0.20, 0.17)
	_visual.add_child(interior)


func _physics_process(delta: float) -> void:
	if _wheels.is_empty():
		return
	_read_input()
	var skid := SteeringColumn.is_skid(_input_steer, drift_angle_deg, is_drifting, _input_handbrake)
	if _test_override:
		_smooth_steer = SteeringColumn.follow(_smooth_steer, _input_steer, delta)
	else:
		_smooth_steer = _column.advance(_smooth_steer, _input_steer, delta, linear_velocity.length(), skid)
	_column.turn(_smooth_steer, delta, _steering_is_handlebar, skid)
	_update_drift_state(delta)
	if freeze:
		return
	var support := _apply_suspension(delta)
	has_wheel_contact = not support.is_zero_approx()
	_update_parking_hold(support)
	_update_driveline(delta)
	_pose_launch(delta)
	_apply_drive()
	_apply_lateral_grip()
	_apply_anti_roll()
	_apply_surface_drag()
	_update_wheel_visuals(delta)
	_update_steering_visual()
	_update_telemetry()
	_clamp_speed()
	_safety_check()
	_prev_flat_vel = Vector2(linear_velocity.x, linear_velocity.z)


func clear_inputs() -> void:
	_input_throttle = 0.0
	_input_steer = 0.0
	_input_handbrake = false
	is_handbraking = false
	is_burning_out = false
	release_look()


func release_look() -> void:
	if not _cam_rotating:
		return
	_cam_rotating = false
	if camera_mode == 1:
		_view.recenter_gaze()
	else:
		_cam_recenter = true


func drag_look(motion: Vector2) -> void:
	_cam_rotating = true
	if camera_mode == 1:
		_view.look(motion)
	else:
		_cam_yaw -= motion.x * 0.005
		_cam_pitch = clampf(_cam_pitch + motion.y * 0.005, -0.05, 1.35)


func zoom(steps: float) -> void:
	if camera_mode == 1:
		_view.zoom(steps)
	else:
		_cam_dist = clampf(_cam_dist + steps * 0.6, 3.0, 24.0)


func _read_input() -> void:
	if not controls_enabled:
		if not _test_override:
			_input_throttle = 0.0
			_input_steer = 0.0
			_input_handbrake = false
		is_burning_out = false
		return
	if not _test_override:
		_input_throttle = Input.get_axis("brake_reverse", "throttle")
		_input_steer = Input.get_axis("steer_left", "steer_right")
		is_burning_out = (Input.is_action_pressed("throttle") and Input.is_action_pressed("brake_reverse")
			and linear_velocity.length() < BURNOUT_MAX_SPEED_MPS and (economy == null or economy.fuel_pct > 0.0))
		if is_burning_out:
			_input_throttle = 0.0
		if Input.is_action_just_pressed("handbrake"):
			_pulled = Engine.get_physics_frames()
		if Input.is_action_just_released("handbrake"):
			_lever = not _lever and Engine.get_physics_frames() - _pulled < Engine.physics_ticks_per_second * HANDBRAKE_TAP_S
		_input_handbrake = _lever or Input.is_action_pressed("handbrake")
	if Input.is_action_just_pressed("honk_horn"):
		trigger_horn()
	if Input.is_action_just_pressed("toggle_camera"):
		release_look()
		camera_mode = 1 - camera_mode
		_view.recenter()
		_view.snap()
		if camera_mode == 0:
			_snap_chase_camera()
	if Input.is_action_just_pressed("toggle_headlights"):
		headlights_on = not headlights_on
		TuningVisuals.lights(_visual, headlights_on)
		cab_switch_toggled.emit("headlights")
	if Input.is_action_just_pressed("toggle_low_gear"):
		low_gear = not low_gear
		cab_switch_toggled.emit("low_gear")
	if Input.is_action_just_pressed("reset_truck"):
		request_reset()
	for i in Fleet.FIRST:
		if Input.is_action_just_pressed("vehicle_" + str(i + 1)):
			request_vehicle_switch(i)
			break


func request_vehicle_switch(index: int) -> bool:
	if index < 0 or index >= VEHICLES.size():
		return false
	if vehicle_select_guard.is_valid() and not bool(vehicle_select_guard.call(index)):
		vehicle_locked_attempted.emit(index)
		return false
	setup_vehicle(index)
	return true


func _apply_suspension(delta: float) -> Vector3:
	var support := Vector3.ZERO
	var rest_len_base: float = suspension_travel
	_banks.clear()
	for index in _wheels.size():
		var wheel := _wheels[index]
		var ray: RayCast3D = wheel.ray
		ray.target_position.y = -(wheel.radius + suspension_travel + _banks.lift(index))
		ray.force_raycast_update()
		if ray.is_colliding():
			var hit: Vector3 = ray.get_collision_point()
			var ray_origin_world: Vector3 = to_global(ray.position)
			var hit_dist: float = ray_origin_world.distance_to(hit) + _sink - _banks.climb(self, index, hit, world, delta)
			var rest_len: float = wheel.radius + rest_len_base
			var compression: float = clampf(rest_len - hit_dist, 0.0, suspension_travel)
			var comp_vel: float = clampf((compression - wheel.compression) / maxf(delta, 0.005), -3.5, 3.5)
			# Progressive bump-stop damping on jump landings absorbs slam without pogo bounce.
			var landing_mult: float = 1.45 if (not wheel.was_grounded and comp_vel > 0.0) else 1.0
			wheel.prev_compression = wheel.compression
			wheel.compression = compression
			wheel.was_grounded = true
			var spring: float = suspension_stiffness * compression
			var damping: float = suspension_damping * comp_vel * landing_mult
			var max_wheel_force: float = mass * 9.81 * 1.15
			var force: float = clampf(spring + damping, 0.0, max_wheel_force)
			var normal: Vector3 = ray.get_collision_normal()
			if normal.length_squared() < 0.01 or normal.y < 0.1:
				normal = Vector3.UP
			support += normal
			apply_force(normal * force, hit - global_position)
		else:
			# Smooth rebound extension in mid-air instead of snapping instantly to full droop.
			wheel.prev_compression = wheel.compression
			wheel.compression = move_toward(wheel.compression, suspension_sag - max_visual_droop, 0.55 * delta)
			wheel.was_grounded = false
	_banks.drag(self)
	return support


func _update_parking_hold(support: Vector3) -> void:
	# Require at least two supporting tires. Allow the springs to settle vertically
	# even while parked, and release immediately on takeoff or a winch pull.
	var horizontal_speed := Vector2(linear_velocity.x, linear_velocity.z).length()
	var hold := (is_handbraking or is_burning_out or not controls_enabled) and horizontal_speed < 0.45
	if not hold and horizontal_speed < 0.12 and absf(_input_throttle) < 0.01 and not winch_active:
		# Static rolling resistance on gentle grades (up to 5%) prevents idle creep.
		hold = Vector2(support.x, support.z).length() <= 0.05 * support.y
	set_parking_hold(self, hold and support.y > 1.5)


static func set_parking_hold(body: RigidBody3D, enabled: bool) -> void:
	if body.axis_lock_linear_x == enabled:
		return
	if enabled:
		body.linear_velocity = Vector3(0, body.linear_velocity.y, 0)
		body.angular_velocity.y = 0.0
	body.axis_lock_linear_x = enabled
	body.axis_lock_linear_z = enabled
	body.axis_lock_angular_y = enabled


func _gear_limit_kmh(gear_idx: int) -> float:
	var idx := clampi(gear_idx - 1, 0, GEAR_FRACTIONS.size() - 1)
	var top := max_speed_kmh * (1.20 if turbo_active else 1.0)
	return top * float(GEAR_FRACTIONS[idx])


func _update_driveline(delta: float) -> void:
	var kmh := linear_velocity.dot(-global_transform.basis.z) * 3.6
	var previous := current_gear_idx
	_shift_dip_ttl = maxf(0.0, _shift_dip_ttl - delta)
	while current_gear_idx < 5 and kmh >= _gear_limit_kmh(current_gear_idx):
		current_gear_idx += 1
	while current_gear_idx > 1 and kmh < _gear_limit_kmh(current_gear_idx - 1) - 4.0:
		current_gear_idx -= 1
	if previous != current_gear_idx and not low_gear:
		_shift_dip_ttl = 0.14
		_shift_anim_ttl = SHIFT_DURATION
		gear_shifted.emit(gear_label())
	var limit: float = LOW_GEAR_MAX_SPEED_MPS * 3.6 if low_gear else _gear_limit_kmh(current_gear_idx)
	var prev_limit := 0.0 if (low_gear or current_gear_idx <= 1) else _gear_limit_kmh(current_gear_idx - 1) * 0.72
	var span := maxf(limit - prev_limit, 4.0)
	var gear_progress := clampf((absf(kmh) - prev_limit) / span, 0.0, 1.0)
	var target := clampf(0.20 + 0.80 * gear_progress, 0.20, 1.0)
	if _shift_dip_ttl > 0.0:
		target = maxf(0.24, target - 0.22 * (_shift_dip_ttl / 0.14))
	if is_burning_out:
		target = 1.0
	rpm_norm = lerpf(rpm_norm, target, 1.0 - exp(-delta * 14.0))

	if turbo_heat_pct >= 92.0:
		_turbo_overheated = true
	elif turbo_heat_pct <= 65.0:
		_turbo_overheated = false
	turbo_active = (has_dflash_turbo and not _turbo_overheated and controls_enabled
		and _input_throttle > 0.01 and kmh >= 0.0 and Input.is_action_pressed("turbo_boost")
		and not _input_handbrake and (economy == null or economy.fuel_pct > 0.0))
	turbo_heat_pct = clampf(turbo_heat_pct + delta * (28.0 if turbo_active else -18.0), 0.0, 92.0)
	if turbo_heat_pct >= 92.0:
		turbo_active = false
		_turbo_overheated = true


func _pose_launch(delta: float) -> void:
	var trike := current_vehicle_index == 1
	_wheelie.step(delta, turbo_active and has_wheel_contact, speed_kmh, _wheelie.reach(_surface_params().grip, cargo_load_ratio, trailer_coupled, trike))
	var rear: float = _wheels.reduce(func(far: float, wheel: Wheel) -> float: return maxf(far, wheel.rest_pos.z), -INF)
	var pivot := Vector3(0.0, -ride_height, rear)
	var pitch := Basis(Vector3.RIGHT, _wheelie.angle())
	_visual.transform = Transform3D(pitch, pivot - pitch * pivot)


func shift_dip_ratio() -> float:
	return clampf(_shift_dip_ttl / 0.14, 0.0, 1.0)


func is_reversing() -> bool:
	return linear_velocity.dot(-global_transform.basis.z) * 3.6 < -0.6


func _update_drift_state(delta: float) -> void:
	is_handbraking = _input_handbrake
	if is_handbraking and linear_velocity.length() > 4.0:
		_drift_hold_ttl = 0.45
	elif _input_throttle > 0.65 and is_drifting:
		_drift_hold_ttl = maxf(_drift_hold_ttl, 0.18)
	else:
		_drift_hold_ttl = maxf(0.0, _drift_hold_ttl - delta)
	var forward := -global_transform.basis.z
	var fwd_v_now := linear_velocity.dot(forward)
	# Smooth sustained centripetal lateral G (v * yaw_rate) drives natural cornering roll without twitching on small taps.
	var raw_lat_g := clampf(fwd_v_now * angular_velocity.y, -11.0, 11.0)
	_smooth_lat_g = lerpf(_smooth_lat_g, raw_lat_g, 1.0 - exp(-delta * 6.0))
	var flat_fwd := Vector3(forward.x, 0.0, forward.z)
	var flat_right := Vector3(global_transform.basis.x.x, 0.0, global_transform.basis.x.z)
	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var hspeed := flat_vel.length()
	if hspeed > 3.2 and flat_fwd.length_squared() > 0.001 and flat_right.length_squared() > 0.001:
		flat_fwd = flat_fwd.normalized()
		flat_right = flat_right.normalized()
		var fwd_v := flat_vel.dot(flat_fwd)
		var lat_v := flat_vel.dot(flat_right)
		if fwd_v > 0.35:
			drift_angle_deg = rad_to_deg(atan2(lat_v, fwd_v))
		else:
			drift_angle_deg = lerpf(drift_angle_deg, 0.0, 1.0 - exp(-delta * 8.0))
	else:
		drift_angle_deg = lerpf(drift_angle_deg, 0.0, 1.0 - exp(-delta * 10.0))
	var abs_angle := absf(drift_angle_deg)
	is_drifting = hspeed >= 4.5 and (abs_angle >= 10.5 or (is_handbraking and abs_angle >= 6.0))
	var target_intensity := clampf((abs_angle - 7.0) / 30.0, 0.0, 1.0) * clampf((hspeed - 3.5) / 6.0, 0.0, 1.0)
	if is_handbraking and hspeed >= 4.5:
		target_intensity = maxf(target_intensity, 0.55)
	drift_intensity = lerpf(drift_intensity, target_intensity, 1.0 - exp(-delta * 10.0))


func _apply_drive() -> void:
	var forward: Vector3 = -global_transform.basis.z
	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	var hspeed := flat_vel.length()
	var forward_speed: float = linear_velocity.dot(forward)
	var drift_rad := deg_to_rad(drift_angle_deg)
	var counter_steer := _smooth_steer * drift_rad

	if is_handbraking:
		if not _wheels.any(func(w: Wheel) -> bool: return w.was_grounded):
			return
		if hspeed < 2.2:
			linear_velocity.x *= 0.8
			linear_velocity.z *= 0.8
			_weight_shift = lerpf(_weight_shift, 0.0, 0.2)
			return
		var flat_dir := flat_vel / hspeed
		# Handbrake locks rear wheels and bleeds speed moderately so momentum carries into a drift.
		apply_central_force(-flat_dir * brake_force * 0.38)
		_weight_shift = lerpf(_weight_shift, -0.88, 0.28)
		if _wheels.size() >= 4:
			apply_torque(-global_basis.x * signf(maxf(forward_speed, 0.5)) * _inertia_pitch * 0.62)
		if absf(_smooth_steer) > 0.04:
			var kick_alpha := 1.5 if current_vehicle_index == 1 else (3.45 if not is_all_wheel else 2.50)
			var speed_scale := clampf(hspeed / 11.0, 0.35, 1.15)
			var angle_taper := clampf(1.0 - maxf(absf(drift_angle_deg) - 22.0, 0.0) / 28.0, 0.10, 1.0)
			apply_torque(Vector3.UP * (-_smooth_steer * signf(maxf(forward_speed, 0.5)) * _inertia_yaw * kick_alpha * speed_scale * angle_taper))
		_apply_drift_stabilizer(hspeed, drift_rad, counter_steer)
		return

	if is_burning_out:
		linear_velocity.x *= 0.8
		linear_velocity.z *= 0.8
		return

	var throttle: float = _input_throttle
	if absf(throttle) < 0.01:
		_weight_shift = lerpf(_weight_shift, 0.0, 0.14)
		_apply_drift_stabilizer(hspeed, drift_rad, counter_steer)
		return
	# Active braking works even when fuel/battery is completely empty.
	if (throttle < -0.1 and forward_speed > 1.2) or (throttle > 0.1 and forward_speed < -1.2):
		apply_central_force(-forward * signf(forward_speed) * brake_force)
		_weight_shift = lerpf(_weight_shift, -0.92, 0.25)
		if _wheels.size() >= 4:
			apply_torque(-global_basis.x * signf(forward_speed) * _inertia_pitch * 0.95)
		_apply_drift_stabilizer(hspeed, drift_rad, counter_steer)
		return
	if economy != null and economy.fuel_pct <= 0.0:
		if oborbot != null:
			oborbot.say_event("fuel_empty", 20.0)
		return
	var grounded_driven := 0
	for wheel in _wheels:
		if wheel.driven and wheel.ray.is_colliding():
			grounded_driven += 1
	if grounded_driven == 0:
		return
	var ratio: float = 1.85 if low_gear else GEAR_TORQUE[current_gear_idx - 1]
	var clutch := 1.0 - 0.75 * smoothstep(0.0, 0.14, _shift_dip_ttl)
	var surface_mult: float = lerpf(0.95, 0.8 if low_gear else 0.62, wading()) if (snow_depth_m > 0.0 and not is_all_wheel) else 1.0
	var total := throttle * engine_force * pull_modifier * ratio * surface_mult * clutch * _banks.pull(self, throttle)
	if turbo_active:
		total *= 1.52
	_weight_shift = lerpf(_weight_shift, clampf(throttle * (0.95 if turbo_active else 0.65), -0.5, 1.0), 0.16)
	# During an active throttle drift, add mild drift-sustain thrust so the truck powers smoothly through wide corners.
	if is_drifting and throttle > 0.15 and hspeed > 4.0:
		var vel_dir := flat_vel / hspeed
		var push_dir := forward.lerp(vel_dir, 0.16).normalized()
		apply_central_force(push_dir * total * 1.12)
	else:
		apply_central_force(forward * total)
	# Visible leaf-spring squat under throttle & turbo (short-wheelbase trike pitches through its front spring).
	if _wheels.size() >= 4:
		var accel_g := clampf(total / maxf(mass, 1.0), -8.0, 8.0)
		apply_torque(global_basis.x * (_inertia_pitch * accel_g * 0.11))
	# Earned drift: normal driving grips cleanly; provoking a slide requires handbrake, turbo, or aggressive full-lock throttle on ice.
	if absf(_smooth_steer) > 0.03 and absf(forward_speed) > 0.4:
		var steer_dir := -_smooth_steer * signf(forward_speed)
		var speed_factor := clampf(absf(forward_speed) / 8.0, 0.15, 1.0)
		var high_speed_taper := clampf(1.0 - maxf(absf(forward_speed) - 14.0, 0.0) / 30.0, 0.42, 1.0)
		var grip_factor := clampf(_surface_params().grip / 6.5, 0.52, 1.0)
		var base_yaw_alpha := 0.72 if current_vehicle_index == 1 else 0.96
		var oversteer_gain := 1.0
		if throttle > 0.78 and absf(_smooth_steer) > 0.72 and forward_speed > 10.5 and counter_steer <= 0.02 and current_vehicle_index != 1:
			var icy := surface in ["OPEN_ICE", "THIN_ICE"]
			if not is_all_wheel and (icy or turbo_active or _drift_hold_ttl > 0.0):
				oversteer_gain = 1.48 if turbo_active else 1.28
			elif is_all_wheel and (turbo_active or _drift_hold_ttl > 0.0):
				oversteer_gain = 1.18
		var drift_fade := clampf(1.0 - maxf(absf(drift_angle_deg) - 24.0, 0.0) / 24.0, 0.15, 1.0)
		apply_torque(Vector3.UP * steer_dir * _inertia_yaw * base_yaw_alpha * speed_factor * high_speed_taper * grip_factor * oversteer_gain * drift_fade)
	_apply_drift_stabilizer(hspeed, drift_rad, counter_steer)


func _apply_drift_stabilizer(hspeed: float, drift_rad: float, counter_steer: float) -> void:
	var abs_deg := absf(drift_angle_deg)
	# Straight-line caster & directional course stability: holds dead-straight when steering is released.
	if absf(_smooth_steer) < 0.06 and not is_handbraking:
		var course_damp := 6.8 if current_vehicle_index == 1 else 5.2
		apply_torque(Vector3.UP * (-angular_velocity.y * _inertia_yaw * course_damp))
		if hspeed > 3.5 and abs_deg < 16.0:
			apply_torque(Vector3.UP * (-drift_rad * _inertia_yaw * 4.2))
		return
	if hspeed < 4.5:
		return
	# Crisp counter-steer catch: steering into the skid aligns the chassis smoothly out of the drift.
	if counter_steer > 0.02 and abs_deg > 7.0:
		var recover_dir := -signf(drift_rad)
		var strength := clampf(counter_steer * 3.0, 0.0, 1.45) * clampf(hspeed / 12.0, 0.45, 1.25)
		apply_torque(Vector3.UP * recover_dir * _inertia_yaw * 2.3 * strength)
		apply_torque(Vector3.UP * (-angular_velocity.y * _inertia_yaw * 1.15 * minf(strength, 1.0)))
	# Progressive anti-spin guard past 44 degrees so slides hold wide controllable arcs instead of looping 360.
	if abs_deg > 44.0:
		var excess := clampf((abs_deg - 44.0) / 24.0, 0.0, 1.0)
		apply_torque(Vector3.UP * (-signf(drift_rad) * _inertia_yaw * 3.4 * excess - angular_velocity.y * _inertia_yaw * 2.2 * excess))
	elif abs_deg > 12.0:
		# Gentle yaw-rate damping during steady slides keeps drifts smooth on keyboard input.
		apply_torque(Vector3.UP * (-angular_velocity.y * _inertia_yaw * 0.55))
	elif current_vehicle_index == 1:
		# Extra yaw stability on the narrow 3-wheel electric trike so steering stays smooth and predictable.
		apply_torque(Vector3.UP * (-angular_velocity.y * _inertia_yaw * 2.4))


func _effective_steer_angle() -> float:
	var speed := linear_velocity.length()
	var min_lim := 0.11 if current_vehicle_index == 1 else 0.17
	var span := 14.0 if current_vehicle_index == 1 else 44.0
	var base_limit := lerpf(max_steer, min_lim, clampf((speed - 5.0) / span, 0.0, 1.0))
	var drift_limit := lerpf(base_limit, max_steer * 1.15, drift_intensity * (0.35 if current_vehicle_index == 1 else 1.0))
	return -_smooth_steer * drift_limit


func _apply_lateral_grip() -> void:
	var params := _surface_params()
	var grip: float = float(params.grip)
	var peak_accel: float = float(params.peak_accel)
	var post_peak_drop: float = float(params.post_peak_drop)
	var count: float = maxf(1.0, float(_wheels.size()))
	var steer_angle: float = _effective_steer_angle()
	var com_world: Vector3 = to_global(center_of_mass)
	var base_wheel_cap := mass * peak_accel / count
	var is_trike := current_vehicle_index == 1
	var front_weight := 1.00 if is_trike else clampf(1.12 - 0.12 * maxf(_weight_shift, 0.0) + 0.14 * maxf(-_weight_shift, 0.0), 0.96, 1.28)
	var rear_weight := 1.08 if is_trike else clampf(0.95 + 0.08 * maxf(_weight_shift, 0.0) - 0.18 * maxf(-_weight_shift, 0.0), 0.72, 1.05)
	var spin_factor := clampf((_input_throttle - 0.55) / 0.45, 0.0, 1.0)
	var surface_spin_scale := 0.40 if surface == "HIGHWAY" else (1.0 if surface in ["OPEN_ICE", "THIN_ICE"] else 0.70)
	var roll_soft: float = VEHICLE_ROLL_SOFTNESS[current_vehicle_index] if current_vehicle_index < Fleet.FIRST else VEHICLES[current_vehicle_index].roll
	var tire_roll_arm := 0.04 if is_trike else 0.14
	for wheel in _wheels:
		if not wheel.ray.is_colliding():
			continue
		var contact: Vector3 = wheel.ray.get_collision_point()
		# Apply lateral tire force near the roll center so steering taps stay composed on light vehicles.
		var force_world := Vector3(contact.x, com_world.y - tire_roll_arm, contact.z)
		var offset := force_world - global_position
		var velocity_at_contact := linear_velocity + angular_velocity.cross(offset)
		var forward: Vector3 = -global_transform.basis.z
		if wheel.front:
			forward = forward.rotated(Vector3.UP, steer_angle)
		var right := Vector3.UP.cross(forward).normalized()
		var lateral_vel: float = velocity_at_contact.dot(right)
		var axle_mult := front_weight
		if not wheel.front:
			axle_mult = rear_weight
			if is_handbraking:
				axle_mult *= 0.34 if is_trike else 0.18
			elif wheel.driven and (spin_factor > 0.0 or _drift_hold_ttl > 0.0) and not is_trike:
				var slide_drive := maxf(spin_factor * surface_spin_scale, 0.78 if _drift_hold_ttl > 0.0 else 0.0)
				var rwd_floor := (0.44 if turbo_active else 0.64) if not is_all_wheel else (0.64 if turbo_active else 0.80)
				if _drift_hold_ttl > 0.0:
					rwd_floor = minf(rwd_floor, 0.44 if not is_all_wheel else 0.60)
				axle_mult *= lerpf(1.0, rwd_floor, slide_drive)
			if drift_intensity > 0.15 and not is_trike:
				axle_mult *= lerpf(1.0, 0.80, drift_intensity)
		var wheel_cap := base_wheel_cap * axle_mult
		var slip := lateral_vel * grip * 0.48 / maxf(peak_accel, 0.8)
		var drop := 1.0 - post_peak_drop * smoothstep(1.10, 3.2, absf(slip))
		var lateral_force := -wheel_cap * tanh(slip * 1.15) * drop
		apply_force(right * lateral_force, offset)
	# Inertia-normalized centripetal roll: heavier/taller trucks lean more (4-7 deg); light trike & low-CG EV stay flat (< 2.5 deg).
	var abs_g := absf(_smooth_lat_g)
	if abs_g > 0.40:
		var fwd_axis := -global_transform.basis.z
		var load_roll_boost := 1.0 + 0.30 * cargo_load_ratio
		var prog := clampf((abs_g - 0.40) / 5.5, 0.0, 1.30)
		var g_shaped := signf(_smooth_lat_g) * abs_g * (0.40 + 0.60 * prog)
		apply_torque(fwd_axis * (_inertia_roll * g_shaped * 3.05 * roll_soft * load_roll_boost))


func _apply_anti_roll() -> void:
	var grounded := 0
	for wheel in _wheels:
		if wheel.ray.is_colliding():
			grounded += 1
	if grounded == 0:
		return
	var forward: Vector3 = -global_transform.basis.z
	var right_axis: Vector3 = global_transform.basis.x
	var up_axis: Vector3 = global_transform.basis.y
	# Inertia-normalized anti-roll bar: identical crisp restoring stiffness on 750 kg trike and 7800 kg Ural.
	var roll_err: float = clampf(right_axis.y, -0.85, 0.85)
	var abs_roll: float = absf(roll_err)
	var roll_vel: float = angular_velocity.dot(forward)
	var bar_k := 54.0 if current_vehicle_index == 1 else 39.0
	var damp_k := 15.0 if current_vehicle_index == 1 else 12.2
	var linear_bar: float = roll_err * _inertia_roll * bar_k
	var bump_stop: float = 0.0
	if abs_roll > 0.105:
		bump_stop = signf(roll_err) * (abs_roll - 0.105) * _inertia_roll * 115.0
	apply_torque(forward * (linear_bar + bump_stop - roll_vel * _inertia_roll * damp_k))
	# Inertia-normalized pitch damping lets heavy trucks dip cleanly without bobbing.
	var pitch_vel: float = angular_velocity.dot(right_axis)
	apply_torque(-right_axis * (pitch_vel * _inertia_pitch * 1.15))
	# Emergency self-righting assist if a severe bump ever tilts past 30 degrees.
	if up_axis.y < 0.86:
		var corr := up_axis.cross(Vector3.UP)
		apply_torque(corr * _inertia_roll * 58.0)


func _apply_surface_drag() -> void:
	var drag: float = _surface_params().drag
	if drag <= 0.0:
		return
	var velocity := linear_velocity
	var speed := velocity.length()
	if speed < 0.5:
		return
	var force := -velocity.normalized() * drag * mass * 9.8 * 0.12
	apply_central_force(force)


func _update_wheel_visuals(delta: float) -> void:
	var forward_speed: float = linear_velocity.dot(-global_transform.basis.z)
	var steer_angle: float = _effective_steer_angle()
	# Grounded wheels follow the actual spring stroke. A delayed or shorter
	# animation sinks into the mesh on bumps and leaves a gap under loaded axles.
	for wheel in _wheels:
		if wheel.was_grounded:
			wheel.visual_offset = wheel.compression - suspension_sag
		else:
			wheel.visual_offset = lerpf(wheel.visual_offset, -max_visual_droop, 1.0 - exp(-delta * 9.0))
		wheel.node.position = wheel.rest_pos + Vector3.UP * wheel.visual_offset
		var spin_rate := forward_speed / wheel.radius
		if not wheel.front and is_handbraking:
			spin_rate *= 0.04
		elif wheel.driven and _input_throttle > 0.25 and (is_drifting or surface in ["OPEN_ICE", "THIN_ICE", "SNOW"]):
			spin_rate *= 1.0 + 0.85 * drift_intensity
		if is_burning_out and wheel.driven and not wheel.front:
			spin_rate = BURNOUT_SPIN_RAD_S
		wheel.spin -= spin_rate * delta
		var steer: float = steer_angle if wheel.front else 0.0
		wheel.node.basis = Basis(Vector3.UP, steer) * Basis(Vector3.RIGHT, wheel.spin)


func _update_steering_visual() -> void:
	if _steering_node == null:
		return
	# Both Blender-exported SteeringWheel (tilted shaft = local +Y) and Handlebar spin around local Vector3.UP.
	_steering_node.basis = _steering_rest_basis * Basis(Vector3.UP, _column.angle)


func _update_telemetry() -> void:
	speed_kmh = Vector2(linear_velocity.x, linear_velocity.z).length() * 3.6
	throttle_load = 1.0 if is_burning_out else absf(_input_throttle)
	last_jolt = absf(linear_velocity.y - _prev_vertical_vel)
	var lost := (Vector2(linear_velocity.x, linear_velocity.z) - _prev_flat_vel).length()
	if lost > CRASH_SPEED_MPS and get_contact_count() > 0:
		last_jolt = maxf(last_jolt, CRASH_JOLT + (lost - CRASH_SPEED_MPS) * 2.0)
	_prev_vertical_vel = linear_velocity.y
	body_roll_deg = rad_to_deg(asin(clampf(global_transform.basis.x.y, -1.0, 1.0)))
	body_pitch_deg = rad_to_deg(asin(clampf((-global_transform.basis.z).y, -1.0, 1.0)))
	if world != null:
		surface = world.sample_surface(global_position.x, global_position.z, global_position.y)
		snow_depth_m = world.snow_depth(global_position.x, global_position.z) if surface in ["SNOW", "SNOWDRIFT"] else 0.0
	_sink = move_toward(_sink, 0.0 if trailer_coupled else minf(snow_depth_m * 0.55, SINK_M), 0.01)


func _clamp_speed() -> void:
	var top_mps := (max_speed_kmh * (1.20 if turbo_active else 1.0)) / 3.6
	var cap := LOW_GEAR_MAX_SPEED_MPS if low_gear else minf(top_mps, MAX_SPEED_MPS)
	var horiz := Vector2(linear_velocity.x, linear_velocity.z)
	var hlen := horiz.length()
	if hlen > cap:
		var scaled := horiz * (cap / hlen)
		linear_velocity.x = scaled.x
		linear_velocity.z = scaled.y


func _safety_check() -> void:
	var p := global_position
	if not is_finite(p.x) or not is_finite(p.y) or not is_finite(p.z) or p.y < -200.0:
		request_reset()


## True only when the truck has driven past the playable terrain edge and
## fallen below the surface — never inside a tunnel, on ice or while driving.
func has_fallen_off_map() -> bool:
	if world == null:
		return false
	var p := global_position
	if world.interior.grow(-MAP_EDGE_FALL_M).has_point(Vector2(p.x, p.z)):
		return false
	return p.y < -MAP_EDGE_FALL_M and p.y < world.sample_height(p.x, p.z) - MAP_EDGE_FALL_M


func request_reset() -> void:
	if reset_requested.get_connections().size() > 0:
		reset_requested.emit()
	else:
		reset_truck()


func reset_suspension_history() -> void:
	set_parking_hold(self, false)
	_banks = BankRide.new(_wheels.size())
	_prev_vertical_vel = 0.0
	_prev_flat_vel = Vector2.ZERO
	_smooth_lat_g = 0.0
	last_jolt = 0.0
	for wheel in _wheels:
		wheel.compression = suspension_sag
		wheel.prev_compression = suspension_sag
		wheel.visual_offset = 0.0
		wheel.was_grounded = true


func set_test_controls(throttle: float, steer: float, handbrake: bool = false) -> void:
	_test_override = true
	_lever = false
	is_burning_out = false
	_input_throttle = clampf(throttle, -1.0, 1.0)
	_input_steer = clampf(steer, -1.0, 1.0)
	_input_handbrake = handbrake


func clear_test_controls() -> void:
	_test_override = false
	_input_throttle = 0.0
	_input_steer = 0.0
	_input_handbrake = false
	is_handbraking = false


func measure_chassis_ride_error() -> float:
	if world == null:
		return 0.0
	var ground_y := world.sample_height(global_position.x, global_position.z)
	return absf(global_position.y - ground_y - ride_height)


func reset_truck() -> void:
	var target := Vector3.ZERO
	if world != null:
		target = world.spawn_pos
	teleport(target, 0.0)


func teleport(pos: Vector3, yaw: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	reset_suspension_history()
	var xform := Transform3D(Basis(Vector3.UP, yaw), pos)
	if world != null:
		# A horizontal rig on an incline can start with its trailer axles below
		# the terrain, where downward suspension rays cannot find the road.
		var ground := world.road_transform(pos, -xform.basis.z)
		if absf(pos.y - ground.origin.y) < 0.75:
			xform.basis = ground.basis
	global_transform = xform
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, xform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	_snap_chase_camera()


func forward_throttle() -> float:
	return maxf(0.0, _input_throttle)


func measure_wheel_ground_gap() -> float:
	var worst_gap := -1.0
	for wheel in _wheels:
		if wheel.ray == null:
			continue
		wheel.ray.force_raycast_update()
		if not wheel.ray.is_colliding():
			continue
		var hit_y: float = wheel.ray.get_collision_point().y
		var visual_center_y: float = to_global(wheel.node.position).y
		var bottom_y: float = visual_center_y - wheel.radius
		worst_gap = maxf(worst_gap, absf(bottom_y - hit_y))
	return worst_gap


func _snap_chase_camera() -> void:
	if _camera == null:
		return
	var target := global_position + Vector3(0.0, 1.5, 0.0)
	var yaw: float = global_rotation.y + _cam_yaw
	var offset := Vector3(
		sin(yaw) * cos(_cam_pitch),
		sin(_cam_pitch),
		cos(yaw) * cos(_cam_pitch)
	) * _cam_dist
	_camera.global_position = target + offset
	_camera.look_at(target, Vector3.UP)


func set_chase_view(yaw: float, pitch: float, distance: float) -> void:
	_cam_yaw = yaw
	_cam_pitch = pitch
	_cam_dist = distance
	_cam_rotating = false
	_cam_recenter = false


func raycast_count() -> int:
	var count := 0
	for child in get_children():
		if child is RayCast3D and not child.is_queued_for_deletion():
			count += 1
	return count


func wheel_count() -> int:
	return _wheels.size()


func has_oborbot() -> bool:
	return oborbot != null


func has_oborbot_pad() -> bool:
	return _oborbot_pad != null


func has_fifth_wheel() -> bool:
	return _fifth_wheel != null


func get_fifth_wheel_global_position() -> Vector3:
	if _fifth_wheel != null:
		return _fifth_wheel.global_position
	return to_global(Vector3(0.0, 1.15, 1.82))


func get_front_bumper_global_position() -> Vector3:
	return to_global(_front_bumper_local)


func gear_label() -> String:
	if low_gear:
		return "LOW"
	var forward_kmh := linear_velocity.dot(-global_transform.basis.z) * 3.6
	if forward_kmh < -0.6:
		return "R"
	if absf(forward_kmh) < 0.6:
		return "N"
	return str(current_gear_idx)


func wading() -> float:
	return clampf(snow_depth_m / DEEP_SNOW_M, 0.0, 1.0)


func surface_badge() -> String:
	match surface:
		"HIGHWAY":
			return "ШОССЕ"
		"FOREST_TRAIL":
			return "ЛЕСНАЯ ТРОПА"
		"OPEN_ICE":
			return "ОТКРЫТЫЙ ЛЁД"
		"THIN_ICE":
			return "ТОНКИЙ ЛЁД"
		"SNOW":
			return "СНЕГ %d СМ" % roundi(snow_depth_m * 100.0)
		_:
			return "ГЛУБОКИЙ СНЕГ %d СМ" % roundi(snow_depth_m * 100.0)


func _snow_drag() -> float:
	var drag := lerpf(0.5, 1.5, wading()) if is_all_wheel else lerpf(0.6, 3.4, wading())
	return drag * (0.75 if has_tire_chains else 1.0)


func _surface_params() -> Dictionary:
	var base: Dictionary
	match surface:
		"OPEN_ICE":
			base = {"grip": 2.9, "drag": 0.12, "peak_accel": 4.2, "post_peak_drop": 0.22}
		"THIN_ICE":
			base = {"grip": 2.2, "drag": 0.10, "peak_accel": 3.4, "post_peak_drop": 0.24}
		"FOREST_TRAIL":
			base = {"grip": 5.8, "drag": 0.72, "peak_accel": 6.6, "post_peak_drop": 0.18}
		"HIGHWAY":
			base = {"grip": 8.8, "drag": 0.28, "peak_accel": 9.2, "post_peak_drop": 0.16}
		"SNOW":
			base = {"grip": 5.2, "drag": _snow_drag(), "peak_accel": 5.8, "post_peak_drop": 0.20}
		_:
			base = {"grip": 4.3, "drag": _snow_drag(), "peak_accel": 5.0, "post_peak_drop": 0.22}
	var winter := surface in ["OPEN_ICE", "THIN_ICE", "SNOWDRIFT", "SNOW"]
	base["grip"] = float(base.grip) * grip_modifier * (_tire_grip if winter else 1.0)
	base["peak_accel"] = float(base.peak_accel) * clampf(grip_modifier * (_tire_bite if winter else 1.0), 0.55, 1.4)
	return base


func set_roof_lightbar(enabled: bool) -> void:
	has_roof_lightbar = enabled
	var mount := TuningVisuals.roof_mount(current_vehicle_index) + Vector3.FORWARD * 0.15
	if enabled and _lightbar_spot == null:
		_lightbar_spot = SpotLight3D.new()
		_lightbar_spot.name = "RoofLightbarSpot"
		_lightbar_spot.rotation_degrees = Vector3(-2.5, 0.0, 0.0)
		_lightbar_spot.light_color = Color("ffdb95")
		_lightbar_spot.spot_range = 135.0
		_lightbar_spot.spot_angle = 9.0
		_lightbar_spot.spot_attenuation = 0.16
		_lightbar_spot.light_specular = 0.16
		_lightbar_spot.light_volumetric_fog_energy = 0.85
		_lightbar_spot.light_energy = 11.0
		_lightbar_spot.shadow_enabled = true
		add_child(_lightbar_spot)
	if _lightbar_spot != null:
		_lightbar_spot.position = mount
		_lightbar_spot.visible = enabled and headlights_on


func _process(delta: float) -> void:
	_animate_driver(delta)
	_update_cameras(delta)
	_update_michael_visibility()
	_update_lights()
	if _instruments != null:
		_instruments.update(self)


func is_braking() -> bool:
	return is_handbraking or is_burning_out or (_input_throttle < -0.1 and not is_reversing())


func _update_lights() -> void:
	if _lamps == null:
		return
	var braking := is_braking()
	_lamps.set_state(headlights_on, braking)
	var headlight_energy := 8.5 if headlights_on else 0.0
	for light in _headlights:
		light.light_energy = headlight_energy
		light.visible = headlights_on
	if _lightbar_spot != null:
		_lightbar_spot.visible = has_roof_lightbar and headlights_on
		_lightbar_spot.light_energy = 11.0 if (has_roof_lightbar and headlights_on) else 0.0


func _update_michael_visibility() -> void:
	if _michael == null:
		return
	if has_driver_skeleton():
		_michael.visible = true
		var hide_head := camera_mode == 1
		var s := Vector3(0.001, 0.001, 0.001) if hide_head else Vector3.ONE
		if _b_neck >= 0:
			_driver_skeleton.set_bone_pose_scale(_b_neck, s)
		if _b_head >= 0:
			_driver_skeleton.set_bone_pose_scale(_b_head, s)
	else:
		_michael.visible = camera_mode == 0


func wear_optics(helmet: bool, optics: bool) -> void:
	_view.wear(helmet, optics)


func _update_cameras(delta: float) -> void:
	if camera_mode == 0:
		_update_chase_camera(delta)
		_camera.fov = 70.0
		_camera.near = 0.05
	else:
		_update_cab_camera(delta)


func _update_chase_camera(delta: float) -> void:
	# After the mouse is released, glide the free-look offset back behind the
	# truck. The base yaw below is velocity-aware, so the recentered view ends
	# up behind the truck's actual travel direction through a drift.
	if _cam_recenter and not _cam_rotating:
		var k := 1.0 - exp(-delta * CAM_RECENTER_RATE)
		_cam_yaw = lerp_angle(_cam_yaw, 0.0, k)
		_cam_pitch = lerpf(_cam_pitch, CAM_REST_PITCH, k)
		if absf(_cam_yaw) < 0.005 and absf(_cam_pitch - CAM_REST_PITCH) < 0.005:
			_cam_yaw = 0.0
			_cam_pitch = CAM_REST_PITCH
			_cam_recenter = false
	var target := global_position + Vector3(0.0, 1.4, 0.0)
	var base_yaw: float = global_rotation.y
	# Blend chase yaw partially toward velocity heading during drifts so the truck visibly slides sideways.
	var flat_vel := Vector3(linear_velocity.x, 0.0, linear_velocity.z)
	if flat_vel.length() > 5.0 and drift_intensity > 0.05 and absf(_cam_yaw) < 0.05:
		var vel_yaw := atan2(-flat_vel.x, -flat_vel.z)
		base_yaw = lerp_angle(base_yaw, vel_yaw, clampf(drift_intensity * 0.48, 0.0, 0.48))
	var yaw: float = base_yaw + _cam_yaw
	var offset := Vector3(
		sin(yaw) * cos(_cam_pitch),
		sin(_cam_pitch),
		cos(yaw) * cos(_cam_pitch)
	) * _cam_dist
	var desired := target + offset
	_camera.global_position = _camera.global_position.lerp(desired, 1.0 - exp(-delta * 8.0))
	if _camera.global_position.distance_squared_to(target) > 0.05:
		_camera.look_at(target, Vector3.UP)


func _update_cab_camera(delta: float) -> void:
	_view.advance(delta)
	_camera.global_transform = _visual.global_transform * Transform3D(_view.basis(), _eye_local)
	_camera.fov = _view.fov
	_camera.near = CabView.NEAR


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled or get_tree().paused:
		return
	# Classic mouse camera: the view only turns while the right button is held.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		if event.pressed:
			_cam_rotating = true
		else:
			release_look()
		return
	if camera_mode == 1:
		if event is InputEventMouseMotion:
			if _cam_rotating:
				_view.look(event.relative)
		else:
			_view.handle(event)
		return
	if event is InputEventMouseMotion:
		if _cam_rotating:
			drag_look(event.relative)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_MIDDLE:
				_cam_yaw = 0.0
				_cam_pitch = CAM_REST_PITCH
				_cam_recenter = false
			MOUSE_BUTTON_WHEEL_UP:
				zoom(-1.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				zoom(1.0)
