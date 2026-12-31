class_name OborbotScreen
extends RefCounted
## Drives Oborbot's animated 56x42 CRT phosphor screen: core moods, reactive
## event sub-emotions, natural blinking, eye saccades, roach tracking, talking
## mouth cadence, and CRT power collapse/warm-up transitions.

const SHADER := preload("res://scripts/oborbot_screen.gdshader")

const MOOD_Q4 := "glitch_q4"
const MOOD_OVERHEAT := "overheat"
const MOOD_HAPPY := "happy"

const EMO_ONLINE := "online"
const EMO_HAPPY := "happy"
const EMO_OVERHEAT := "overheat"
const EMO_Q4 := "glitch_q4"
const EMO_ALERT := "alert"
const EMO_SMUG := "smug"
const EMO_SLEEPY := "sleepy"
const EMO_FOCUSED := "focused"
const EMO_OFF := "off"

const EMOTION_IDS := {
	EMO_ONLINE: 0,
	EMO_HAPPY: 1,
	EMO_OVERHEAT: 2,
	EMO_Q4: 3,
	EMO_ALERT: 4,
	EMO_SMUG: 5,
	EMO_SLEEPY: 6,
	EMO_FOCUSED: 7,
	EMO_OFF: 0,
}

const ALERT_EVENTS: Array[String] = [
	"rollaway", "thin_ice", "thin_ice_crack", "thin_ice_sink",
	"fuel_empty", "fuel_low", "snowdrift", "deep_snow", "deep_snow_electric",
	"dps_fine", "dps_sleeper", "rover_hit", "kpp_closed",
	"autopilot_ditch", "autopilot_jammed", "autopilot_lost", "autopilot_post",
	"autopilot_tired", "autopilot_elsewhere",
]

const SMUG_EVENTS: Array[String] = [
	"idle_sarcasm", "watchdog_reboot", "power_on", "stream_off",
	"quiet_off", "autopilot_on", "autopilot_arrived", "autopilot_skill",
	"trailer_unhitched", "winch_detached",
]

const HAPPY_EVENTS: Array[String] = [
	"refuel_happy", "contract_completed", "zsd_open",
	"trailer_hitched", "winch_attached",
]

const GLITCH_EVENTS: Array[String] = [
	"q4_glitch", "q4_phantom", "autopilot_q4",
	"boris_shortcut", "boris_gsk_u_deda", "boris_zelenogorsk",
	"boris_kronstadt", "boris_bronka", "boris_peterhof",
]

var _material: ShaderMaterial = null
var _base_energy: float = 3.4
var _anim_time: float = 0.0
var _power_level: float = 1.0
var _active_emotion: String = EMO_ONLINE
var _override_emotion: String = ""
var _override_ttl: float = 0.0
var _glitch_surge: float = 0.0

var _blink_timer: float = 1.8
var _blink_progress: float = 0.0
var _blink_active: bool = false
var _double_blink_queued: bool = false
var _wink_side: int = 0
var _blink_lr: Vector2 = Vector2.ZERO

var _gaze_current: Vector2 = Vector2.ZERO
var _gaze_target: Vector2 = Vector2.ZERO
var _saccade_timer: float = 1.1
var _brow_current: Vector2 = Vector2.ZERO

var _speak_ttl: float = 0.0
var _speak_clock: float = 0.0
var _mouth_open: float = 0.0
var _mouth_width: float = 1.0
var _glitch_intensity: float = 0.0
var _heat_pulse: float = 0.0

var _rng := RandomNumberGenerator.new()


func _init(seed_value: int = 2033) -> void:
	_rng.seed = seed_value


func bind(screen_mesh: MeshInstance3D, base_energy: float = 3.4) -> void:
	_base_energy = maxf(base_energy, 2.8)
	if screen_mesh == null:
		return
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	screen_mesh.material_override = _material
	_push_uniforms()


func sync_power(powered: bool, instant: bool = false) -> void:
	if instant:
		_power_level = 1.0 if powered else 0.0
	if not powered:
		_override_emotion = ""
		_override_ttl = 0.0
		_speak_ttl = 0.0
		_mouth_open = 0.0
	elif _power_level < 0.2:
		_trigger_blink(false)
	_push_uniforms()


func react_to_event(key: String, speech_duration: float = 0.0) -> void:
	if speech_duration > 0.0:
		start_speaking(speech_duration)
	if key in ALERT_EVENTS:
		_set_override(EMO_ALERT, 3.6)
		_trigger_blink(false)
	elif key in SMUG_EVENTS:
		_set_override(EMO_SMUG, 3.8)
	elif key in HAPPY_EVENTS:
		_set_override(EMO_HAPPY, 3.2)
		_wink_side = 1
		_trigger_blink(false)
	elif key in GLITCH_EVENTS:
		_glitch_surge = 1.0


func clear_override() -> void:
	_override_emotion = ""
	_override_ttl = 0.0


func start_speaking(duration: float) -> void:
	_speak_ttl = maxf(_speak_ttl, duration)


