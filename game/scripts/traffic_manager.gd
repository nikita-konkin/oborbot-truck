class_name TrafficManager
extends Node3D
## TrafficManager spawns 30 AI vehicles along the bay highways, dam and town roads
## with spinning wheels, pooled real headlights, VR AR tags, and solid hulls.

signal traffic_bumped(jolt: float)

const LANE_OFFSET := 2.4
const TURN_LENGTH := PI * LANE_OFFSET
const TURN_ROOM_M := 9.5
const VehicleLights := preload("res://scripts/vehicle_lights.gd")
const Patience := preload("res://scripts/patience.gd")
const PASSBY_LEAD_S := 1.35
const PASSBY_WINDOW_S := 0.15
const PASSBY_REACH_M := 12.0
const PASSBY_MIN_MPS := 6.0
const LanePath := preload("res://scripts/lane_path.gd")
const Headway := preload("res://scripts/headway.gd")
const JAM_WAIT_S := 3.0
const JAM_PUSH_S := 3.0
const VISIBILITY_END_M := 440.0
const HEADLIGHT_POOL_SIZE := 4
const STRIP_NODES := ["Cabin", "Instruments", "SteeringWheel", "Handlebar", "OborbotPad", "Oborbot", "Michael"]

const CARS := [
	{"path": "res://assets/models/transport/gaz_24.glb", "tag": "ГАЗ-24 «Волга»", "radius": 0.326, "tag_y": 1.96},
	{"path": "res://assets/models/transport/gaz_3110.glb", "tag": "ГАЗ-3110 «Волга»", "radius": 0.317, "tag_y": 1.89},
	{"path": "res://assets/models/transport/granta.glb", "tag": "Лада Гранта", "radius": 0.291, "tag_y": 2.02},
	{"path": "res://assets/models/transport/moskvich_2141.glb", "tag": "Москвич-2141", "radius": 0.310, "tag_y": 1.85},
	{"path": "res://assets/models/transport/niva.glb", "tag": "Лада Нива", "radius": 0.343, "tag_y": 2.09},
	{"path": "res://assets/models/transport/uaz_469.glb", "tag": "УАЗ-469", "radius": 0.395, "tag_y": 2.45},
	{"path": "res://assets/models/transport/vaz_2101.glb", "tag": "ВАЗ-2101", "radius": 0.289, "tag_y": 1.89},
	{"path": "res://assets/models/transport/vaz_2106.glb", "tag": "ВАЗ-2106", "radius": 0.297, "tag_y": 1.88},
	{"path": "res://assets/models/transport/vaz_2107.glb", "tag": "ВАЗ-2107", "radius": 0.288, "tag_y": 1.90},
	{"path": "res://assets/models/transport/vaz_2109.glb", "tag": "ВАЗ-2109", "radius": 0.281, "tag_y": 1.84},
	{"path": "res://assets/models/transport/vesta.glb", "tag": "Лада Веста", "radius": 0.311, "tag_y": 1.95},
]
const SERVICES := [
	{"path": "res://assets/models/transport/gazelle.glb", "tag": "ГАЗель", "radius": 0.345, "tag_y": 3.05},
	{"path": "res://assets/models/transport/paz_3205.glb", "tag": "ПАЗ-3205", "radius": 0.460, "tag_y": 3.44},
	{"path": "res://assets/models/transport/liaz_677.glb", "tag": "ЛиАЗ-677", "radius": 0.500, "tag_y": 3.54},
	{"path": "res://assets/models/transport/liaz_5256.glb", "tag": "ЛиАЗ-5256", "radius": 0.500, "tag_y": 3.60},
	{"path": "res://assets/models/transport/kamaz_plow.glb", "tag": "КАМАЗ · Снегоочиститель", "radius": 0.520, "tag_y": 3.59},
]
const TRAFFIC_MODELS: Array = [
	{"path": "res://assets/models/vehicles/gazon_next.glb", "tag": "ГАЗон NEXT", "radius": 0.45, "tag_y": 3.6},
	{"path": "res://assets/models/vehicles/uaz_452.glb", "tag": "УАЗ-452 «Буханка»", "radius": 0.39, "tag_y": 2.7},
	{"path": "res://assets/models/vehicles/ford_etransit_ev.glb", "tag": "Е-Транзит EV", "radius": 0.36, "tag_y": 3.0},
	{"path": "res://assets/models/vehicles/ural_4320.glb", "tag": "Урал-4320 6×6", "radius": 0.56, "tag_y": 3.3},
	{"path": "res://assets/models/vehicles/kamaz_54901.glb", "tag": "КАМАЗ-54901 К5", "radius": 0.52, "tag_y": 4.3},
	{"path": "res://assets/models/vehicles/rutrike_reys.glb", "tag": "Рейс-Э 3×2", "radius": 0.29, "tag_y": 2.3},
] + CARS + SERVICES + preload("res://scripts/fleet.gd").MODELS


