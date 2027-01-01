class_name AudioController
extends Node
## Mixes vehicle and winter OGG layers with dialogue and pooled one-shot effects.

signal speech_started(speaker: String, text: String, duration: float)

const RADIO := [
	"ВЫКЛ",
	"FM 102.4 · Зимняя волна 2033",
	"FM 88.9 · Ночной эфир (Lo-Fi)",
	"FM 93.6 · Подвал FM",
	"FM 97.3 · Последняя кассета",
	"FM 105.7 · Дальнобой",
	"FM 94.7 · Неон 2033",
]
const MIX_RATE := 22050.0
const SFX_POOL_SIZE := 6
const SoundStage := preload("res://scripts/sound_stage.gd")
const WILDLIFE_RANGE_M := 60.0
const VEHICLE_PROFILES := {
	"zil130": {"pitch": 1, "response": 1, "cab": -4.5, "cutoff": 1550, "tire": 1, "body": 0.98, "load": 1, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": false},
	"rutrike": {"pitch": 1.15, "response": 0.77, "cab": -1.8, "cutoff": 3550, "tire": 0.61, "body": 1.29, "load": 0.71, "horn": "horn_trike", "air": false, "turbo": false, "beep": false},
	"gazon_next": {"pitch": 0.98, "response": 1.08, "cab": -6, "cutoff": 1360, "tire": 0.95, "body": 1.08, "load": 1.12, "horn": "horn_medium", "air": true, "turbo": true, "beep": true},
	"ural_4320": {"pitch": 0.93, "response": 0.86, "cab": -3.7, "cutoff": 1820, "tire": 1.23, "body": 0.82, "load": 1.22, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": false},
	"kamaz_54901": {"pitch": 0.96, "response": 0.82, "cab": -9, "cutoff": 980, "tire": 1.04, "body": 0.91, "load": 0.76, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": true},
	"uaz_452": {"pitch": 1.04, "response": 1.12, "cab": -2.8, "cutoff": 2120, "tire": 0.93, "body": 1.14, "load": 1.38, "horn": "horn_medium", "air": false, "turbo": false, "beep": false},
	"etransit": {"pitch": 0.96, "response": 0.84, "cab": -8, "cutoff": 1210, "tire": 0.82, "body": 1.03, "load": 0.63, "horn": "horn_medium", "air": false, "turbo": false, "beep": true},
	"gaz_53": {"pitch": 1.01, "response": 1.04, "cab": -3.4, "cutoff": 1920, "tire": 0.96, "body": 1.04, "load": 1.06, "horn": "horn_medium", "air": false, "turbo": false, "beep": false},
	"zil_4331": {"pitch": 0.99, "response": 0.98, "cab": -4.1, "cutoff": 1680, "tire": 1.08, "body": 0.94, "load": 1.03, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": false},
	"smith_newton_ev": {"pitch": 0.94, "response": 0.91, "cab": -6.2, "cutoff": 1390, "tire": 1.02, "body": 0.95, "load": 0.9, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": true},
	"maz_4371": {"pitch": 1.03, "response": 0.97, "cab": -5.3, "cutoff": 1510, "tire": 1.07, "body": 1.02, "load": 1.15, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": true},
	"streetscooter_ev": {"pitch": 1.06, "response": 0.88, "cab": -5.7, "cutoff": 1620, "tire": 0.77, "body": 1.21, "load": 0.78, "horn": "horn_medium", "air": false, "turbo": false, "beep": true},
	"gaz_66": {"pitch": 0.97, "response": 1.15, "cab": -2.6, "cutoff": 2280, "tire": 1.16, "body": 1.06, "load": 1.36, "horn": "horn_medium", "air": false, "turbo": false, "beep": false},
	"zil_131": {"pitch": 0.98, "response": 1.02, "cab": -3.2, "cutoff": 1980, "tire": 1.19, "body": 0.92, "load": 1.29, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": false},
	"kamaz_43118": {"pitch": 0.92, "response": 0.94, "cab": -5, "cutoff": 1440, "tire": 1.26, "body": 0.87, "load": 1.19, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": true},
	"kraz_255": {"pitch": 0.91, "response": 0.8, "cab": -2.9, "cutoff": 2230, "tire": 1.34, "body": 0.74, "load": 1.47, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": false},
	"tesla_semi_ev": {"pitch": 1.05, "response": 1.09, "cab": -10, "cutoff": 920, "tire": 1.06, "body": 0.84, "load": 0.56, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": true},
	"kamaz_65115": {"pitch": 0.99, "response": 0.89, "cab": -5.6, "cutoff": 1490, "tire": 1.24, "body": 0.86, "load": 1.25, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": true},
	"maz_5440": {"pitch": 0.97, "response": 0.93, "cab": -8.1, "cutoff": 1100, "tire": 1.09, "body": 0.89, "load": 0.87, "horn": "horn_heavy_air", "air": true, "turbo": true, "beep": true},
	"volvo_fh_electric": {"pitch": 0.9, "response": 0.81, "cab": -9.3, "cutoff": 1020, "tire": 1.13, "body": 0.88, "load": 0.68, "horn": "horn_heavy_air", "air": true, "turbo": false, "beep": true},
	"gaz_3309": {"pitch": 0.96, "response": 1.13, "cab": -3.9, "cutoff": 1880, "tire": 1.02, "body": 1.09, "load": 1.17, "horn": "horn_medium", "air": true, "turbo": true, "beep": true},
	"chevrolet_coe": {"pitch": 0.94, "response": 0.88, "cab": -2.4, "cutoff": 2350, "tire": 0.98, "body": 1.18, "load": 1.31, "horn": "horn_heavy_air", "air": false, "turbo": false, "beep": false},
}

var _enabled: bool = false
var _engine_player: AudioStreamPlayer = null
var _engine_idle_player: AudioStreamPlayer
var _engine_low_player: AudioStreamPlayer
var _engine_mid_player: AudioStreamPlayer
var _engine_high_player: AudioStreamPlayer
var _turbo_player: AudioStreamPlayer
var _tire_snow_player: AudioStreamPlayer
var _tire_asphalt_player: AudioStreamPlayer
var _tire_ice_player: AudioStreamPlayer
var _drift_skid_player: AudioStreamPlayer
var _blizzard_cab_player: AudioStreamPlayer
var _winch_reel_player: AudioStreamPlayer
var _ambient_wind_player: AudioStreamPlayer
var _startup_player: AudioStreamPlayer
var _drive_player: AudioStreamPlayer
var _drive_tones := {}
var _warmth := {}
var _vehicle_index := 0
var _ogg_cache: Dictionary = {}
var _lowpass: AudioEffectLowPassFilter
var _tunnel_reverb: AudioEffectReverb
var _rf_jammer_player: AudioStreamPlayer
var _reverse_beeper_player: AudioStreamPlayer
var _cab_heater_player: AudioStreamPlayer
var _radio_player: AudioStreamPlayer
var _broadcasts: Dictionary[int, int] = {}
var _nature_pine_player: AudioStreamPlayer = null
var _nature_bay_ice_player: AudioStreamPlayer = null
var mixer_volumes: Dictionary = {"master": 1.0, "engines": 1.0, "world": 1.0, "voices": 1.0, "radio": 0.75}
var radio_station: int = 0
var tunnel_reverb_wet: float = 0.0
var _in_tunnel := false
var _rf_jammed := false
var _passby_cooldown := 0.0
var _cargo_rattle_cooldown := 0.0
var _dash_warn_cooldown := 0.0
var _dash_alerts := 0
var _vehicle_ids := VEHICLE_PROFILES.keys()
var _sound: Dictionary = VEHICLE_PROFILES.zil130
var _rpm_norm := 0.0
var _turbo_active := false
var _braking := false
var _start_mute_ttl := 0.0
var _motor_pending := false
var _air_brake_cooldown := 0.0
var _was_fast := false
var _sfx_pool: Array[AudioStreamPlayer] = []
var _stage: SoundStage = null
var _narrator: AudioStreamPlayer = null
var _sfx_pool_idx: int = 0
var _sfx_streams: Dictionary = {}
var _voice_player: AudioStreamPlayer = null
var _voice_streams: Dictionary = {}
var _missing_voices: Dictionary = {}
var _voice_cooldowns: Dictionary = {}
var _voice_queue: Array[Dictionary] = []
var _voice_gap_ttl: float = 0.0
var _voice_was_playing: bool = false
var last_voice_key: String = ""
var lines := LineDeck.new()
var last_voice_speaker: String = ""
var voice_duck_factor: float = 1.0

var _speed_kmh: float = 0.0
var _throttle_load: float = 0.0
var _is_electric: bool = false
var _surface: String = "SNOW"
var _in_cab: bool = false
var _drift_intensity: float = 0.0
var _burnout := false
var _gear_idx: int = 1
var _low_gear: bool = false
var _reverse: bool = false
var _shift_dip: float = 0.0
var _max_kmh: float = 90.0
var _is_blizzard: bool = false
var _winch_pulling: bool = false
var _was_handbraking: bool = false
var _wheel_contact := true
var _roll_baseline := 0.0
var _roll_armed := false
var _jolt_armed := true
var _seat_squeak_cooldown: float = 0.0
var _suspension_cooldown: float = 0.0
var _road_distance := 0.0
var _wind_time := 0.0
var _variation := FastNoiseLite.new()
var _hour: float = 12.0
var _forest_proximity: float = 0.0
var _nature_call_cooldown: float = 8.0
var _last_nature_call := ""
var last_sfx_key: String = ""

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 203301
	_variation.frequency = 1.0
	_variation.fractal_type = FastNoiseLite.FRACTAL_NONE
	_precompute_sfx_streams()
	_rng.randomize()
	_variation.seed = _rng.randi()
	_nature_call_cooldown = _rng.randf_range(12.0, 29.0)
	if DisplayServer.get_name() == "headless":
		_enabled = false
		return
	_initialize_players()


func _initialize_players() -> void:
	_setup_vehicle_bus()
	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "MikhaVoice"
	_voice_player.volume_db = -2.0
	_voice_player.bus = "Voices"
	add_child(_voice_player)
	_engine_idle_player = _make_loop_player("EngineIdle", "Engines", -8.0)
	_engine_low_player = _make_loop_player("EngineLow", "Engines", -65.0)
	_engine_mid_player = _make_loop_player("EngineMid", "Engines", -65.0)
	_engine_high_player = _make_loop_player("EngineHigh", "Engines", -65.0)
	_drive_player = _make_loop_player("Driveline", "Engines", -80.0)
	_turbo_player = _make_loop_player("Turbo", "Engines", -55.0)
	_tire_snow_player = _make_loop_player("TireSnow", "WorldSfx", -70.0)
	_tire_asphalt_player = _make_loop_player("TireAsphalt", "WorldSfx", -70.0)
	_tire_ice_player = _make_loop_player("TireIce", "WorldSfx", -70.0)
	_drift_skid_player = _make_loop_player("DriftSkid", "WorldSfx", -70.0)
	_blizzard_cab_player = _make_loop_player("BlizzardCab", "WorldSfx", -70.0)
	_winch_reel_player = _make_loop_player("WinchReel", "WorldSfx", -70.0)
	_ambient_wind_player = _make_loop_player("ArcticWind", "WorldSfx", -70.0)
	_startup_player = AudioStreamPlayer.new()
	_startup_player.name = "EngineStartup"
	_startup_player.bus = "Engines"
	add_child(_startup_player)
	_rf_jammer_player = _make_loop_player("RfJammer", "WorldSfx", -70.0)
	_rf_jammer_player.stream = get_vehicle_sfx_stream("rf_jammer_loop")
	_reverse_beeper_player = _make_loop_player("ReverseBeeper", "WorldSfx", -70.0)
	_reverse_beeper_player.stream = get_vehicle_sfx_stream("reverse_beeper_loop")
	_cab_heater_player = _make_loop_player("CabHeater", "WorldSfx", -70.0)
	_cab_heater_player.stream = get_vehicle_sfx_stream("cab_heater_loop")
	_radio_player = _make_loop_player("Radio", "CabRadio", -70.0)
	_nature_pine_player = _make_loop_player("NaturePine", "WorldSfx", -70.0)
	_nature_pine_player.stream = get_vehicle_sfx_stream("nature_pine_forest_loop")
	_nature_bay_ice_player = _make_loop_player("NatureBayIce", "WorldSfx", -70.0)
	_nature_bay_ice_player.stream = get_vehicle_sfx_stream("nature_bay_ice_groan_loop")
	set_vehicle(0)
	for pair in [[_turbo_player, "turbo_loop"], [_tire_snow_player, "tire_snow_loop"], [_tire_asphalt_player, "tire_asphalt_loop"], [_tire_ice_player, "tire_ice_loop"], [_drift_skid_player, "drift_skid_loop"], [_blizzard_cab_player, "blizzard_cab_loop"], [_winch_reel_player, "winch_reel_loop"], [_ambient_wind_player, "arctic_wind_loop"]]:
		pair[0].stream = get_vehicle_sfx_stream(pair[1])
	for i in SFX_POOL_SIZE:
		var player := AudioStreamPlayer.new()
		player.name = "SfxPlayer_" + str(i)
		player.volume_db = -6.0
		add_child(player)
		_sfx_pool.append(player)
	_stage = SoundStage.new()
	add_child(_stage)
	_narrator = AudioStreamPlayer.new()
	_narrator.bus = "Voices"
	_narrator.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_narrator)
	_enabled = true
	_apply_mixer_volumes()


func _setup_vehicle_bus() -> void:
	var idx := AudioServer.get_bus_index("VehicleWorld")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "VehicleWorld")
	AudioServer.set_bus_send(idx, "Master")
	while AudioServer.get_bus_effect_count(idx) > 0:
		AudioServer.remove_bus_effect(idx, AudioServer.get_bus_effect_count(idx) - 1)
	if AudioServer.get_bus_effect_count(idx) == 0:
		var fx := AudioEffectLowPassFilter.new()
		fx.cutoff_hz = 18500.0
		AudioServer.add_bus_effect(idx, fx)
	_lowpass = AudioServer.get_bus_effect(idx, 0) as AudioEffectLowPassFilter
	_tunnel_reverb = AudioEffectReverb.new()
	_tunnel_reverb.room_size = 0.72
	_tunnel_reverb.damping = 0.45
	_tunnel_reverb.wet = 0.0
	_tunnel_reverb.dry = 1.0
	AudioServer.add_bus_effect(idx, _tunnel_reverb)
	for spec in [["Engines", "VehicleWorld"], ["WorldSfx", "VehicleWorld"], ["Voices", "Master"], ["CabRadio", "Master"]]:
		var bi := AudioServer.get_bus_index(spec[0])
		if bi < 0:
			AudioServer.add_bus()
			bi = AudioServer.bus_count - 1
			AudioServer.set_bus_name(bi, spec[0])
		AudioServer.set_bus_send(bi, spec[1])


func _make_loop_player(node_name: String, bus_name: String, volume: float) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.name = node_name
	p.bus = bus_name
	p.volume_db = volume
	add_child(p)
	return p


func load_ogg_stream(res_path: String, enable_loop: bool = false) -> AudioStream:
	var key := res_path + ("#loop" if enable_loop else "")
	if _ogg_cache.has(key): return _ogg_cache[key] as AudioStream
	var stream: AudioStream = null
	var global_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_path):
		stream = AudioStreamOggVorbis.load_from_file(global_path)
	elif ResourceLoader.exists(res_path):
		stream = ResourceLoader.load(res_path) as AudioStream
	if stream is AudioStreamOggVorbis: (stream as AudioStreamOggVorbis).loop = enable_loop
	if stream != null: _ogg_cache[key] = stream
	return stream


func get_vehicle_stream(vehicle_index: int, layer: String) -> AudioStream:
	if layer == "rev": layer = "mid"
	if vehicle_index < 0 or vehicle_index >= VEHICLE_PROFILES.size() or layer not in ["idle", "low", "mid", "high", "startup"]: return null
	return load_ogg_stream("res://assets/audio/vehicles/engines/%s_%s.ogg" % [_vehicle_ids[vehicle_index], layer], layer != "startup")


func get_vehicle_sfx_stream(key: String) -> AudioStream:
	if key.begins_with("radio_track_"):
		var index := key.trim_prefix("radio_track_").to_int()
		if index > 0 and index < RADIO.size() and key == "radio_track_%d" % index:
			return load_ogg_stream("res://assets/audio/radio/%s.ogg" % key, true)
		return null
	var keys := ["horn_heavy_air", "horn_medium", "horn_trike", "air_brake", "turbo_loop", "tire_snow_loop", "arctic_wind_loop", "ice_crack", "ice_stress", "winch_click", "hitch_clunk", "tire_asphalt_loop", "tire_ice_loop", "drift_skid_loop", "blizzard_cab_loop", "winch_reel_loop", "cab_seat_squeak", "cab_seat_leather", "suspension_thump", "cab_door_close", "wiper_swipe", "handbrake_pull", "cab_toggle_switch", "refuel_glug", "cash_payout", "lte_call_chime", "traffic_passby", "dps_siren_chirp", "rf_jammer_loop", "vehicle_crash_bump", "cargo_rattle", "reverse_beeper_loop", "cab_heater_loop", "dash_warning_beep", "nature_pine_forest_loop", "nature_bay_ice_groan_loop", "nature_wood_creak", "nature_winter_crow", "nature_winter_birds", "nature_night_owl", "nature_gulls_distant"]
	if key not in keys: return null
	return load_ogg_stream("res://assets/audio/vehicles/sfx/%s.ogg" % key, key in ["turbo_loop", "tire_snow_loop", "tire_asphalt_loop", "tire_ice_loop", "drift_skid_loop", "blizzard_cab_loop", "winch_reel_loop", "arctic_wind_loop", "rf_jammer_loop", "reverse_beeper_loop", "cab_heater_loop", "nature_pine_forest_loop", "nature_bay_ice_groan_loop"])


func reset_motion() -> void:
	_was_fast = false
	_air_brake_cooldown = 0.0
	_seat_squeak_cooldown = 0.0
	_suspension_cooldown = 0.0
	_cargo_rattle_cooldown = 0.0
	_was_handbraking = false
	_roll_armed = false
	_jolt_armed = true
	_road_distance = 0.0
	suspend_motion()


func suspend_motion() -> void:
	_wheel_contact = false
	_winch_pulling = false
	_reverse = false
	_speed_kmh = 0.0
	_drift_intensity = 0.0


func set_vehicle(index: int, play_startup: bool = false) -> void:
	_vehicle_index = clampi(index, 0, VEHICLE_PROFILES.size() - 1)
	_sound = VEHICLE_PROFILES[_vehicle_ids[_vehicle_index]]
	_is_electric = TruckController.VEHICLES[_vehicle_index].electric
	reset_motion()
	_passby_cooldown = 0.0
	_dash_warn_cooldown = 0.0
	_dash_alerts = 0
	if _engine_idle_player == null: return
	_drive_player.stop()
	_drive_player.stream = _drive_tone()
	_startup_player.stop()
	_start_mute_ttl = 0.0
	_engine_idle_player.volume_db = -9.0
	if play_startup and get_vehicle_stream(_vehicle_index, "startup") != null:
		_start_mute_ttl = 0.35 if _is_electric else 0.85
		_engine_idle_player.volume_db = -70.0
	_engine_low_player.volume_db = -65.0
	_engine_mid_player.volume_db = -65.0
	_engine_high_player.volume_db = -65.0
	_turbo_player.volume_db = -55.0
	_engine_idle_player.stream = get_vehicle_stream(_vehicle_index, "idle")
	_engine_low_player.stream = get_vehicle_stream(_vehicle_index, "low")
	_engine_mid_player.stream = get_vehicle_stream(_vehicle_index, "mid")
	_engine_high_player.stream = get_vehicle_stream(_vehicle_index, "high")
	_motor_pending = true


func _start_motor() -> void:
	_motor_pending = false
	for player in [_engine_idle_player, _engine_low_player, _engine_mid_player, _engine_high_player, _turbo_player]:
		if player.stream != null and not player.playing:
			player.play()
	if _start_mute_ttl > 0.0:
		_startup_player.volume_db = -5.0
		_startup_player.stream = get_vehicle_stream(_vehicle_index, "startup")
		_startup_player.play()


func _play_stream(stream: AudioStream, gain_db: float = -6.0) -> void:
	_play_stream_on_bus(stream, gain_db, "VehicleWorld")


func _play_stream_on_bus(stream: AudioStream, gain_db: float, bus_name: String, pitch: float = 1.0) -> void:
	if not _enabled or _sfx_pool.is_empty() or stream == null: return
	var p := _sfx_pool[_sfx_pool_idx]
	p.bus = bus_name
	p.volume_db = gain_db
	p.pitch_scale = pitch
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	p.stream = stream
	p.play()


func _play_from(stream: AudioStream, gain_db: float, pitch: float, place: Vector3) -> void:
	if not _enabled or stream == null: return
	if place.is_finite(): _stage.sound(stream, gain_db, pitch, place)
	else: _play_stream_on_bus(stream, gain_db, "WorldSfx", pitch)


func _somewhere_around() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera == null: return Vector3.INF
	return camera.global_position + Vector3(WILDLIFE_RANGE_M, 6.0, 0.0).rotated(Vector3.UP, _rng.randf_range(0.0, TAU))


# The ending pages stop the game, so their narrator speaks through the pause.
func narrate(clip: String) -> void:
	if _narrator == null: return
	_narrator.stream = null if clip.is_empty() else get_voice_stream("ending", clip, false)
	if _narrator.stream != null:
		_narrator.play()


func _precompute_sfx_streams() -> void:
	_sfx_streams["switch_click"] = _build_wav(_synth_switch_click())
	_sfx_streams["ice_crack"] = _build_wav(_synth_ice_crack())
	_sfx_streams["winch_click"] = _build_wav(_synth_winch_click())
	_sfx_streams["hitch_clunk"] = _build_wav(_synth_hitch_clunk())
	_sfx_streams["air_horn"] = _build_wav(_synth_air_horn())
	_sfx_streams["gear_shift"] = _build_wav(_synth_gear_shift())


func _synth_air_horn() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(roundi(MIX_RATE * 0.48))
	for i in out.size():
		var t := float(i) / MIX_RATE
		var env := smoothstep(0.0, 0.024, t) * (1.0 - smoothstep(0.37, 0.48, t))
		var phase := TAU * (t - 0.00055 * (1.0 - exp(-55.0 * t)))
		var a := phase * 315.0
		var b := phase * 396.6
		out[i] = env * (0.32 * sin(a) + 0.28 * sin(b)
			+ 0.105 * (sin(2.0 * a) + sin(2.0 * b))
			+ 0.065 * (sin(3.0 * a) + sin(3.0 * b)) + 0.045 * sin(5.0 * a))
	return out


func _synth_gear_shift() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(roundi(MIX_RATE * 0.095))
	for i in out.size():
		var t := float(i) / MIX_RATE
		# A short latch click followed by the heavier engagement impact.
		var impact := maxf(t - 0.021, 0.0)
		var click := exp(-125.0 * t) * (0.34 * sin(TAU * 1830.0 * t) + _rng.randf_range(-0.3, 0.3))
		var clunk := exp(-58.0 * impact) * (0.55 * sin(TAU * 178.0 * impact)
			+ 0.23 * sin(TAU * 693.0 * impact) + 0.12 * sin(TAU * 2410.0 * impact))
		out[i] = (click * smoothstep(0.0, 0.001, t) + clunk) * (1.0 - smoothstep(0.075, 0.095, t))
	return out


func _build_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		var s := clampi(int(round(clampf(samples[i], -1.0, 1.0) * 32767.0)), -32768, 32767)
		bytes.encode_s16(i * 2, s)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = int(MIX_RATE)
	wav.stereo = false
	wav.data = bytes
	return wav


func _synth_switch_click() -> PackedFloat32Array:
	var count := int(MIX_RATE * 0.038)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1001
	for i in count:
		var t := float(i) / MIX_RATE
		var env := exp(-t * 115.0) * (1.0 - float(i) / float(count))
		var click := sin(TAU * 920.0 * t) * 0.5 + sin(TAU * 2400.0 * t) * 0.35 + rng.randf_range(-0.35, 0.35)
		out[i] = clampf(click * env * 0.85, -1.0, 1.0)
	return out


func _synth_ice_crack() -> PackedFloat32Array:
	var count := int(MIX_RATE * 0.17)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1002
	for i in count:
		var t := float(i) / MIX_RATE
		var fade := 1.0 - float(i) / float(count)
		var env := exp(-t * 20.0) * fade
		var snap := sin(TAU * (360.0 - t * 900.0) * t) * 0.55 + rng.randf_range(-0.65, 0.65) * exp(-t * 36.0)
		var thud := sin(TAU * 72.0 * t) * 0.45 * exp(-t * 14.0)
		out[i] = clampf((snap + thud) * env * 0.9, -1.0, 1.0)
	return out


func _synth_winch_click() -> PackedFloat32Array:
	var count := int(MIX_RATE * 0.068)
	var out := PackedFloat32Array()
	out.resize(count)
	for i in count:
		var t := float(i) / MIX_RATE
		var env := exp(-t * 58.0) * (1.0 - float(i) / float(count))
		var ping := sin(TAU * 1380.0 * t) * 0.5 + sin(TAU * 2120.0 * t) * 0.35
		out[i] = clampf(ping * env * 0.8, -1.0, 1.0)
	return out


func _synth_hitch_clunk() -> PackedFloat32Array:
	var count := int(MIX_RATE * 0.14)
	var out := PackedFloat32Array()
	out.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1004
	for i in count:
		var t := float(i) / MIX_RATE
		var env := exp(-t * 26.0) * (1.0 - float(i) / float(count))
		var clunk := sin(TAU * 115.0 * t) * 0.65 + sin(TAU * 285.0 * t) * 0.35 + rng.randf_range(-0.25, 0.25) * exp(-t * 55.0)
		out[i] = clampf(clunk * env * 0.9, -1.0, 1.0)
	return out


func is_headless_safe() -> bool:
	return DisplayServer.get_name() == "headless" and not _enabled and _engine_player == null


func get_sfx_stream(key: String) -> AudioStreamWAV:
	return _sfx_streams.get(key, null) as AudioStreamWAV


func get_voice_stream(speaker: String, event_key: String, stream_mode: bool, suffix: String = "") -> AudioStream:
	var variant := "stream" if stream_mode else "authentic"
	var cache_key := "%s/%s/%s%s" % [speaker, event_key, variant, suffix]
	if _voice_streams.has(cache_key):
		return _voice_streams[cache_key] as AudioStream
	if _missing_voices.has(cache_key):
		return get_voice_stream(speaker, event_key, stream_mode, "") if not suffix.is_empty() else null
	var res_path := "res://assets/audio/voices/%s/%s_%s%s.ogg" % [speaker, event_key, variant, suffix]
	var stream: AudioStream = null
	var global_path := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(global_path):
		stream = AudioStreamOggVorbis.load_from_file(global_path)
	elif ResourceLoader.exists(res_path):
		stream = ResourceLoader.load(res_path) as AudioStream
	if stream != null:
		_voice_streams[cache_key] = stream
	else:
		_missing_voices[cache_key] = true
		if not suffix.is_empty():
			return get_voice_stream(speaker, event_key, stream_mode, "")
	return stream


func enqueue_voice(speaker: String, event_key: String, stream_mode: bool = false, cooldown: float = 12.0, suffix: String = "", label: String = "", text: String = "", reply: String = "", important: bool = false, safe_reply: bool = false) -> bool:
	if not important and _voice_queue.size() >= 3:
		return false
	var now := Time.get_ticks_msec() / 1000.0
	var key := speaker + "/" + event_key.get_slice(".", 0)
	if now < float(_voice_cooldowns.get(key, 0.0)):
		return false
	var stream := get_voice_stream(speaker, event_key, stream_mode, suffix)
	if stream == null:
		return false
	var item := {"queued": now, "speaker": speaker, "event_key": event_key, "stream": stream, "label": label, "text": text, "important": important}
	if not reply.is_empty():
		var answer := get_voice_stream("oborbot", "reply_" + event_key, safe_reply)
		if answer == null:
			return false
		item["answer"] = {"speaker": "oborbot", "event_key": event_key, "stream": answer, "label": "Оборбот", "text": reply, "important": true}
	last_voice_key = event_key.get_slice(".", 0)
	last_voice_speaker = speaker
	_voice_cooldowns[key] = now + maxf(0.0, cooldown)
	if _voice_player == null:
		speech_started.emit(label, text, stream.get_length())
		if item.has("answer"):
			speech_started.emit("Оборбот", reply, item.answer.stream.get_length())
		return true
	if important:
		for index in range(_voice_queue.size() - 1, -1, -1):
			var pending := _voice_queue[index]
			if not pending.important and pending.event_key.begins_with("chatter_"):
				_voice_queue.remove_at(index)
		var position := 0
		while position < _voice_queue.size() and _voice_queue[position].important:
			position += 1
		_voice_queue.insert(position, item)
	else:
		_voice_queue.append(item)
	return true


func speaking() -> bool:
	return not _voice_queue.is_empty() or _voice_gap_ttl > 0 or (_voice_player != null and _voice_player.playing)


func _start_voice() -> void:
	var item: Dictionary = _voice_queue.pop_front()
	if not item.important and Time.get_ticks_msec() / 1000.0 - float(item.queued) > 8.0:
		return
	if item.has("answer"):
		_voice_queue.push_front(item.answer)
	if item.speaker not in ["mikha", "oborbot"]:
		play_lte_chime()
	_voice_player.stream = item.stream
	_voice_player.play()
	_voice_was_playing = true
	speech_started.emit(item.label, item.text, item.stream.get_length())


func play_mikha_voice(event_key: String, stream_mode: bool = false, cooldown: float = 12.0) -> bool:
	return play_dialogue(event_key, stream_mode, cooldown)


func play_oborbot_voice(event_key: String, stream_mode: bool = false, cooldown: float = 12.0, low_tokens: bool = false) -> bool:
	return enqueue_voice("oborbot", event_key, stream_mode, cooldown, "_low" if low_tokens else "")


func play_dialogue(event_key: String, stream_mode: bool = false, cooldown: float = 12.0, important: bool = false) -> bool:
	if not MikhaDialogue.EXCHANGES.has(event_key):
		return false
	var line: Dictionary = MikhaDialogue.EXCHANGES[event_key]
	var first := {"text": line.mikha_auth, "safe": line.mikha_stream, "reply": line.oborbot_auth}
	if line.oborbot_stream != line.oborbot_auth:
		first["safe_reply"] = line.oborbot_stream
	return play_take("mikha", event_key, "Миха", first, stream_mode, cooldown, "", important)


func play_take(speaker: String, event_key: String, label: String, first: Dictionary, stream_mode: bool, cooldown: float, suffix: String = "", important: bool = false) -> bool:
	var key := speaker + "/" + event_key
	if not important and _voice_queue.size() >= 3 or Time.get_ticks_msec() / 1000.0 < float(_voice_cooldowns.get(key, 0.0)):
		return false
	var take := lines.deal(key, first, stream_mode)
	return enqueue_voice(speaker, take.clip, take.safe, cooldown, suffix, label, take.text, take.reply, important, take.safe_reply)


func queue_size() -> int:
	return _voice_queue.size()


func compute_duck_target(is_speaking: bool) -> float:
	return 0.5 if is_speaking else 1.0


func compute_surface_mix(surface: String, speed_kmh: float, drift_intensity: float, in_cab: bool, is_blizzard: bool) -> Dictionary:
	var spd := smoothstep(1.0, 8.0, speed_kmh) * pow(clampf(speed_kmh / 78.0, 0.0, 1.0), 0.8)
	var slip := smoothstep(0.10, 0.95, drift_intensity) * smoothstep(6.0, 32.0, speed_kmh)
	var w_snow := 0.0
	var w_asphalt := 0.0
	var w_ice := 0.0
	var w_drift := slip
	if surface == "HIGHWAY":
		w_asphalt = spd
		w_drift *= 0.65
	elif surface in ["OPEN_ICE", "THIN_ICE"]:
		# The wheel rolls quietly on smooth ice. Scrubbing needs lateral slip.
		w_ice = spd * (0.62 if surface == "OPEN_ICE" else 0.71) * (1.0 - 0.32 * slip)
		w_asphalt = spd * 0.23
	else:
		w_snow = spd * (1.15 if surface == "SNOWDRIFT" else 1.0)
		w_snow += 0.23 * slip
		w_drift *= 0.40
	var w_blizzard := (1.0 if in_cab else 0.45) if is_blizzard else 0.0
	var tire_pitch := lerpf(0.82, 1.32, clampf(speed_kmh / 100.0, 0.0, 1.0))
	return {"w_snow": w_snow, "w_asphalt": w_asphalt, "w_ice": w_ice, "w_drift": w_drift, "w_blizzard": w_blizzard, "tire_pitch": tire_pitch}


func active_player_count() -> int:
	var count := 0
	for child in get_children():
		if child is AudioStreamPlayer:
			count += 1
	return count


func compute_engine_mix(rpm_norm: float, speed_ratio: float, throttle_load: float, gear_idx: int, low_gear: bool, reverse: bool, shift_dip: float, is_electric: bool) -> Dictionary:
	var gear := 1 if is_electric else clampi(gear_idx, 1, 5)
	var speed := clampf(speed_ratio, 0.0, 1.0)
	var rpm := clampf(rpm_norm, 0.0, 1.0)
	var throttle := clampf(throttle_load, 0.0, 1.0)
	var pos := clampf(0.055 + speed * 0.47 + float(gear - 1) * 0.092 + (0.055 if low_gear or reverse else 0.0) + (rpm - 0.5) * 0.12 + throttle * 0.035, 0.0, 1.0)
	if is_electric:
		pos = clampf(speed * 0.82 + rpm * 0.18, 0.0, 1.0)
		shift_dip = 0.0
	if speed < 0.03 and rpm <= 0.24 and throttle < 0.1: pos = 0.0
	var centers := [0.0, 0.33, 0.66, 1.0]
	var weights: Array[float] = []
	var total := 0.0
	for center in centers:
		var weight := maxf(0.0, 1.0 - absf(pos - float(center)) / 0.40)
		weight = weight * weight * (3.0 - 2.0 * weight)
		weights.append(weight)
		total += weight
	if total <= 0.0001: weights = [1.0, 0.0, 0.0, 0.0]; total = 1.0
	for i in weights.size(): weights[i] /= total
	var pitch_base := (0.85 + rpm * 0.36) if is_electric else (0.94 + rpm * 0.46 + float(gear - 1) * 0.025)
	var pitch := (1.0 + (pitch_base - 1.0) * float(_sound.response)) * float(_sound.pitch) * (1.0 - 0.14 * clampf(shift_dip, 0.0, 1.0)) * (1.10 if reverse else 1.0)
	var load_db := lerpf(-4.2, 2.2, throttle) * float(_sound.load) - 4.0 * clampf(shift_dip, 0.0, 1.0)
	return {"pos": pos, "w_idle": weights[0], "w_low": weights[1], "w_mid": weights[2], "w_high": weights[3], "p_idle": pitch * 0.92, "p_low": pitch * 0.98, "p_mid": pitch, "p_high": pitch * 1.04, "load_db": load_db}


# A real engine never holds one note: the governor hunts and the road pushes back.
func compute_engine_sway(time: float, is_electric: bool) -> Vector2:
	var hunt := _variation.get_noise_2d(time / 1.9, 131.0)
	var strain := _variation.get_noise_2d(time / 5.3, 173.0)
	var depth := 0.35 if is_electric else 1.0
	return Vector2(1.0 + (0.010 * hunt + 0.016 * strain) * depth, (0.5 * hunt + 1.1 * strain) * depth)


func compute_nature_mix(surface: String, forest_proximity: float, is_blizzard: bool, in_cab: bool, in_tunnel: bool, speed_kmh: float) -> Dictionary:
	if in_tunnel:
		return {"w_pine": 0.0, "w_bay_ice": 0.0, "wildlife_allowed": false}
	var speed_mask := clampf(1.0 - maxf(0.0, speed_kmh - 25.0) / 85.0, 0.25, 1.0)
	var is_ice := surface in ["OPEN_ICE", "THIN_ICE"]
	var pine_raw := 0.0 if is_ice else maxf(clampf(forest_proximity, 0.0, 1.0), 1.0 if surface == "FOREST_TRAIL" else 0.0)
	var w_pine := pine_raw * (1.25 if is_blizzard else 1.0) * speed_mask
	var w_bay_ice := ((1.15 if surface == "THIN_ICE" else 1.0) if is_ice else 0.0) * (1.0 - 0.88 * smoothstep(3.0, 42.0, speed_kmh))
	var wildlife_allowed := not is_blizzard and speed_kmh < (18.0 if in_cab else 38.0)
	return {"w_pine": w_pine, "w_bay_ice": w_bay_ice, "wildlife_allowed": wildlife_allowed}


func _update_chassis(dt: float, roll: float, jolt: float, loaded: bool) -> void:
	_seat_squeak_cooldown = maxf(0.0, _seat_squeak_cooldown - dt)
	_suspension_cooldown = maxf(0.0, _suspension_cooldown - dt)
	_cargo_rattle_cooldown = maxf(0.0, _cargo_rattle_cooldown - dt)
	# Detect a new impulse, not every physics tick spent above a threshold.
	var moving := _wheel_contact and _speed_kmh > 2.0
	if jolt < 0.4:
		_jolt_armed = true
	var impact := _jolt_armed and jolt > 0.95
	if impact:
		_jolt_armed = false
	if moving and impact:
		if loaded and jolt > 1.15 and _cargo_rattle_cooldown <= 0.0:
			play_cargo_rattle()
			_cargo_rattle_cooldown = _rng.randf_range(1.8, 3.2)
		if jolt > 1.35 and _suspension_cooldown <= 0.0:
			play_suspension_thump()
			_suspension_cooldown = _rng.randf_range(0.85, 1.4)

	# A seat shifts on weight transfer. A steady bend, a slope, a camera
	# change or a parked truck bouncing on its springs must not retrigger it.
	if not moving or not _in_cab or _speed_kmh < 8.0:
		_roll_baseline = roll
		_roll_armed = false
		return
	var transfer := absf(roll - _roll_baseline)
	_roll_baseline = lerpf(_roll_baseline, roll, 1.0 - exp(-dt / 0.30))
	if absf(roll) < 1.1:
		_roll_armed = true
	var lean := _roll_armed and absf(roll) > 2.4 and transfer > 1.45
	if lean:
		_roll_armed = false
	# Hard hits already have their own sound. Don't stack three noises on one bump.
	var bump := impact and jolt <= 1.35 and not (loaded and jolt > 1.15)
	if (lean or bump) and jolt <= 1.35 and _seat_squeak_cooldown <= 0.0:
		play_seat_squeak(bump)
		_seat_squeak_cooldown = _rng.randf_range(8.0, 15.0)


func update_state(
		speed_kmh: float, throttle_load: float, is_electric: bool, surface: String,
		in_cab: bool, drift_intensity: float = 0.0, rpm_norm: float = -1.0, turbo_active: bool = false,
		braking: bool = false, gear_idx: int = 1, low_gear: bool = false, reverse: bool = false,
		shift_dip: float = 0.0, max_kmh: float = 90.0, last_jolt: float = 0.0, body_roll_deg: float = 0.0,
		is_blizzard: bool = false, winch_pulling: bool = false, is_handbraking: bool = false, in_tunnel: bool = false,
		rf_jammed: bool = false, cargo_loaded: bool = false, dash_warning: bool = false, hour: float = 12.0,
		forest_proximity: float = 0.0, wheel_contact: bool = true, overheating: bool = false, burnout: bool = false) -> void:
	if _in_cab != in_cab or not _wheel_contact:
		_roll_baseline = body_roll_deg
		_roll_armed = false
	_wheel_contact = wheel_contact
	_speed_kmh = maxf(0.0, speed_kmh)
	_throttle_load = clampf(throttle_load, 0.0, 1.0)
	_is_electric = is_electric
	_surface = surface
	_in_cab = in_cab
	_in_tunnel = in_tunnel
	_rf_jammed = rf_jammed
	_burnout = burnout
	_drift_intensity = 1.0 if burnout else clampf(drift_intensity, 0.0, 1.0)
	_rpm_norm = clampf(rpm_norm if rpm_norm >= 0.0 else (_speed_kmh / 75.0 + _throttle_load * 0.45), 0.0, 1.0)
	_turbo_active = turbo_active
	_braking = braking
	_gear_idx = clampi(gear_idx, 1, 5)
	_low_gear = low_gear
	_reverse = reverse
	_shift_dip = clampf(shift_dip, 0.0, 1.0)
	_max_kmh = maxf(1.0, max_kmh)
	_is_blizzard = is_blizzard
	_winch_pulling = winch_pulling
	_hour = hour
	_forest_proximity = clampf(forest_proximity, 0.0, 1.0)
	var dt := get_physics_process_delta_time()
	_passby_cooldown = maxf(0.0, _passby_cooldown - dt)
	_update_chassis(dt, body_roll_deg, last_jolt, cargo_loaded)
	_update_dashboard(dt, dash_warning, overheating)
	_nature_call_cooldown = maxf(0.0, _nature_call_cooldown - dt)
	if _nature_call_cooldown <= 0.0 and voice_duck_factor > 0.92:
		_nature_call_cooldown = _rng.randf_range(3.0, 7.0)
		var nmix := compute_nature_mix(_surface, _forest_proximity, _is_blizzard, _in_cab, _in_tunnel, _speed_kmh)
		if bool(nmix.wildlife_allowed):
			var daytime := _hour >= 7.0 and _hour < 19.0
			if float(nmix.w_pine) >= 0.35:
				var pool := ["nature_winter_birds", "nature_wood_creak", "nature_winter_crow"] if daytime else ["nature_night_owl", "nature_wood_creak"]
				pool.erase(_last_nature_call)
				play_nature_call(pool[_rng.randi_range(0, pool.size() - 1)])
				_nature_call_cooldown = _rng.randf_range(24.0, 56.0)
			elif float(nmix.w_bay_ice) >= 0.45 and daytime and not _in_cab:
				play_nature_call("nature_gulls_distant")
				_nature_call_cooldown = _rng.randf_range(55.0, 110.0)
	if is_handbraking and not _was_handbraking:
		play_handbrake_pull()
	_was_handbraking = is_handbraking
	if _air_brake_cooldown > 0.0: _air_brake_cooldown -= dt
	if _sound.air and _was_fast and braking and _speed_kmh < 10.0 and _air_brake_cooldown <= 0.0:
		play_air_brake()
		_air_brake_cooldown = 4.0
	_was_fast = _was_fast or _speed_kmh > 22.0
	if _speed_kmh < 10.0: _was_fast = false


func _update_dashboard(dt: float, low_fuel: bool, overheating: bool) -> void:
	# Only announce a new condition. A second fault can still alert the driver.
	var alerts := int(low_fuel) | (int(overheating) << 1)
	_dash_warn_cooldown = maxf(0.0, _dash_warn_cooldown - dt)
	_dash_alerts &= alerts
	if alerts != _dash_alerts and _dash_warn_cooldown <= 0.0:
		play_dash_warning()
		_dash_alerts = alerts
		_dash_warn_cooldown = 6.0


func _play_sfx(key: String) -> void:
	if not _enabled or _sfx_pool.is_empty():
		return
	var stream: AudioStream = _sfx_streams.get(key, null) as AudioStream
	if stream == null:
		return
	var player: AudioStreamPlayer = _sfx_pool[_sfx_pool_idx]
	player.bus = "Master"
	player.volume_db = -14.5
	_sfx_pool_idx = (_sfx_pool_idx + 1) % _sfx_pool.size()
	player.stream = stream
	player.play()


func play_nature_call(key: String) -> void:
	if key not in ["nature_wood_creak", "nature_winter_crow", "nature_winter_birds", "nature_night_owl", "nature_gulls_distant"]:
		return
	last_sfx_key = key
	_last_nature_call = key
	var gain := _rng.randf_range(-24.0, -20.0) - (6.0 if _in_cab else 0.0)
	if key == "nature_gulls_distant": gain -= 10.0
	if key == "nature_wood_creak": gain -= 4.0
	_play_from(get_vehicle_sfx_stream(key), gain, _rng.randf_range(0.94, 1.04), _somewhere_around())


func play_horn() -> void:
	var stream := get_vehicle_sfx_stream(_sound.horn)
	_play_stream_on_bus(stream if stream != null else get_sfx_stream("air_horn"), -9.5, "WorldSfx", lerpf(1.0, _sound.body, 0.6))


func play_switch_click() -> void:
	last_sfx_key = "cab_toggle_switch"
	var stream := get_vehicle_sfx_stream(last_sfx_key)
	if stream != null: _play_stream_on_bus(stream, -11.5, "Master")
	else: _play_sfx("switch_click")


func play_seat_squeak(spring: bool = false) -> void:
	if not _in_cab: return
	last_sfx_key = "cab_seat_squeak" if spring else "cab_seat_leather"
	var gain := _rng.randf_range(-23.0, -20.0) + linear_to_db(voice_duck_factor)
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), gain, "WorldSfx", _rng.randf_range(0.89, 1.01) * _sound.body)


func play_suspension_thump() -> void:
	last_sfx_key = "suspension_thump"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -16.0, "WorldSfx", _rng.randf_range(0.94, 1.04) * _sound.body)


func play_cab_door() -> void:
	last_sfx_key = "cab_door_close"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -13.0, "WorldSfx", _sound.body)


func play_wiper_swipe() -> void:
	last_sfx_key = "wiper_swipe"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -16.0 if _in_cab else -24.0, "WorldSfx")


func play_handbrake_pull() -> void:
	last_sfx_key = "handbrake_pull"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -19.0 if _in_cab else -27.0, "WorldSfx", _rng.randf_range(0.93, 1.04))


func play_refuel(is_electric: bool = false) -> void:
	last_sfx_key = "lte_call_chime" if is_electric else "refuel_glug"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -12.5 if is_electric else -11.0, "Master" if is_electric else "VehicleWorld")


func play_cash_payout() -> void:
	last_sfx_key = "cash_payout"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -13.0, "WorldSfx", _sound.body)


