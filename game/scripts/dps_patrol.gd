class_name DpsPatrol
extends Node3D
## Radar ranges are horizontal. POI positions omit the terrain elevation.

signal speeding_ticket(post_name: String, speed_kmh: float, fine: int)
signal sleeper_ticket(post_name: String, fine: int)
signal contraband_scanned(post_name: String, passed_corridor: bool, fine: int)

const POST_IDS := ["dam_dps_post", "kpp_lakhta", "kpp_strelna"]
const FLASH_DURATION := 4.0
const CAMERA_FINE := 250

var world: WorldBuilder = null
var player: TruckController = null
var economy: EconomyState = null
var speed_limit_kmh: float = 65.0
var radar_radius_m: float = 65.0
var fine_rubles: int = 350
var sleeper_fine: int = 500
var driver_asleep := false
var cooldown_sec: float = 45.0
var total_fines: int = 0
var ticket_count: int = 0
var sharynin_rep: int = 0
var konkin_rep: int = 0

var _cooldown: float = 0.0
var _scan_cooldown: float = 0.0
var _nearest_id: String = ""
var _strobe: OmniLight3D = null
var _flash_left: float = 0.0


func _physics_process(delta: float) -> void:
	check_speed(delta)


func nearest_radar_distance() -> float:
	_nearest_id = ""
	if not is_instance_valid(world) or not is_instance_valid(player):
		return INF
	var pos := player.global_position if player.is_inside_tree() else player.position
	pos.y = 0.0
	var nearest := INF
	for id: String in POST_IDS:
		if not world.pois.has(id):
			continue
		var distance := pos.distance_to(world.poi_position(id))
		if distance < nearest:
			nearest = distance
			_nearest_id = id
	return nearest


func camera_fine(speed: float) -> int:
	if speed <= speed_limit_kmh or economy == null:
		return 0
	var paid := clampi(floori(economy.rubles), 0, CAMERA_FINE)
	economy.rubles -= paid
	return paid


func check_speed(delta: float) -> bool:
	_cooldown = maxf(0.0, _cooldown - delta)
	if _flash_left > 0.0:
		_update_strobe(delta)
	if _cooldown > 0.0 or economy == null or not is_instance_valid(player):
		return false
	var horiz_speed := Vector2(player.linear_velocity.x, player.linear_velocity.z).length() * 3.6
	var measured_speed := maxf(horiz_speed, player.speed_kmh if player.linear_velocity.length_squared() < 0.01 else horiz_speed)
	var speeding := measured_speed > speed_limit_kmh
	if not speeding and not driver_asleep or nearest_radar_distance() > radar_radius_m:
		return false

	_cooldown = cooldown_sec
	var fine := fine_rubles if speeding else sleeper_fine
	economy.rubles = maxf(0.0, economy.rubles - fine)
	total_fines += fine
	ticket_count += 1
	_flash_at(post_position())
	var post := String(world.pois[_nearest_id].get("name", _nearest_id))
	if speeding:
		speeding_ticket.emit(post, measured_speed, fine)
	else:
		sleeper_ticket.emit(post, fine)
	return true


func post_position() -> Vector3:
	return world.dps_post_position if _nearest_id == "dam_dps_post" and world.dps_post_position != Vector3.ZERO else world.poi_position(_nearest_id)


func scan_radius() -> float:
	return 90.0 if konkin_rep <= CareerManager.HOSTILE_REP else 45.0


func contraband_fine() -> int:
	return 1350 if sharynin_rep <= CareerManager.HOSTILE_REP else 900


func check_contraband(delta: float, is_contraband: bool, has_top1_corridor: bool) -> Dictionary:
	_scan_cooldown = maxf(0.0, _scan_cooldown - delta)
	if not is_contraband or _scan_cooldown > 0.0 or nearest_radar_distance() > scan_radius():
		return {}
	if not has_top1_corridor and economy == null:
		return {}
	_scan_cooldown = 35.0
	var post_name := String(world.pois[_nearest_id].get("name", _nearest_id))
	var fine := 0 if has_top1_corridor else contraband_fine()
	if fine > 0:
		economy.rubles = maxf(0.0, economy.rubles - fine)
		_flash_at(post_position())
	contraband_scanned.emit(post_name, has_top1_corridor, fine)
	return {"caught": not has_top1_corridor, "passed_corridor": has_top1_corridor, "post": post_name, "fine": fine}


func _flash_at(pos: Vector3) -> void:
	if _strobe == null:
		_strobe = OmniLight3D.new()
		_strobe.name = "RadarStrobe"
		_strobe.top_level = true
		_strobe.omni_range = 22.0
		add_child(_strobe)
	pos.y = world.sample_height(pos.x, pos.z) + 3.2
	_strobe.position = pos
	_flash_left = FLASH_DURATION
	_update_strobe(0.0)


func _update_strobe(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	var phase := (FLASH_DURATION - _flash_left) * 5.0
	_strobe.visible = _flash_left > 0.0
	_strobe.light_color = Color(1.0, 0.035, 0.02) if int(phase) % 2 == 0 else Color(0.025, 0.17, 1.0)
	_strobe.light_energy = 12.0 if fmod(phase, 1.0) < 0.7 else 0.0