class Vehicle:
	## Holds a driver’s route, motion and visible parts.
	var body: Node3D
	var hull: MovingHull = null
	var ar_label: Label3D = null
	var road: Curve3D
	var leg: float
	var trip: LanePath = null
	var blocker: Vehicle = null
	var held: float = 0.0
	var distance: float
	var cruise: float
	var speed: float
	var wheels: Array[MeshInstance3D] = []
	var distant: Array[MeshInstance3D] = []
	var wheel_radius: float = 0.45
	var wheel_spin: float = 0.0
	var front := 3.5
	var rear := 3.5
	var lamps: VehicleLights
	var model_index: int = 0
	var in_contact: bool = false
	var patience := Patience.new()
	var cached_pos: Vector3 = Vector3.ZERO
	var cached_fwd: Vector3 = Vector3.FORWARD


var world: WorldBuilder = null
var player: Node3D = null
var vr_ar_visible: bool = true
var strangers := func() -> Array: return []

var _headway := Headway.new()
var _bump_cooldown: float = 0.0
var _tick_counter: int = 0
var _hl_refresh_accum: float = 0.0
var _hl_assigned: Array[Vehicle] = []

var _vehicles: Array[Vehicle] = []
var _prefabs: Array[PackedScene] = []
var _headlight_pool: Array[SpotLight3D] = []


func _ready() -> void:
	_init_shared_resources()
	if world != null and _vehicles.is_empty():
		spawn_traffic(30)


func _init_shared_resources() -> void:
	if _prefabs.is_empty():
		for spec: Dictionary in TRAFFIC_MODELS:
			var packed: PackedScene = load(String(spec.path)) as PackedScene
			_prefabs.append(packed)

	if _headlight_pool.is_empty():
		for i in HEADLIGHT_POOL_SIZE * 2:
			var spot := SpotLight3D.new()
			spot.name = "TrafficSpot_" + str(i)
			spot.top_level = true
			spot.light_color = VehicleLights.HEAD_COLOR
			spot.spot_range = 48.0
			spot.spot_attenuation = 0.46
			spot.light_energy = 3.2
			spot.spot_angle = 30.0
			spot.spot_angle_attenuation = 0.65
			spot.light_specular = 0.25
			spot.shadow_enabled = false
			spot.visible = false
			add_child(spot)
			_headlight_pool.append(spot)