func step(
	delta: float,
	powered: bool,
	core_mood: String,
	quiet: bool,
	at_wheel: bool,
	roach_attention: float = 0.0,
	roach_x: float = 0.0
) -> void:
	_anim_time += delta
	var target_power := 1.0 if powered else 0.0
	var power_rate := 2.4 if powered else 3.2
	_power_level = move_toward(_power_level, target_power, delta * power_rate)

	if _override_ttl > 0.0:
		_override_ttl = maxf(0.0, _override_ttl - delta)
		if _override_ttl <= 0.0:
			_override_emotion = ""
	if _glitch_surge > 0.0:
		_glitch_surge = maxf(0.0, _glitch_surge - delta * 0.45)

	var next_emotion := _resolve_emotion(powered, core_mood, quiet, at_wheel)
	if next_emotion != _active_emotion:
		_active_emotion = next_emotion
		if powered and _active_emotion != EMO_OFF:
			_trigger_blink(false)

	_step_blink(delta, powered)
	_step_gaze_and_brows(delta, powered, at_wheel, roach_attention, roach_x)
	_step_mouth(delta, powered)
	_step_intensities(powered)
	_push_uniforms()


func active_emotion() -> String:
	return _active_emotion


func power_level() -> float:
	return _power_level


func blink_state() -> Vector2:
	return _blink_lr


func gaze_offset() -> Vector2:
	return _gaze_current


func mouth_open() -> float:
	return _mouth_open


func glitch_intensity() -> float:
	return _glitch_intensity


func heat_pulse() -> float:
	return _heat_pulse


func material() -> ShaderMaterial:
	return _material


func _set_override(emotion: String, duration: float) -> void:
	_override_emotion = emotion
	_override_ttl = maxf(_override_ttl, duration)


func _resolve_emotion(powered: bool, core_mood: String, quiet: bool, at_wheel: bool) -> String:
	if not powered:
		return EMO_OFF
	if core_mood == MOOD_Q4:
		return EMO_Q4
	if core_mood == MOOD_OVERHEAT:
		return EMO_OVERHEAT
	if _override_emotion == EMO_ALERT:
		return EMO_ALERT
	if core_mood == MOOD_HAPPY:
		return EMO_HAPPY
	if not _override_emotion.is_empty():
		return _override_emotion
	if quiet:
		return EMO_SLEEPY
	if at_wheel:
		return EMO_FOCUSED
	return EMO_ONLINE


func _trigger_blink(allow_double: bool = true) -> void:
	if _blink_active:
		return
	_blink_active = true
	_blink_progress = 0.0
	_double_blink_queued = allow_double and _rng.randf() < 0.18


func _step_blink(delta: float, powered: bool) -> void:
	if not powered:
		_blink_active = false
		_blink_lr = Vector2.ZERO
		return
	if _blink_active:
		var duration := 0.22 if _active_emotion == EMO_SLEEPY else 0.15
		_blink_progress += delta / duration
		if _blink_progress >= 1.0:
			_blink_active = false
			_blink_progress = 0.0
			_wink_side = 0
			_blink_lr = Vector2.ZERO
			if _double_blink_queued:
				_double_blink_queued = false
				_blink_timer = 0.11
			else:
				var base_gap := 4.8 if _active_emotion == EMO_SLEEPY else 3.4
				_blink_timer = _rng.randf_range(base_gap * 0.65, base_gap * 1.45)
		else:
			var curve := sin(_blink_progress * PI)
			if _wink_side < 0:
				_blink_lr = Vector2(curve, 0.0)
			elif _wink_side > 0:
				_blink_lr = Vector2(0.0, curve)
			else:
				_blink_lr = Vector2(curve, curve)
	else:
		_blink_lr = Vector2.ZERO
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			if _active_emotion == EMO_HAPPY and _rng.randf() < 0.35:
				_wink_side = 1 if _rng.randf() < 0.5 else -1
			else:
				_wink_side = 0
			_trigger_blink(true)


