class_name WeatherSystem
extends Node
## WeatherSystem cycles frozen Neva Bay between crisp frosty December night and
## heavy Arctic blizzard, modulating WorldBuilder fog/snow, AudioController
## wind intensity, EV cold battery drain, ice traction, and real thin-ice
## breakthrough bogging on heavy trucks.

const Parts := preload("res://scripts/parts.gd")
signal weather_changed(state_name: String, intensity: float)
signal thin_ice_entered
signal thin_ice_breakthrough(severity: float)

const CLEAR_DURATION_RANGE := Vector2(140.0, 220.0)
const BLIZZARD_DURATION_RANGE := Vector2(65.0, 110.0)

var blizzard_intensity: float = 0.0
var target_intensity: float = 0.0
var state_name: String = "ЯСНЫЙ МОРОЗ"
var thin_ice_sink_depth: float = 0.0

var _phase_timer: float = 150.0
var _is_blizzard: bool = false
var _rng := RandomNumberGenerator.new()
var _thin_ice_contact_grace: float = 0.0
var _breakthrough_announced: bool = false
var _last_applied_intensity: float = -1.0


func reset_hazards() -> void:
	thin_ice_sink_depth = 0.0
	_thin_ice_contact_grace = 0.0
	_breakthrough_announced = false


func _ready() -> void:
	_rng.seed = 203312
	_phase_timer = _rng.randf_range(CLEAR_DURATION_RANGE.x, CLEAR_DURATION_RANGE.y)


func set_blizzard(active: bool) -> void:
	var changed := (_is_blizzard != active)
	_is_blizzard = active
	target_intensity = 1.0 if active else 0.0
	state_name = "МЕТЕЛЬ · −18°C" if active else "ЯСНЫЙ МОРОЗ · −9°C"
	_phase_timer = _rng.randf_range(BLIZZARD_DURATION_RANGE.x, BLIZZARD_DURATION_RANGE.y) if active else _rng.randf_range(CLEAR_DURATION_RANGE.x, CLEAR_DURATION_RANGE.y)
	if changed:
		weather_changed.emit(state_name, target_intensity)


func step(delta: float, world: WorldBuilder, truck: TruckController, economy: EconomyState, has_aux_tank: bool = false, winch_pulling: bool = false) -> void:
	_phase_timer -= delta
	if _phase_timer <= 0.0:
		set_blizzard(not _is_blizzard)

	blizzard_intensity = move_toward(blizzard_intensity, target_intensity, delta * 0.14)
	_apply_world_visuals(world)
	_apply_cold_drain(delta, truck, economy, has_aux_tank)
	_apply_thin_ice_breakthrough(delta, truck, winch_pulling)


func is_blizzard() -> bool:
	return _is_blizzard or blizzard_intensity > 0.45


func grip_multiplier() -> float:
	# Blizzard frost/wind trims surface grip up to -18%.
	return 1.0 - 0.18 * blizzard_intensity


func _apply_world_visuals(world: WorldBuilder) -> void:
	if world == null:
		return
	if absf(blizzard_intensity - _last_applied_intensity) < 0.002:
		return
	_last_applied_intensity = blizzard_intensity
	world.winter_fog(blizzard_intensity)
	if world.snow != null and world.snow.process_material is ParticleProcessMaterial:
		var mat := world.snow.process_material as ParticleProcessMaterial
		mat.gravity = Vector3(lerpf(0.0, -9.5, blizzard_intensity), lerpf(-1.2, -3.4, blizzard_intensity), lerpf(0.0, 4.2, blizzard_intensity))
		mat.initial_velocity_min = lerpf(1.6, 7.5, blizzard_intensity)
		mat.initial_velocity_max = lerpf(3.6, 13.0, blizzard_intensity)
		world.snow.speed_scale = lerpf(1.0, 2.2, blizzard_intensity)


func _apply_cold_drain(delta: float, truck: TruckController, economy: EconomyState, has_aux_tank: bool) -> void:
	if truck == null or economy == null:
		return
	var aux := Parts.ratios({"aux_tank": int(has_aux_tank)})
	if truck.is_electric and blizzard_intensity > 0.1:
		# Cold Arctic blizzard drains EV battery noticeably faster without insulation upgrade.
		economy.fuel_pct = maxf(0.0, economy.fuel_pct - delta * 0.18 * blizzard_intensity * aux.cold)
	elif has_aux_tank and economy.fuel_pct > 0.0:
		# Auxiliary insulated tank/pack slightly offsets base fuel consumption.
		economy.fuel_pct = minf(100.0, economy.fuel_pct + delta * aux.recovery * truck.throttle_load)


func _apply_thin_ice_breakthrough(delta: float, truck: TruckController, winch_pulling: bool) -> void:
	if truck == null:
		reset_hazards()
		return
	var heavy := truck.mass > 2000.0
	var on_thin := truck.surface == "THIN_ICE"
	# Ignore brief contact loss and surface flapping at the edge of a patch.
	if on_thin and heavy and truck.has_wheel_contact:
		if _thin_ice_contact_grace <= 0.0 and not _breakthrough_announced:
			thin_ice_entered.emit()
		_thin_ice_contact_grace = 0.8
	else:
		_thin_ice_contact_grace = maxf(0.0, _thin_ice_contact_grace - delta)
	if on_thin and heavy and truck.speed_kmh < 42.0:
		if winch_pulling:
			# Actively reeling a tensioned winch pulls the truck out proportionally.
			thin_ice_sink_depth = maxf(0.0, thin_ice_sink_depth - delta * 0.45)
			var reduced_drag := -truck.linear_velocity * (truck.mass * (0.4 + 0.8 * thin_ice_sink_depth))
			truck.apply_central_force(Vector3(reduced_drag.x, 0.0, reduced_drag.z))
		else:
			thin_ice_sink_depth = minf(1.0, thin_ice_sink_depth + delta * 0.38)
			var bog_drag := -truck.linear_velocity * (truck.mass * (1.2 + 2.6 * thin_ice_sink_depth))
			truck.apply_central_force(Vector3(bog_drag.x, 0.0, bog_drag.z))
			if thin_ice_sink_depth > 0.55 and not _breakthrough_announced and truck.has_wheel_contact:
				_breakthrough_announced = true
				thin_ice_breakthrough.emit(thin_ice_sink_depth)
	else:
		thin_ice_sink_depth = maxf(0.0, thin_ice_sink_depth - delta * 0.65)
	if thin_ice_sink_depth < 0.18:
		_breakthrough_announced = false