func spawn_traffic(count: int = 30) -> void:
	if _prefabs.is_empty():
		_init_shared_resources()
	for vehicle in _vehicles:
		if is_instance_valid(vehicle.body):
			vehicle.body.queue_free()
	_vehicles.clear()
	if not is_instance_valid(world) or count <= 0:
		return

	var roads: Array[Curve3D] = []
	for data: Dictionary in world.get_map_roads():
		var kind := String(data.get("kind", ""))
		var points: Array = data.get("pts", [])
		if kind not in ["highway", "dam", "secondary"] or points.size() < 4:
			continue
		var in_bounds := true
		var road := Curve3D.new()
		road.bake_interval = 4.0
		for p: Array in points:
			var px := float(p[0])
			var pz := float(p[2])
			if px < world.terrain_x_min + 35.0 or px > world.terrain_x_max - 35.0 or pz < world.terrain_z_min + 35.0 or pz > world.terrain_z_max - 35.0 or world.is_city(Vector3(px, 0.0, pz)):
				in_bounds = false
				break
			road.add_point(Vector3(px, 0.0, pz))
		var min_len := 160.0 if kind in ["highway", "dam"] else 260.0
		if in_bounds and road.get_baked_length() >= min_len:
			roads.append(road)
	if roads.is_empty():
		return

	# Anchor traffic around all key hubs so Sestroretsk, Dam, Kronstadt, Zelenogorsk, Bronka & Peterhof feel alive.
	var routes: Array[Curve3D] = []
	var priority_hubs := [
		"sestroretsk_garage", "sestroretsk_azs", "gorskaya_dam_entry",
		"dam_dps_post", "kpp_lakhta", "kronstadt", "zelenogorsk", "bronka", "peterhof", "kpp_strelna",
	]
	for id: String in priority_hubs:
		if routes.size() >= count or roads.is_empty() or not world.pois.has(id):
			continue
		var hub := world.poi_position(id)
		var nearest := 0
		var best := INF
		for i in roads.size():
			var d := roads[i].get_closest_point(hub).distance_squared_to(hub)
			if d < best:
				best = d
				nearest = i
		routes.append(roads.pop_at(nearest))

	var remaining := mini(roads.size(), maxi(0, count - routes.size()))
	for i in remaining:
		routes.append(roads[floori(float(i) * roads.size() / remaining)])

	var roster := _roster()
	for i in count:
		var vehicle := Vehicle.new()
		vehicle.road = routes[i % routes.size()]
		vehicle.leg = _leg_length(vehicle.road)
		var m_idx: int = roster[i % roster.size()]
		vehicle.model_index = m_idx
		var spec: Dictionary = TRAFFIC_MODELS[m_idx]
		vehicle.wheel_radius = float(spec.radius)
		var base_speed := 9.0 if m_idx == 5 else 13.0
		var speed_span := 3 if m_idx == 5 else 8
		vehicle.cruise = base_speed + float((i * 5 + 3) % speed_span)
		vehicle.speed = vehicle.cruise
		vehicle.distance = fmod(0.17 + i * 0.618034, 1.0) * 2.0 * vehicle.leg
		vehicle.body = _make_real_vehicle(i, m_idx, vehicle)
		add_child(vehicle.body)
		_vehicles.append(vehicle)
		_place_vehicle(vehicle, 0.0, vehicle.leg)


func _roster() -> Array[int]:
	var trucks: Array[int] = []
	var passing: Array[int] = []
	var roster: Array[int] = []
	for i in TRAFFIC_MODELS.size() - 1:
		var spec: Dictionary = TRAFFIC_MODELS[i]
		if spec in CARS or spec in SERVICES:
			continue
		if preload("res://scripts/haulage.gd").eligible(spec.path):
			trucks.append(i)
		else:
			passing.append(i)
	trucks.shuffle()
	for i in preload("res://scripts/haulage.gd").DRIVERS:
		roster.append(trucks[i])
		roster.append(TRAFFIC_MODELS.find(CARS[i % CARS.size()]))
	roster.append(passing.pick_random())
	for model in SERVICES:
		roster.append(TRAFFIC_MODELS.find(model))
	return roster


func depart(vehicle: Vehicle) -> void:
	var start := world.spawn_pos
	var street := world.road_clearance_info(start.x, start.z)
	var heading: Vector2 = street.tangent
	var exit: Vector2 = street.nearest + heading * 32.0 - heading.orthogonal() * LANE_OFFSET
	vehicle.body.transform = world.road_transform(Vector3(exit.x, 0, exit.y), Vector3(heading.x, 0, heading.y))


func active_vehicle_count() -> int:
	return _vehicles.size()


func uses_real_glb_models() -> bool:
	for vehicle in _vehicles:
		if not vehicle.wheels.is_empty():
			return true
	return false


func set_vr_ar_visible(enabled: bool) -> void:
	vr_ar_visible = enabled
	for vehicle in _vehicles:
		if is_instance_valid(vehicle.ar_label):
			vehicle.ar_label.visible = enabled


func get_vehicle_positions() -> Array[Vector3]:
	var result: Array[Vector3] = []
	for vehicle in _vehicles:
		if is_instance_valid(vehicle.body):
			result.append(vehicle.body.position)
	return result


