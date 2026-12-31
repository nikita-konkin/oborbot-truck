extends Node
## Plays short world noises from the place they happen in, so the driver hears their side.

const SPEAKERS := 5
const SIDE_STRENGTH := 1.6
const PANNING_LOSS_DB := 3.0
const FULL_BAND_HZ := 20500.0

var _speakers: Array[AudioStreamPlayer3D] = []
var _carriers := {}
var _next := 0


func _ready() -> void:
	for index in SPEAKERS:
		var speaker := AudioStreamPlayer3D.new()
		speaker.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
		speaker.attenuation_filter_cutoff_hz = FULL_BAND_HZ
		speaker.panning_strength = SIDE_STRENGTH
		speaker.bus = "WorldSfx"
		add_child(speaker)
		_speakers.append(speaker)


func _process(_delta: float) -> void:
	for speaker: AudioStreamPlayer3D in _carriers.keys():
		if speaker.playing and is_instance_valid(_carriers[speaker]):
			speaker.global_position = _carriers[speaker].global_position
		else:
			_carriers.erase(speaker)


func sound(stream: AudioStream, gain_db: float, pitch: float, place: Vector3) -> AudioStreamPlayer3D:
	var speaker := _speakers[_next]
	_next = (_next + 1) % SPEAKERS
	_carriers.erase(speaker)
	speaker.stream = stream
	speaker.volume_db = gain_db + PANNING_LOSS_DB
	speaker.pitch_scale = pitch
	speaker.global_position = place
	speaker.play()
	return speaker


func ride(stream: AudioStream, gain_db: float, pitch: float, carrier: Node3D) -> void:
	_carriers[sound(stream, gain_db, pitch, carrier.global_position)] = carrier