func play_lte_chime() -> void:
	last_sfx_key = "lte_call_chime"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -13.0, "Master")


func play_ice_crack(breakthrough: bool = true) -> void:
	last_sfx_key = "ice_crack" if breakthrough else "ice_stress"
	var stream := get_vehicle_sfx_stream(last_sfx_key)
	_play_stream_on_bus(stream if stream != null else get_sfx_stream("ice_crack"),
		-12.0 if breakthrough else -18.0, "WorldSfx", _rng.randf_range(0.87, 1.06))


func play_winch_click() -> void:
	_play_stream(get_vehicle_sfx_stream("winch_click") if get_vehicle_sfx_stream("winch_click") != null else get_sfx_stream("winch_click"), -13.5)


func play_hitch_clunk() -> void:
	_play_stream(get_vehicle_sfx_stream("hitch_clunk") if get_vehicle_sfx_stream("hitch_clunk") != null else get_sfx_stream("hitch_clunk"), -13.0)


func play_air_brake() -> void:
	var stream := get_vehicle_sfx_stream("air_brake")
	if stream != null: _play_stream(stream, -25.0)

func play_traffic_passby(rel_speed_kmh: float = 80.0, car: Node3D = null) -> void:
	if _passby_cooldown > 0.0: return
	_passby_cooldown = 0.9
	last_sfx_key = "traffic_passby"
	var stream := get_vehicle_sfx_stream(last_sfx_key)
	var gain := lerpf(-19.0, -12.5, clampf(rel_speed_kmh / 120.0, 0.0, 1.0)) - (3.0 if _in_cab else 0.0)
	var pitch := clampf(0.85 + rel_speed_kmh / 220.0, 0.85, 1.35)
	if _enabled and car != null: _stage.ride(stream, gain, pitch, car)
	else: _play_stream_on_bus(stream, gain, "WorldSfx", pitch)