# The recording swells before its peak, so it starts shortly before the car draws level.
func passing_body(motion: Vector3) -> Node3D:
	for vehicle in _vehicles:
		var gap := vehicle.body.global_position - player.global_position
		var closing := -vehicle.body.global_basis.z * vehicle.speed - motion
		var flat := Vector2(gap.x, gap.z)
		var pace := Vector2(closing.x, closing.z)
		if pace.length() < PASSBY_MIN_MPS:
			continue
		var wait := -flat.dot(pace) / pace.length_squared()
		if absf(wait - PASSBY_LEAD_S) < PASSBY_WINDOW_S and (flat + pace * wait).length() < PASSBY_REACH_M:
			return vehicle.body
	return null


func bodies() -> Array:
	return _vehicles.map(func(vehicle: Vehicle) -> Node3D: return vehicle.body)


func fleet() -> Array[Vehicle]:
	return _vehicles


func _physics_process(delta: float) -> void:
	if not is_instance_valid(world):
		return
	_tick_counter += 1
	if _bump_cooldown > 0.0:
		_bump_cooldown = maxf(0.0, _bump_cooldown - delta)
	var has_player := is_instance_valid(player)
	var player_pos := player.global_position if has_player else Vector3(1e9, 0.0, 1e9)
	var player_rb := player as RigidBody3D if has_player else null
	var touched: Array = player_rb.get_colliding_bodies() if player_rb != null and player_rb.contact_monitor else []
	var outsiders: Array = strangers.call()
	var couriers := world.courier_positions()
	for v in _vehicles:
		v.cached_pos = v.body.position
		v.cached_fwd = -v.body.basis.z
	for idx in _vehicles.size():
		var vehicle := _vehicles[idx]
		var dist_to_player_sq := vehicle.cached_pos.distance_squared_to(player_pos)
		var is_far := has_player and dist_to_player_sq > 340.0 * 340.0
		if is_far and ((_tick_counter + idx) % 3 != 0):
			continue
		var step_dt := delta * 3.0 if is_far else delta
		var leg := vehicle.leg
		var trip := vehicle.trip
		var to_turn := maxf(0.0, trip.length() - vehicle.distance) if trip != null else maxf(0.0, leg - TURN_LENGTH - fmod(vehicle.distance, leg))
		var target := minf(vehicle.cruise, sqrt(9.0 + 10.0 * to_turn))
		if trip != null:
			target = minf(target, trip.pace(vehicle.distance)) if to_turn > 0.0 else 0.0
		var clearance := INF
		var tailed := false
		var pushing := vehicle.held < 0.0
		var right := vehicle.body.basis.x
		var nearest := INF
		vehicle.blocker = null
		if has_player and dist_to_player_sq < 32.0 * 32.0:
			var relative := player_pos - vehicle.cached_pos
			var ahead := relative.dot(vehicle.cached_fwd)
			if ahead > 0.0 and ahead <= (24.0 if to_turn > 0.0 else TURN_ROOM_M) and absf(relative.dot(right)) < 3.0:
				target = 0.0
				clearance = maxf(0.0, ahead - vehicle.front - 4.0)
			var flat_rel := Vector3(relative.x, 0.0, relative.z)
			var flat_d := flat_rel.length()
			if vehicle.hull in touched:
				vehicle.speed = 0.0
				target = 0.0
				clearance = 0.0
				if not vehicle.in_contact:
					vehicle.in_contact = true
					if _bump_cooldown <= 0.0:
						_bump_cooldown = 1.8
						traffic_bumped.emit((player as TruckController).last_jolt if player is TruckController else 0.0)
			elif vehicle.in_contact and flat_d > 4.6:
				vehicle.in_contact = false
		elif vehicle.in_contact:
			vehicle.in_contact = false
		for other in _vehicles:
			if other == vehicle:
				continue
			var rel := other.cached_pos - vehicle.cached_pos
			if rel.length_squared() > 484.0:
				continue
			var ahead_o := rel.dot(vehicle.cached_fwd)
			tailed = tailed or ahead_o < 0.0 and ahead_o > -16.0 and absf(rel.dot(right)) < 2.6
			if not pushing and ahead_o > 0.0 and ahead_o <= 20.0 and absf(rel.dot(right)) < 2.6:
				if ahead_o < nearest and other.speed < 0.5:
					nearest = ahead_o
					vehicle.blocker = other
				target = minf(target, other.speed * 0.85)
				clearance = minf(clearance, maxf(0.0, ahead_o - vehicle.front - other.rear - 1.5))
		var room := minf(world.rover_room(vehicle.body, couriers), _headway.room(vehicle.body, outsiders))
		if room < INF:
			target = minf(target, room)
			clearance = minf(clearance, room)
		if pushing:
			vehicle.held = minf(0.0, vehicle.held + step_dt)
		else:
			vehicle.held = vehicle.held + step_dt if vehicle.speed < 0.5 and _deadlocked(vehicle) else 0.0
			if vehicle.held > JAM_WAIT_S:
				vehicle.held = -JAM_PUSH_S
		var rate := 12.0 if target == 0.0 else (5.0 if target < vehicle.speed else 2.8)
		vehicle.speed = move_toward(vehicle.speed, target, rate * step_dt)
		vehicle.lamps.set_state(true, target < vehicle.speed or vehicle.speed < 0.5)
		var step := minf(vehicle.speed * step_dt, clearance)
		if not tailed:
			step -= vehicle.patience.retreat(step_dt, clearance < 1.0 and vehicle.speed < 0.1 and dist_to_player_sq < 32.0 * 32.0)
		vehicle.distance = clampf(vehicle.distance + step, 0.0, trip.length()) if trip != null else fposmod(vehicle.distance + step, 2.0 * leg)
		_place_vehicle(vehicle, step_dt, leg, not has_player or dist_to_player_sq < 220.0 * 220.0)
	_update_headlight_pool(player_pos, delta)


