class_name RivalEvents
extends Node3D
## RivalEvents spawns the 4 canonical competing ТК trucks (Дмитрий Шарынин,
## Максим Карпыза, Никита Конкин, Прекрасная Галина) with VR AR overhead badges
## above their cabs, tracks live map positions, and runs interactive roadside
## SOS rescue events ("застрял в сугробе / подбрось солярки" -> press E nearby
## to help and earn reputation + ruble bonus!).

signal sos_announced(rival_id: String, driver_name: String, company: String, pos: Vector3, prompt: String)
signal sos_expired(rival_id: String)
signal rival_rammed(rival_id: String, driver_name: String)
signal sos_completed(rival_id: String, driver_name: String, rep_gain: int, reward: int)

const LANE_M := 2.4
const SHOULDER_M := 3.8
const RIVAL_SPECS: Array[Dictionary] = [
	{
		"id": "sharynin", "driver": "Дмитрий Шарынин", "company": "ТК «И-Инвестиция»",
		"model": "res://assets/models/vehicles/kamaz_54901.glb", "home_poi": "kronstadt",
		"patrol_poi": "dam_dps_post", "color": Color("58dcff"),
		"sos_text": "Миха, встал на обочине у дамбы — воздух травит! Подъедь, жми E, выручи с ресивером!",
	},
	{
		"id": "karpyza", "driver": "Максим Карпыза", "company": "ТК «Дорама-Экспресс»",
		"model": "res://assets/models/vehicles/ford_etransit_ev.glb", "home_poi": "zelenogorsk",
		"patrol_poi": "gsk_u_deda", "color": Color("ff92d0"),
		"sos_text": "Миха, электрофургон на морозе просел у сосен! Кинь заряд на E — дорамы стынут!",
	},
	{
		"id": "konkin", "driver": "Никита Конкин", "company": "Радиотехник · ТК «Бэкап-Транс»",
		"model": "res://assets/models/vehicles/ural_4320.glb", "home_poi": "bronka",
		"patrol_poi": "peterhof", "color": Color("b88eff"),
		"sos_text": "Бронка, радиотехник на связи — вез осциллограф и блок ретранслятора, просел в сугроб и питание сдохло! Дёрни тросом на E!",
	},
	{
		"id": "galina", "driver": "Прекрасная Галина", "company": "ТК «Аврора-Транс»",
		"model": "res://assets/models/vehicles/uaz_452.glb", "home_poi": "gsk_u_deda",
		"patrol_poi": "sestroretsk_azs", "color": Color("ff8fb8"),
		"sos_text": "Миха, выручай — солярка закончилась в километре от гаража. Подъедь, нажми E, плесни канистру — в долгу не останусь.",
	},
]

const VehicleLights := preload("res://scripts/vehicle_lights.gd")
const LanePath := preload("res://scripts/lane_path.gd")
const Headway := preload("res://scripts/headway.gd")
const FUEL_SOS := ["karpyza", "galina"]
const FUEL_TO_HELP := 10.0
const SHARED_FUEL := 5.0
const SOS_FIRST_S := 240.0
const SOS_MIN_S := 420.0
const SOS_MAX_S := 660.0
const SOS_LIFETIME_S := 240.0
const SOS_NEAR_M := 2500.0
const SOS_LEAVE_M := 4000.0
const SOS_RETRY_S := 30.0
const SOS_LABEL_RANGE_M := 120.0
const AR_LABEL_RANGE_M := 360.0
const SOS_BEACON_RANGE_M := 400.0
const STRIP_NODES := ["Cabin", "Instruments", "SteeringWheel", "Handlebar", "OborbotPad", "Oborbot", "Michael"]


class RivalUnit:
	var shoulder_m := 0.0
	var patience := preload("res://scripts/patience.gd").new()
	var id: String
	var driver: String
	var company: String
	var color: Color
	var sos_text: String
	var body: Node3D
	var ar_label: Label3D
	var beacon: MeshInstance3D
	var road: Curve3D
	var trip: LanePath = null
	var destination := ""
	var distance: float = 0.0
	var cruise_mps: float = 16.0
	var is_sos: bool = false
	var hull: MovingHull
	var speed: float = 0.0
	var grudge_left: float = 0.0


var world: WorldBuilder = null
var player: TruckController = null
var vr_ar_visible: bool = true

var busy := func() -> Array: return []
var strangers := func() -> Array: return []

var _headway := Headway.new()