func play_dps_siren(post: Vector3 = Vector3.INF) -> void:
	last_sfx_key = "dps_siren_chirp"
	_play_from(get_vehicle_sfx_stream(last_sfx_key), -12.0, 1.0, post)

func play_crash_bump(jolt: float = 4.0) -> void:
	last_sfx_key = "vehicle_crash_bump"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), clampf(-15.5 + jolt * 0.6, -15.5, -9.5), "WorldSfx")

func play_cargo_rattle() -> void:
	last_sfx_key = "cargo_rattle"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -17.5, "WorldSfx", _rng.randf_range(0.9, 1.07))

func play_dash_warning() -> void:
	last_sfx_key = "dash_warning_beep"
	_play_stream_on_bus(get_vehicle_sfx_stream(last_sfx_key), -15.5, "Master")

func set_channel_volume(channel: String, linear_val: float) -> void:
	if not mixer_volumes.has(channel): return
	var val := clampf(linear_val, 0.0, 1.0)
	mixer_volumes[channel] = val
	var names := {"master":"Master", "engines":"Engines", "world":"WorldSfx", "voices":"Voices", "radio":"CabRadio"}
	var idx := AudioServer.get_bus_index(String(names[channel]))
	if idx >= 0:
		AudioServer.set_bus_mute(idx, val <= 0.005)
		AudioServer.set_bus_volume_db(idx, -80.0 if val <= 0.005 else linear_to_db(val))