func _step_gaze_and_brows(
	delta: float,
	powered: bool,
	at_wheel: bool,
	roach_attention: float,
	roach_x: float
) -> void:
	if not powered:
		_gaze_current = _gaze_current.lerp(Vector2.ZERO, 1.0 - exp(-delta * 6.0))
		_brow_current = _brow_current.lerp(Vector2.ZERO, 1.0 - exp(-delta * 6.0))
		return

	if roach_attention > 0.05:
		var track_x := clampf(roach_x * 16.0, -1.6, 1.6)
		_gaze_target = Vector2(track_x, -1.35 * roach_attention)
	elif at_wheel and _active_emotion == EMO_FOCUSED:
		_gaze_target = Vector2(sin(_anim_time * 1.35) * 1.25, -0.15)
	elif _speak_ttl > 0.0:
		_gaze_target = Vector2(-0.85 + sin(_anim_time * 2.1) * 0.25, -0.15 + cos(_anim_time * 1.7) * 0.15)
	else:
		_saccade_timer -= delta
		if _saccade_timer <= 0.0:
			_saccade_timer = _rng.randf_range(1.2, 3.2)
			if _active_emotion == EMO_Q4:
				_gaze_target = Vector2(_rng.randf_range(-1.8, 1.8), _rng.randf_range(-1.2, 1.2))
			elif _active_emotion == EMO_ALERT:
				_gaze_target = Vector2(_rng.randf_range(-1.2, 1.2), _rng.randf_range(-0.6, 0.3))
			else:
				_gaze_target = Vector2(_rng.randf_range(-1.15, 1.15), _rng.randf_range(-0.55, 0.45))

	var gaze_speed := 14.0 if _active_emotion == EMO_Q4 else 8.5
	_gaze_current = _gaze_current.lerp(_gaze_target, 1.0 - exp(-delta * gaze_speed))

	var breath := sin(_anim_time * 1.9) * 0.35
	var target_brow := Vector2(breath, breath)
	if roach_attention > 0.1:
		target_brow = Vector2(-0.4, -1.2 * roach_attention)
	elif _active_emotion == EMO_ALERT:
		target_brow = Vector2(-1.1, -1.1)
	elif _active_emotion == EMO_OVERHEAT:
		target_brow = Vector2(1.0 + sin(_anim_time * 7.5) * 0.35, 1.0 + sin(_anim_time * 7.5) * 0.35)
	elif _active_emotion == EMO_SMUG:
		target_brow = Vector2(0.5, -1.2)
	elif _active_emotion == EMO_Q4:
		target_brow = Vector2(sin(_anim_time * 19.0) * 1.1, cos(_anim_time * 15.0) * 1.1)
	_brow_current = _brow_current.lerp(target_brow, 1.0 - exp(-delta * 10.0))


func _step_mouth(delta: float, powered: bool) -> void:
	if not powered:
		_speak_ttl = 0.0
		_mouth_open = 0.0
		_mouth_width = 1.0
		return
	if _speak_ttl > 0.0:
		_speak_ttl = maxf(0.0, _speak_ttl - delta)
		_speak_clock += delta
		var syllable := 0.5 + 0.5 * sin(_speak_clock * 15.5 + sin(_speak_clock * 4.3) * 1.4)
		var cadence := 0.65 + 0.35 * sin(_speak_clock * 6.8 + 0.7)
		var env := clampf(_speak_ttl * 4.0, 0.0, 1.0)
		var target_open := clampf(syllable * cadence * env, 0.0, 1.0)
		_mouth_open = lerpf(_mouth_open, target_open, 1.0 - exp(-delta * 26.0))
		_mouth_width = lerpf(_mouth_width, 0.85 + 0.35 * (0.5 + 0.5 * cos(_speak_clock * 9.2)), 1.0 - exp(-delta * 16.0))
	else:
		_mouth_open = lerpf(_mouth_open, 0.0, 1.0 - exp(-delta * 14.0))
		_mouth_width = lerpf(_mouth_width, 1.0, 1.0 - exp(-delta * 10.0))


func _step_intensities(powered: bool) -> void:
	if not powered:
		_glitch_intensity = 0.0
		_heat_pulse = 0.0
		return
	if _active_emotion == EMO_Q4:
		var burst := 0.5 + 0.5 * sin(_anim_time * 13.0) * cos(_anim_time * 4.7)
		_glitch_intensity = clampf(0.68 + 0.32 * burst, 0.0, 1.0)
	else:
		_glitch_intensity = _glitch_surge * 0.85
	if _active_emotion == EMO_OVERHEAT:
		_heat_pulse = 0.55 + 0.45 * (0.5 + 0.5 * sin(_anim_time * 6.5))
	elif _active_emotion == EMO_ALERT:
		_heat_pulse = 0.45 + 0.45 * (0.5 + 0.5 * sin(_anim_time * 11.0))
	else:
		_heat_pulse = 0.0


func _push_uniforms() -> void:
	if _material == null:
		return
	var emo_id: int = int(EMOTION_IDS.get(_active_emotion, 0))
	var energy := _base_energy
	if _active_emotion == EMO_Q4:
		energy *= 1.0 + 0.42 * sin(_anim_time * 36.0)
	elif _active_emotion == EMO_OVERHEAT:
		energy *= 1.0 + 0.22 * sin(_anim_time * 6.5)
	elif _active_emotion == EMO_SLEEPY:
		energy *= 0.72
	elif _active_emotion == EMO_ALERT:
		energy *= 1.12 + 0.16 * sin(_anim_time * 11.0)

	_material.set_shader_parameter("emotion_id", emo_id)
	_material.set_shader_parameter("power_level", _power_level)
	_material.set_shader_parameter("blink_lr", _blink_lr)
	_material.set_shader_parameter("gaze", _gaze_current)
	_material.set_shader_parameter("brow_shift", _brow_current)
	_material.set_shader_parameter("mouth_open", _mouth_open)
	_material.set_shader_parameter("mouth_width", _mouth_width)
	_material.set_shader_parameter("glitch_intensity", _glitch_intensity)
	_material.set_shader_parameter("heat_pulse", _heat_pulse)
	_material.set_shader_parameter("emission_energy", energy)
	_material.set_shader_parameter("anim_time", _anim_time)