# Drivers who wait for each other in a ring would stand forever. A queue ends at
# a driver who waits for nobody, or for the player.
func _deadlocked(vehicle: Vehicle) -> bool:
	var seen := {}
	var next := vehicle.blocker
	while next != null and next != vehicle and not seen.has(next):
		seen[next] = true
		next = next.blocker
	return next == vehicle


func _update_headlight_pool(player_pos: Vector3, delta: float) -> void:
	if _headlight_pool.is_empty():
		return
	if not is_instance_valid(player):
		for spot in _headlight_pool:
			spot.visible = false
		return
	_hl_refresh_accum -= delta
	if _hl_refresh_accum <= 0.0:
		_hl_refresh_accum = 0.16
		_hl_assigned.clear()
		var best_d2: Array[float] = []
		for vehicle in _vehicles:
			var d2 := vehicle.cached_pos.distance_squared_to(player_pos)
			if d2 >= 160.0 * 160.0:
				continue
			var insert_at := _hl_assigned.size()
			for j in _hl_assigned.size():
				if d2 < best_d2[j]:
					insert_at = j
					break
			if insert_at < HEADLIGHT_POOL_SIZE:
				_hl_assigned.insert(insert_at, vehicle)
				best_d2.insert(insert_at, d2)
				if _hl_assigned.size() > HEADLIGHT_POOL_SIZE:
					_hl_assigned.pop_back()
					best_d2.pop_back()
	for i in _headlight_pool.size():
		var spot := _headlight_pool[i]
		var pair := i >> 1
		if pair < _hl_assigned.size() and is_instance_valid(_hl_assigned[pair].body) and _hl_assigned[pair].lamps != null:
			var v: Vehicle = _hl_assigned[pair]
			spot.visible = true
			spot.light_color = v.lamps.color
			spot.global_transform = v.body.global_transform * v.lamps.head_transform(-1.0 if i % 2 == 0 else 1.0)
		else:
			spot.visible = false


func _leg_length(road: Curve3D) -> float:
	return maxf(TURN_LENGTH + 4.0, road.get_baked_length() - 2.0 * LANE_OFFSET + TURN_LENGTH)


func _lane_point(road: Curve3D, distance: float, leg: float) -> Vector3:
	var phase := fposmod(distance, 2.0 * leg)
	var reverse := phase >= leg
	var along := fmod(phase, leg)
	var straight := maxf(1.0, leg - TURN_LENGTH)
	var s := LANE_OFFSET + minf(along, straight)
	if reverse:
		s = road.get_baked_length() - s
	var center := road.sample_baked(s)
	var forward := (road.sample_baked(s + 2.0) - road.sample_baked(s - 2.0)).normalized()
	if forward.length_squared() < 0.001:
		forward = Vector3.FORWARD
	if reverse:
		forward = -forward
	var right := forward.cross(Vector3.UP)
	if right.length_squared() < 0.001:
		right = Vector3.RIGHT
	else:
		right = right.normalized()
	var angle := maxf(0.0, along - straight) / LANE_OFFSET
	return center + LANE_OFFSET * (right * cos(angle) + forward * sin(angle))


