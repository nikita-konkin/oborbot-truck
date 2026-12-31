extends RefCounted
## Старт с форсажем: нос на секунду приподнимается над задней осью и опускается.

const LAUNCH_KMH := 15.0
const SECONDS := 1.3
const PITCH := 0.055
const TRIKE := 0.35
const TOWING := 0.35
const LOADED := 0.4
const SLIPPERY := 2.5
const DRY := 8.8

var _age := SECONDS
var _reach := 0.0
var _turbo := false


func reach(grip: float, load: float, towing: bool, trike: bool) -> float:
	return PITCH * clampf((grip - SLIPPERY) / (DRY - SLIPPERY), 0.0, 1.0) * lerpf(1.0, LOADED, load) * (TOWING if towing else 1.0) * (TRIKE if trike else 1.0)


func step(delta: float, turbo: bool, kmh: float, pitch: float) -> void:
	if turbo and not _turbo and kmh < LAUNCH_KMH and _age >= SECONDS:
		_age = 0.0
		_reach = pitch
	_turbo = turbo
	_age = minf(SECONDS, _age + delta)


func angle() -> float:
	return _reach * pow(maxf(0.0, sin(PI * _age / SECONDS)), 0.6)