func get_channel_volume(channel: String) -> float:
	return float(mixer_volumes.get(channel, 0.0))

func _apply_mixer_volumes() -> void:
	for channel in mixer_volumes.keys(): set_channel_volume(String(channel), float(mixer_volumes[channel]))

func to_save_dict() -> Dictionary:
	return {"mixer_volumes": mixer_volumes.duplicate(), "radio_station": radio_station}

func from_save_dict(data: Dictionary) -> void:
	var volumes: Dictionary = data.get("mixer_volumes", {})
	for channel in volumes: set_channel_volume(String(channel), float(volumes[channel]))
	set_radio_station(int(data.get("radio_station", 0)))

func set_radio_station(station: int) -> void:
	radio_station = posmod(station, RADIO.size())
	if _radio_player == null: return
	if radio_station == 0:
		_radio_player.stop()
	else:
		_radio_player.stream = get_vehicle_sfx_stream("radio_track_%d" % radio_station)
		var stream := _radio_player.stream
		if stream == null or stream.get_length() <= 0.0:
			push_error("Missing broadcast for %s" % radio_station_label())
			radio_station = 0
			return
		var now := Time.get_ticks_msec()
		if not _broadcasts.has(radio_station):
			_broadcasts[radio_station] = now
		_radio_player.play(fmod((now - _broadcasts[radio_station]) / 1000.0, stream.get_length()))