func _place_vehicle(vehicle: Vehicle, delta: float, leg: float, animate_wheels: bool = true) -> void:
	if vehicle.trip != null:
		var spot := vehicle.trip.point(vehicle.distance)
		var way := vehicle.trip.heading(vehicle.distance)
		vehicle.body.transform = world.road_transform(Vector3(spot.x, 0.0, spot.y), Vector3(way.x, 0.0, way.y))
	else:
		var pos := _lane_point(vehicle.road, vehicle.distance, leg)
		var front := _lane_point(vehicle.road, vehicle.distance + 1.8, leg)
		var back := _lane_point(vehicle.road, vehicle.distance - 1.8, leg)
		vehicle.body.transform = world.road_transform(pos, front - back)
	if animate_wheels and delta > 0.0 and not vehicle.wheels.is_empty():
		vehicle.wheel_spin -= (vehicle.speed / maxf(0.15, vehicle.wheel_radius)) * delta
		var spin_basis := Basis(Vector3.RIGHT, vehicle.wheel_spin)
		for wheel in vehicle.wheels:
			wheel.basis = spin_basis
		for wheel in vehicle.distant:
			wheel.basis = spin_basis


func _make_real_vehicle(index: int, model_index: int, vehicle: Vehicle) -> Node3D:
	var body := Node3D.new()
	body.name = "TrafficVehicle_" + str(index + 1)
	body.top_level = true
	var spec: Dictionary = TRAFFIC_MODELS[model_index]
	var packed: PackedScene = _prefabs[model_index] if model_index < _prefabs.size() else null
	if packed != null:
		var visual := packed.instantiate()
		visual.name = "Visual"
		body.add_child(visual)
		_optimize_traffic_visual(visual, vehicle)
		vehicle.hull = MovingHull.new(visual)
		body.add_child(vehicle.hull)
		var bounds := vehicle.hull.get_child(0) as CollisionShape3D
		vehicle.front = bounds.shape.size.z / 2 - bounds.position.z
		vehicle.rear = bounds.shape.size.z / 2 + bounds.position.z
		var paint := 6 if spec.path.ends_with("kamaz_plow.glb") else (index / 2) % 6
		if spec in CARS or spec in SERVICES:
			TransportModel.finish(visual, paint, false)
		vehicle.lamps = VehicleLights.new(visual, spec.path)
		if spec in CARS or spec in SERVICES:
			var far := TransportModel.twin(spec.path, paint)
			body.add_child(far)
			vehicle.distant.assign(far.find_children("Wheel_*", "MeshInstance3D", true, false))
			vehicle.lamps.lenses(far, spec.path.get_file())
	# Floating VR AR tag visible within 95 m when Mikha wears his VR visor.
	var ar := Label3D.new()
	ar.name = "VrArTag"
	ar.text = String(spec.get("tag", spec.get("name", "ТРАФИК")))
	var height: float = spec.tag_y if spec.has("tag_y") else maxf(spec.roof.y, spec.height + spec["size"].y * 0.5) + 0.40
	ar.position = Vector3(0.0, height, 0.0)
	ar.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	ar.font_size = 34
	ar.pixel_size = 0.0085
	ar.modulate = Color("d8ecff")
	ar.outline_size = 5
	ar.outline_modulate = Color("060d18")
	ar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ar.visibility_range_end = 95.0
	ar.visible = vr_ar_visible
	body.add_child(ar)
	vehicle.ar_label = ar
	return body


func _optimize_traffic_visual(root: Node, vehicle: Vehicle) -> void:
	for child in root.get_children():
		if String(child.name) in STRIP_NODES:
			child.queue_free()
			continue
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = VISIBILITY_END_M
			if mi.name.begins_with("Wheel_"):
				vehicle.wheels.append(mi)
		_optimize_traffic_visual(child, vehicle)