var _units: Array[RivalUnit] = []
var _sos_timer: float = SOS_FIRST_S
var _sos_elapsed: float = 0.0
var _active_sos: RivalUnit = null
var _next_sos_idx: int = 3 # Start near Sestroretsk/GSK (Прекрасная Галина) so players discover it quickly!
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator = null) -> void:
	_rng = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		_rng.randomize()


func build_rivals(target_world: WorldBuilder) -> void:
	world = target_world
	if world == null or not _units.is_empty():
		return
	# Collect real road curves inside DEM bounds so rivals drive on actual roads (never across ice/buildings).
	var roads: Array[Curve3D] = []
	for data: Dictionary in world.get_map_roads():
		var kind := String(data.get("kind", ""))
		var pts: Array = data.get("pts", [])
		if kind not in ["highway", "dam", "secondary"] or pts.size() < 4:
			continue
		var curve := Curve3D.new()
		curve.bake_interval = 4.0
		var ok := true
		for p: Array in pts:
			var px := float(p[0])
			var pz := float(p[2])
			if px < world.terrain_x_min + 35.0 or px > world.terrain_x_max - 35.0 or pz < world.terrain_z_min + 35.0 or pz > world.terrain_z_max - 35.0 or world.is_city(Vector3(px, 0.0, pz)):
				ok = false
				break
			curve.add_point(Vector3(px, 0.0, pz))
		if ok and curve.get_baked_length() >= 180.0:
			roads.append(curve)

	for idx in RIVAL_SPECS.size():
		var spec: Dictionary = RIVAL_SPECS[idx]
		var hub := world.poi_position(String(spec.home_poi)) if world.pois.has(spec.home_poi) else Vector3.ZERO
		var unit := RivalUnit.new()
		unit.id = String(spec.id)
		unit.driver = String(spec.driver)
		unit.company = String(spec.company)
		unit.color = spec.color as Color
		unit.sos_text = String(spec.sos_text)
		unit.cruise_mps = 14.5 + 1.8 * float(idx)
		unit.road = _pick_nearest_road(roads, hub)
		if unit.road == null:
			var fallback := Curve3D.new()
			fallback.add_point(Vector3(hub.x, 0.0, hub.z))
			fallback.add_point(Vector3(hub.x + 220.0, 0.0, hub.z))
			unit.road = fallback
		unit.speed = unit.cruise_mps
		unit.distance = 0.25 * unit.road.get_baked_length()
		unit.body = _spawn_visual(spec, unit)
		add_child(unit.body)
		_units.append(unit)
		_place_unit(unit)


func _pick_nearest_road(roads: Array[Curve3D], hub: Vector3) -> Curve3D:
	if roads.is_empty():
		return null
	var best_idx := 0
	var best_sq := INF
	for i in roads.size():
		var d2 := roads[i].get_closest_point(Vector3(hub.x, 0.0, hub.z)).distance_squared_to(Vector3(hub.x, 0.0, hub.z))
		if d2 < best_sq:
			best_sq = d2
			best_idx = i
	return roads.pop_at(best_idx)


func set_vr_ar_visible(enabled: bool) -> void:
	vr_ar_visible = enabled
	for u in _units:
		if is_instance_valid(u.ar_label):
			u.ar_label.visible = enabled


func trigger_sos(index: int = -1) -> bool:
	if _units.is_empty() or _active_sos != null:
		return false
	var idx := index if index >= 0 and index < _units.size() else _next_free()
	if idx < 0:
		_sos_timer = SOS_RETRY_S
		return false
	return _claim(idx)


func _claim(index: int) -> bool:
	if index < 0 or index >= _units.size() or _active_sos != null:
		return false
	_next_sos_idx = index + 1
	var unit := _units[index]
	unit.is_sos = true
	_active_sos = unit
	_sos_elapsed = 0.0
	if is_instance_valid(unit.beacon):
		unit.beacon.visible = true
	_refresh_label(unit)
	sos_announced.emit(unit.id, unit.driver, unit.company, unit.body.global_position, unit.sos_text)
	return true


func stranded_id() -> String:
	return _active_sos.id if _active_sos != null else ""


func recover(id: String) -> bool:
	if stranded_id() != id or id.is_empty():
		return false
	_release()
	return true


func needs_more_fuel(economy: EconomyState) -> bool:
	return _active_sos != null and _active_sos.id in FUEL_SOS and economy != null and economy.fuel_pct < FUEL_TO_HELP


func _next_free() -> int:
	var taken: Array = busy.call()
	for step in _units.size():
		var idx := (_next_sos_idx + step) % _units.size()
		if _units[idx].id not in taken:
			return idx
	return -1