func cycle_radio_station() -> int:
	set_radio_station(radio_station + 1)
	return radio_station

func radio_station_label() -> String:
	return RADIO[radio_station]


# Fade in power so adjacent surfaces cross without a dip. Inactive layers
# stop decoding and resume at a new place in the recording on the next visit.
func _mix_bed(player: AudioStreamPlayer, gain: float, pitch: float, blend: float, random_start: bool = true) -> void:
	if player.stream == null: return
	if not player.playing:
		if gain < 0.0005: return
		player.volume_db = -80.0
		player.pitch_scale = pitch
		player.play(_rng.randf_range(0.0, player.stream.get_length() * 0.96) if random_start else 0.0)
	var current := db_to_linear(player.volume_db)
	var level := sqrt(lerpf(current * current, gain * gain, blend))
	if level < 0.0005 and gain < 0.0005:
		player.stop()
		return
	player.volume_db = linear_to_db(maxf(0.0001, level))
	player.pitch_scale = lerpf(player.pitch_scale, pitch, blend)


func _turbo() -> bool:
	return not _is_electric and (_turbo_active or (_sound.turbo and _throttle_load > 0.55 and _speed_kmh > 25.0))


func _drive_tone() -> AudioStreamWAV:
	if _drive_tones.has(_vehicle_index):
		return _drive_tones[_vehicle_index]
	var samples := PackedFloat32Array()
	samples.resize(int(MIX_RATE))
	var frequency := roundf(180.0 * float(_sound.body) * float(_sound.pitch))
	var harmonic := 0.18 if _is_electric else 0.36
	for i in samples.size():
		var phase := TAU * frequency * i / MIX_RATE
		samples[i] = 0.38 * (sin(phase) + harmonic * sin(phase * 2.0) + 0.09 * sin(phase * 3.0))
	var tone := _build_wav(samples)
	tone.loop_mode = AudioStreamWAV.LOOP_FORWARD
	tone.loop_end = samples.size()
	_drive_tones[_vehicle_index] = tone
	return tone


