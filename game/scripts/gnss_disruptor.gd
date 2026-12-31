extends RefCounted
## Finite, recurring GPS/ГЛОНАСС outages while a route is active. Radiotekhnik's
## broadband jammer fades the minimap route: a glitch warns, then the route cuts
## out until the signal returns. Buying Nikita's amplifier-filter blocks it.

const OK := 0
const GLITCH := 1
const OUTAGE := 2

const GLITCH_S := 6.0
const OUTAGE_S := 12.0
const FIRST_MIN_S := 30.0
const FIRST_MAX_S := 55.0
const RECUR_MIN_S := 75.0
const RECUR_MAX_S := 140.0

var phase := OK
var timer := 0.0
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	_rng = rng
	timer = _rng.randf_range(FIRST_MIN_S, FIRST_MAX_S)


func step(delta: float, active: bool, protected: bool) -> int:
	if protected:
		phase = OK
		timer = _rng.randf_range(RECUR_MIN_S, RECUR_MAX_S)
		return OK
	if not active:
		phase = OK
		return OK
	timer -= delta
	match phase:
		OK:
			if timer <= 0.0:
				phase = GLITCH
				timer = GLITCH_S
		GLITCH:
			if timer <= 0.0:
				phase = OUTAGE
				timer = OUTAGE_S
		OUTAGE:
			if timer <= 0.0:
				phase = OK
				timer = _rng.randf_range(RECUR_MIN_S, RECUR_MAX_S)
	return phase
