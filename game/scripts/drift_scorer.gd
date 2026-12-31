class_name DriftScorer
extends RefCounted
## Tracks Oborbot's 8-platform live multistream hype: winter drift chains,
## high-speed runs (>= 90 km/h), close traffic overtakes, crash busts,
## viewer counts, ruble donations and automatic Oborbot token recharges.

signal drift_banked(points: int, rubles_bonus: int, combo: float, is_record: bool)
signal stream_banked(points: int, rubles_bonus: int, tokens_bonus: float, combo: float, is_record: bool, viewers: int)
signal near_miss_scored(points: int, combo: float)
signal drift_busted(lost_points: int)

const PLATFORMS: Array[String] = [
	"Twitch-120", "YouTube-Залив", "VK Видео", "Boosty-2033",
	"RuTube-Лёд", "GoodGame", "Trovo-Балтика", "ТГ-Трансляция",
]
const MIN_SPEED_KMH := 20.0
const HIGH_SPEED_KMH := 75.0
const NEAR_MISS_SPEED_KMH := 55.0
const NEAR_MISS_DIST_M := 6.5
const NEAR_MISS_POINTS := 180.0
const MIN_ANGLE_DEG := 11.0
const CHAIN_GRACE_S := 2.4
const MIN_BANK_POINTS := 50
const MAX_RUBLES_PER_BANK := 350
const MAX_TOKENS_PER_BANK := 22.0
const MAX_DRIFT_TOKENS := 6.0
const BUST_JOLT_THRESHOLD := 9.0

var recharge := Callable()
var live_points: float = 0.0
var combo_mult: float = 1.0
var chain_ttl: float = 0.0
var total_points: int = 0
var best_drift: int = 0
var total_tokens_earned: float = 0.0
var near_miss_count: int = 0
var oborbot_online: bool = true
var stream_mode_bonus: bool = false
var active_platforms: int = PLATFORMS.size()
var viewers: int = 48
var live_mode_label: String = ""
var last_event_text: String = ""
var last_event_positive: bool = true
var last_event_ttl: float = 0.0

var _last_dir_sign: int = 0
var _transition_cooldown: float = 0.0
var _near_miss_cooldown: float = 0.0
var _active_drift_time: float = 0.0
var _high_speed_time: float = 0.0
var _smooth_viewers: float = 48.0


func platform_count() -> int:
	return PLATFORMS.size()


func step(delta: float, is_drifting: bool, angle_deg: float, speed_kmh: float, surface: String, hard_jolt: float, oborbot_on: bool = true, stream_mode: bool = false) -> void:
	oborbot_online = oborbot_on
	stream_mode_bonus = stream_mode
	active_platforms = PLATFORMS.size() if oborbot_online else 0

	if last_event_ttl > 0.0:
		last_event_ttl = maxf(0.0, last_event_ttl - delta)
	if _transition_cooldown > 0.0:
		_transition_cooldown = maxf(0.0, _transition_cooldown - delta)
	if _near_miss_cooldown > 0.0:
		_near_miss_cooldown = maxf(0.0, _near_miss_cooldown - delta)

	if not oborbot_online:
		_smooth_viewers = lerpf(_smooth_viewers, 0.0, 1.0 - exp(-delta * 6.0))
		viewers = int(round(_smooth_viewers))
		if live_points > 0.0:
			_reset_live()
		return

	if hard_jolt > BUST_JOLT_THRESHOLD and live_points >= MIN_BANK_POINTS:
		bust_chain()
		_update_viewers(delta, speed_kmh)
		return

	var stream_mult := 1.15 if stream_mode_bonus else 1.0
	var abs_angle := absf(angle_deg)
	var drift_scoring := is_drifting and speed_kmh >= MIN_SPEED_KMH and abs_angle >= MIN_ANGLE_DEG
	var speed_scoring := speed_kmh >= HIGH_SPEED_KMH

	if drift_scoring:
		var dir_sign := 1 if angle_deg > 0.0 else -1
		if _last_dir_sign != 0 and dir_sign != _last_dir_sign and _transition_cooldown <= 0.0 and live_points >= 40.0:
			combo_mult = minf(3.0, combo_mult + 0.5)
			_transition_cooldown = 1.1
		_last_dir_sign = dir_sign
		_active_drift_time += delta
		if _active_drift_time >= 2.2 and combo_mult < 3.0:
			_active_drift_time = 0.0
			combo_mult = minf(3.0, combo_mult + 0.25)
		var surf_mult := 1.25 if surface in ["OPEN_ICE", "THIN_ICE"] else (1.15 if surface in ["SNOW", "SNOWDRIFT"] else 1.0)
		var rate := (abs_angle - 8.0) * (speed_kmh / 28.0) * surf_mult * 7.5 * combo_mult * stream_mult
		live_points += rate * delta
		chain_ttl = CHAIN_GRACE_S

	if speed_scoring:
		_high_speed_time += delta
		if _high_speed_time >= 3.2 and combo_mult < 3.0:
			_high_speed_time = 0.0
			combo_mult = minf(3.0, combo_mult + 0.25)
		var over := speed_kmh - (HIGH_SPEED_KMH - 12.0)
		var surf_speed_mult := 1.25 if surface in ["OPEN_ICE", "THIN_ICE"] else 1.0
		live_points += over * 2.6 * surf_speed_mult * combo_mult * stream_mult * delta
		chain_ttl = CHAIN_GRACE_S
	else:
		_high_speed_time = maxf(0.0, _high_speed_time - delta)

	if drift_scoring and speed_scoring:
		live_mode_label = "ДРИФТ + СКОРОСТЬ"
	elif drift_scoring:
		live_mode_label = "ДРИФТ %d°" % int(round(abs_angle))
	elif speed_scoring:
		live_mode_label = "СКОРОСТЬ %d" % int(round(speed_kmh))
	elif live_points > 0.0:
		chain_ttl -= delta
		if chain_ttl <= 0.0:
			bank_chain()
	else:
		live_mode_label = ""

	_update_viewers(delta, speed_kmh)