func _drive_gain() -> float:
	var motion := smoothstep(1.5, 15.0, _speed_kmh)
	if _is_electric:
		return motion * (0.009 + 0.032 * _throttle_load + (0.022 if _braking else 0.0))
	var transfer := 0.019 if TruckController.VEHICLES[_vehicle_index].all_wheel else 0.007
	return motion * transfer * (1.0 if _low_gear or _reverse else 0.55) * (1.0 - _shift_dip)


func _mix_environment(delta: float, duck: float, cab: float) -> void:
	# Two independent scales: road texture follows distance, gusts follow time.
	var speed := _speed_kmh if _wheel_contact else 0.0
	_road_distance += delta * speed / 3.6
	_wind_time += delta
	var grain := _variation.get_noise_2d(_road_distance / 9.0, 0.0)
	var roughness := _variation.get_noise_2d(_road_distance / 42.0, 17.0)
	var gust := _variation.get_noise_2d(_wind_time / 6.5, 37.0)
	var swell := _variation.get_noise_2d(_wind_time / 13.0, 85.0)
	var surface_mix := compute_surface_mix(_surface, 45.0 if _burnout else speed, _drift_intensity, _in_cab, _is_blizzard and not _in_tunnel)
	var pitch := float(surface_mix.tire_pitch) * (1.0 + grain * 0.035)
	var roll := float(_sound.tire) * cab * duck * (1.0 + 0.15 * grain + 0.24 * roughness)
	var blend := 1.0 - exp(-delta * 12.0)
	_mix_bed(_tire_snow_player, surface_mix.w_snow * roll * 0.17, pitch, blend)
	_mix_bed(_tire_asphalt_player, surface_mix.w_asphalt * roll * 0.145, pitch * 0.95, blend)
	_mix_bed(_tire_ice_player, surface_mix.w_ice * roll * 0.15, pitch * 1.06, blend)
	_mix_bed(_drift_skid_player, surface_mix.w_drift * roll * 0.15, 0.81 + _drift_intensity * 0.39, blend)
	_mix_bed(_winch_reel_player, 0.18 * duck * cab if _winch_pulling else 0.0, 1.0, blend)
	_mix_bed(_cab_heater_player, 0.044 * duck if _in_cab else 0.0, float(_sound.body), blend)
	_mix_bed(_rf_jammer_player, 0.10 * duck if _rf_jammed else 0.0, 1.0, blend)
	var reverse_beep: bool = _reverse and bool(_sound.beep)
	_mix_bed(_reverse_beeper_player, 0.15 * duck * cab if reverse_beep else 0.0, 1.0, blend, false)

	var nature := compute_nature_mix(_surface, _forest_proximity, _is_blizzard, _in_cab, _in_tunnel, _speed_kmh)
	var air := duck * (1.0 + 0.35 * gust + 0.18 * swell)
	var exposure := 0.32 if _surface in ["OPEN_ICE", "THIN_ICE"] else 0.14
	var wind := exposure * clampf(_speed_kmh / 70.0, 0.35, 1.3) * (0.45 if _in_cab else 1.0)
	if _is_blizzard: wind *= 1.45
	var slow := 1.0 - exp(-delta * (10.0 if _in_tunnel else 3.4))
	_mix_bed(_ambient_wind_player, 0.0 if _in_tunnel else wind * air * 0.14, 1.0 + 0.05 * gust, slow)
	_mix_bed(_blizzard_cab_player, surface_mix.w_blizzard * air * 0.15, 1.0 + 0.07 * gust, slow)
	_mix_bed(_nature_pine_player, nature.w_pine * air * cab * 0.13, 1.0 + 0.05 * swell, slow)
	_mix_bed(_nature_bay_ice_player, nature.w_bay_ice * duck * cab * 0.066 * (1.0 + 0.55 * swell), 0.96 + 0.06 * swell, slow)