func _next_near_free() -> int:
	var taken: Array = busy.call()
	for step in _units.size():
		var idx := (_next_sos_idx + step) % _units.size()
		var unit := _units[idx]
		if unit.id not in taken and _near_player(unit):
			return idx
	return -1


func _near_player(unit: RivalUnit) -> bool:
	if not is_instance_valid(player) or not is_instance_valid(unit.body):
		return true
	var offset := unit.body.global_position - player.global_position
	return Vector2(offset.x, offset.z).length() <= SOS_NEAR_M


func _release() -> RivalUnit:
	var unit := _active_sos
	unit.is_sos = false
	_active_sos = null
	_sos_elapsed = 0.0
	_sos_timer = _rng.randf_range(SOS_MIN_S, SOS_MAX_S)
	if is_instance_valid(unit.beacon):
		unit.beacon.visible = false
	_refresh_label(unit)
	return unit


func nearby_driver(truck_pos: Vector3) -> String:
	if _active_sos == null or not is_instance_valid(_active_sos.body):
		return ""
	var offset := _active_sos.body.global_position - truck_pos
	return _active_sos.driver if Vector2(offset.x, offset.z).length() <= 36.0 else ""


func try_help_nearest(truck_pos: Vector3, economy: EconomyState, story: StoryDirector) -> Dictionary:
	if nearby_driver(truck_pos).is_empty() or needs_more_fuel(economy):
		return {}
	var helped := _release()
	var rep_gain := 15
	var reward := 850
	if economy != null:
		economy.rubles += reward
		if helped.id in FUEL_SOS:
			economy.fuel_pct -= SHARED_FUEL
	if story != null:
		story.add_reputation(helped.id, rep_gain)
	sos_completed.emit(helped.id, helped.driver, rep_gain, reward)
	return {"id": helped.id, "driver": helped.driver, "rep_gain": rep_gain, "reward": reward}


func get_active_sos_info() -> Dictionary:
	if _active_sos == null or not is_instance_valid(_active_sos.body):
		return {}
	return {
		"id": _active_sos.id,
		"driver": _active_sos.driver,
		"company": _active_sos.company,
		"pos": _active_sos.body.global_position,
	}


func get_rival_markers() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u in _units:
		if is_instance_valid(u.body):
			out.append({
				"id": u.id,
				"driver": u.driver,
				"company": u.company,
				"pos": u.body.global_position,
				"color": u.color,
				"is_sos": u.is_sos,
				"destination": u.destination,
			})
	return out


func bodies() -> Array:
	return _units.map(func(u: RivalUnit) -> Node3D: return u.body)


func fleet() -> Array[RivalUnit]:
	return _units


func rival_count() -> int:
	return _units.size()


func step(delta: float, allowed: bool) -> void:
	if _units.is_empty():
		return
	_step_sos(delta, allowed)
	if world == null:
		return
	var touched := player.get_colliding_bodies() if is_instance_valid(player) else []
	var outsiders: Array = strangers.call()
	var couriers := world.courier_positions()
	for u in _units:
		u.grudge_left = maxf(0.0, u.grudge_left - delta)
		var rammed := u.hull in touched
		if rammed and u.grudge_left <= 0.0:
			u.grudge_left = 8.0
			rival_rammed.emit(u.id, u.driver)
		var parked := move_toward(u.shoulder_m, SHOULDER_M if u.is_sos else 0.0, 1.6 * delta)
		if parked != u.shoulder_m:
			u.shoulder_m = parked
			_place_unit(u)
		if not u.is_sos and (u.road != null or u.trip != null):
			var blocked := 0.0 if rammed else _room_ahead(u)
			var room := minf(world.rover_room(u.body, couriers), minf(blocked, _headway.room(u.body, outsiders)))
			var pace := u.cruise_mps
			if u.trip != null:
				var left := u.trip.length() - u.distance
				pace = minf(minf(pace, u.trip.pace(u.distance)), sqrt(9.0 + 10.0 * left)) if left > 0.0 else 0.0
			u.speed = move_toward(u.speed, pace if blocked > 14.0 and room > 3.0 else 0.0, 12.0 * delta)
			var step := minf(u.speed * delta, room) - u.patience.retreat(delta, blocked < 1.0 and u.speed < 0.1)
			if u.trip != null:
				u.distance = clampf(u.distance + step, 0.0, u.trip.length())
			else:
				u.distance = fposmod(u.distance + step, 2.0 * maxf(20.0, u.road.get_baked_length() - 12.0))
			_place_unit(u)