func can_overtake(speed_kmh: float) -> bool:
	return oborbot_online and speed_kmh >= NEAR_MISS_SPEED_KMH and _near_miss_cooldown <= 0.0


func check_near_miss(truck_pos: Vector3, speed_kmh: float, traffic_positions: Array[Vector3]) -> bool:
	if not can_overtake(speed_kmh):
		return false
	for other in traffic_positions:
		var d := Vector2(other.x - truck_pos.x, other.z - truck_pos.z).length()
		if d > 3.3 and d <= NEAR_MISS_DIST_M:
			_near_miss_cooldown = 1.8
			near_miss_count += 1
			combo_mult = minf(3.0, combo_mult + 0.5)
			var stream_mult := 1.15 if stream_mode_bonus else 1.0
			var gain := NEAR_MISS_POINTS * combo_mult * stream_mult
			live_points += gain
			chain_ttl = CHAIN_GRACE_S
			live_mode_label = "ОБГОН!"
			near_miss_scored.emit(int(round(gain)), combo_mult)
			return true
	return false


func bank_chain() -> int:
	var pts := int(round(live_points))
	var final_combo := combo_mult
	var peak_viewers := viewers
	var drift := _last_dir_sign != 0
	_reset_live()
	if pts < MIN_BANK_POINTS:
		return 0
	total_points += pts
	var is_record := pts > best_drift
	if is_record:
		best_drift = pts
	var rubles := clampi(int(round(float(pts) * 0.08)), 5, MAX_RUBLES_PER_BANK)
	var tokens := minf(pts * 0.002, MAX_DRIFT_TOKENS) if drift else clampf(pts * 0.0048, 1.0, MAX_TOKENS_PER_BANK)
	if recharge.is_valid():
		tokens = recharge.call(tokens)
	total_tokens_earned += tokens
	last_event_positive = true
	last_event_text = "+%d ХАЙП · +%d ₽%s" % [pts, rubles, " ★ РЕКОРД!" if is_record else ""]
	last_event_ttl = 3.5
	drift_banked.emit(pts, rubles, final_combo, is_record)
	stream_banked.emit(pts, rubles, tokens, final_combo, is_record, peak_viewers)
	return pts


func bust_chain() -> int:
	var lost := int(round(live_points))
	_reset_live()
	if lost < MIN_BANK_POINTS:
		return 0
	last_event_positive = false
	last_event_text = "СРЫВ ЭФИРА (−%d ХАЙП)" % lost
	last_event_ttl = 2.8
	drift_busted.emit(lost)
	return lost


func _update_viewers(delta: float, speed_kmh: float) -> void:
	var base := 48.0 + minf(float(total_points) * 0.015, 220.0)
	var hype := live_points * 0.65 + (combo_mult - 1.0) * 180.0 + maxf(0.0, speed_kmh - 60.0) * 1.4
	var target := clampf((base + hype) * (1.15 if stream_mode_bonus else 1.0), 24.0, 4800.0)
	_smooth_viewers = lerpf(_smooth_viewers, target, 1.0 - exp(-delta * 3.5))
	viewers = int(round(_smooth_viewers))


func _reset_live() -> void:
	live_points = 0.0
	combo_mult = 1.0
	chain_ttl = 0.0
	live_mode_label = ""
	_last_dir_sign = 0
	_active_drift_time = 0.0
	_high_speed_time = 0.0


func to_save_dict() -> Dictionary:
	return {
		"total_points": total_points,
		"best_drift": best_drift,
		"total_tokens_earned": total_tokens_earned,
		"near_miss_count": near_miss_count,
	}


func from_save_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	total_points = maxi(0, int(data.get("total_points", 0)))
	best_drift = maxi(0, int(data.get("best_drift", 0)))
	total_tokens_earned = maxf(0.0, float(data.get("total_tokens_earned", 0.0)))
	near_miss_count = maxi(0, int(data.get("near_miss_count", 0)))
	_reset_live()