func _tick_voice(delta: float) -> void:
	var voice_is_playing := _voice_player != null and _voice_player.playing
	if _voice_was_playing and not voice_is_playing:
		_voice_gap_ttl = 0.40
	_voice_was_playing = voice_is_playing
	if _voice_gap_ttl > 0.0:
		_voice_gap_ttl = maxf(0.0, _voice_gap_ttl - delta)
	if _voice_player != null and not voice_is_playing and _voice_gap_ttl <= 0.0 and not _voice_queue.is_empty():
		_start_voice()


func _process(delta: float) -> void:
	tunnel_reverb_wet = lerpf(tunnel_reverb_wet, 0.38 if _in_tunnel else 0.0, 1.0 - exp(-delta * 4.0))
	var alpha := 1.0 - exp(-delta * 5.0)
	_tick_voice(delta)
	var speaking := _voice_was_playing or _voice_gap_ttl > 0.0
	voice_duck_factor = lerpf(voice_duck_factor, compute_duck_target(speaking), alpha)
	if not _enabled:
		return
	if _motor_pending:
		_start_motor()
	if _tunnel_reverb != null: _tunnel_reverb.wet = tunnel_reverb_wet
	_start_mute_ttl = maxf(0.0, _start_mute_ttl - delta)
	var cold := 0.0
	if not _is_electric:
		var warm := minf(1.0, float(_warmth.get(_vehicle_index, 0.0)) + delta * (1.0 + _throttle_load) / 65.0)
		_warmth[_vehicle_index] = warm
		cold = (1.0 - warm) * (1.0 - smoothstep(0.0, 12.0, _speed_kmh))
	var mix := compute_engine_mix(_rpm_norm, _speed_kmh / _max_kmh, _throttle_load, _gear_idx, _low_gear, _reverse, _shift_dip, _is_electric)
	var duck := voice_duck_factor
	var cab_db := float(_sound.cab) if _in_cab else 0.0
	var attenuation := db_to_linear(cab_db)
	_mix_environment(delta, duck, attenuation)
	var drive_pitch := 0.52 + 1.9 * clampf(_speed_kmh / _max_kmh, 0.0, 1.0)
	_mix_bed(_drive_player, _drive_gain() * duck * attenuation, drive_pitch, alpha)
	if _radio_player != null:
		if radio_station > 0:
			if not _radio_player.playing: set_radio_station(radio_station)
			_radio_player.volume_db = lerpf(_radio_player.volume_db, -27.0 if speaking else -16.0, alpha)
		else:
			_radio_player.volume_db = lerpf(_radio_player.volume_db, -70.0, alpha)
			if _radio_player.volume_db <= -69.5: _radio_player.stop()
	if _engine_idle_player != null:
		var players := [_engine_idle_player, _engine_low_player, _engine_mid_player, _engine_high_player]
		var keys := ["w_idle", "w_low", "w_mid", "w_high"]
		var pitches := ["p_idle", "p_low", "p_mid", "p_high"]
		var ev_db := 0.0
		if _is_electric:
			var regen := 2.5 if _braking and _speed_kmh > 8.0 else 0.0
			ev_db = lerpf(-28.0, -6.5 + regen, smoothstep(0.0, 9.0, _speed_kmh))
		var sway := compute_engine_sway(_wind_time, _is_electric)
		for i in players.size():
			var p: AudioStreamPlayer = players[i]
			var gain := float(mix[keys[i]]) * duck
			var target_db := -70.0 if _start_mute_ttl > 0.0 else linear_to_db(maxf(0.001, gain)) + float(mix.load_db) - 7.5 + cab_db + ev_db + sway.y
			p.volume_db = lerpf(p.volume_db, target_db, alpha)
			p.pitch_scale = lerpf(p.pitch_scale, float(mix[pitches[i]]) * (1.0 + cold * 0.065) * sway.x, alpha)
		var rpm := clampf((_rpm_norm - 0.2) / 0.8, 0.0, 1.0)
		var turbo := _turbo()
		var turbo_target_db := (-26.0 + linear_to_db(maxf(0.01, duck)) + cab_db) if turbo else -60.0
		_turbo_player.volume_db = lerpf(_turbo_player.volume_db, turbo_target_db, alpha)
		_turbo_player.pitch_scale = lerpf(_turbo_player.pitch_scale, lerpf(0.85, 1.35, rpm), alpha)
	if _lowpass != null: _lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, float(_sound.cutoff) if _in_cab else 18500.0, alpha)