func _step_sos(delta: float, allowed: bool) -> void:
	if _active_sos == null:
		if not allowed:
			return
		_sos_timer -= delta
		if _sos_timer <= 0.0:
			if not _claim(_next_near_free()):
				_sos_timer = SOS_RETRY_S
		return
	_sos_elapsed += delta
	var away := false
	if is_instance_valid(player) and is_instance_valid(_active_sos.body):
		var offset := _active_sos.body.global_position - player.global_position
		away = Vector2(offset.x, offset.z).length() > SOS_LEAVE_M
	if _sos_elapsed < SOS_LIFETIME_S and not away:
		return
	var id := _active_sos.id
	sos_expired.emit(id)
	if _active_sos != null:
		_release()


func _room_ahead(u: RivalUnit) -> float:
	if not is_instance_valid(player):
		return INF
	var offset := player.global_position - u.body.global_position
	var ahead := -offset.dot(u.body.global_basis.z)
	if ahead <= 0.0 or ahead > 32.0 or absf(offset.dot(u.body.global_basis.x)) > 3.0:
		return INF
	return maxf(0.0, ahead - 8.0)


func _place_unit(u: RivalUnit) -> void:
	if u.trip != null:
		var spot := u.trip.point(u.distance)
		var way := u.trip.heading(u.distance)
		u.body.transform = world.road_transform(Vector3(spot.x - way.y * u.shoulder_m, 0.0, spot.y + way.x * u.shoulder_m), Vector3(way.x, 0.0, way.y))
		return
	if u.road == null:
		return
	var leg := maxf(20.0, u.road.get_baked_length() - 12.0)
	var reverse := u.distance >= leg
	var s := 6.0 + (fmod(u.distance, leg) if not reverse else (leg - fmod(u.distance, leg)))
	var center := u.road.sample_baked(s)
	var fwd := (u.road.sample_baked(s + 2.5) - u.road.sample_baked(s - 2.5))
	fwd.y = 0.0
	if fwd.length_squared() < 0.001:
		fwd = Vector3.FORWARD
	else:
		fwd = fwd.normalized()
	if reverse:
		fwd = -fwd
	var right := fwd.cross(Vector3.UP).normalized()
	var pos := center + right * (LANE_M + u.shoulder_m)
	u.body.transform = world.road_transform(pos, fwd)


func _spawn_visual(spec: Dictionary, unit: RivalUnit) -> Node3D:
	var body := Node3D.new()
	body.name = "Rival_" + String(spec.id)
	body.top_level = true
	var packed := load(String(spec.model)) as PackedScene
	if packed != null:
		var vis := packed.instantiate()
		vis.name = "Visual"
		body.add_child(vis)
		_strip_interior(vis)
		unit.hull = MovingHull.new(vis)
		body.add_child(unit.hull)
		VehicleLights.new(vis, spec.model)

	# Floating VR AR overhead tag visible through Mikha's VR visor.
	var lbl := Label3D.new()
	lbl.name = "VrArBadge"
	lbl.position = Vector3(0.0, 4.5, 0.0)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.font_size = 44
	lbl.pixel_size = 0.011
	lbl.modulate = unit.color
	lbl.outline_size = 6
	lbl.outline_modulate = Color("060c14")
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.visibility_range_end = AR_LABEL_RANGE_M
	lbl.visible = vr_ar_visible
	body.add_child(lbl)
	unit.ar_label = lbl

	# Orange hazard SOS beacon visible when stranded.
	var beacon := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.45
	sph.height = 0.9
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color("ff3b1f")
	bmat.emission_enabled = true
	bmat.emission = Color("ff3218")
	bmat.emission_energy_multiplier = 4.5
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sph.material = bmat
	beacon.mesh = sph
	beacon.position = Vector3(0.0, 3.6, 0.0)
	beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.visibility_range_end = SOS_BEACON_RANGE_M
	beacon.visible = false
	body.add_child(beacon)
	unit.beacon = beacon

	_refresh_label(unit)
	return body


func _refresh_label(u: RivalUnit) -> void:
	if not is_instance_valid(u.ar_label):
		return
	u.ar_label.visibility_range_end = SOS_LABEL_RANGE_M if u.is_sos else AR_LABEL_RANGE_M
	if u.is_sos:
		u.ar_label.text = "[SOS]\n%s · %s" % [u.driver, u.company]
		u.ar_label.modulate = Color("ff5838")
	else:
		u.ar_label.text = "%s\n%s" % [u.driver, u.company]
		u.ar_label.modulate = u.color


func _strip_interior(root: Node) -> void:
	for child in root.get_children():
		if String(child.name) in STRIP_NODES:
			child.queue_free()
			continue
		if child is MeshInstance3D:
			var mi := child as MeshInstance3D
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 440.0
		_strip_interior(child)
