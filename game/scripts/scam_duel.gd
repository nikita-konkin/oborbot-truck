class_name ScamDuel
extends RefCounted
## One duel with a radio scammer: an offer, then a hunt for his hopping signal.
## The marker sweeps the strip and a press inside the band catches the scammer.
## Without the antiscam upgrade the answer is a fair coin. Time and randomness come from outside.

signal settled(victory: bool)

enum Phase {OFFER, PLAY, WON, LOST, GONE}

const OFFER_S := 8.0
const PLAY_S := 10.0
const RESULT_S := 2.5
const FLASH_S := 0.6
const TRIES := 5
const BANDS: Array[float] = [0.26, 0.2, 0.15]
const LEVELS := 10

var phase := Phase.OFFER
var prompt: String
var antiscam := false
var caught := 0
var tries := TRIES
var hit := false
var flash := 0.0
var _level: int
var _rng: RandomNumberGenerator
var _clock := 0.0
var _centre := 0.0
var _accuracy := 0.0


func _init(level: int, rng: RandomNumberGenerator, words: String, antiscam: bool = false) -> void:
	_level = clampi(level, 0, LEVELS)
	_rng = rng
	prompt = words
	self.antiscam = antiscam


func press() -> void:
	if phase == Phase.OFFER:
		if antiscam:
			phase = Phase.PLAY
			_clock = 0.0
			_hop()
		else:
			_settle(_rng.randf() < 0.5)
	elif phase == Phase.PLAY:
		_strike()


func step(delta: float) -> void:
	_clock += delta
	flash = maxf(0.0, flash - delta)
	if phase == Phase.OFFER and _clock >= OFFER_S:
		phase = Phase.GONE
	elif phase == Phase.PLAY and _clock >= PLAY_S:
		_settle(false)
	elif phase in [Phase.WON, Phase.LOST] and _clock >= RESULT_S:
		phase = Phase.GONE


func over() -> bool:
	return phase == Phase.GONE


func left() -> float:
	return clampf(1.0 - _clock / (OFFER_S if phase == Phase.OFFER else PLAY_S), 0.0, 1.0)


func marker() -> float:
	return pingpong(_clock * (0.7 + 0.03 * _level), 1.0)


func band() -> Vector2:
	var half := _width() / 2.0
	return Vector2(_centre - half, _centre + half)


func reward() -> int:
	return roundi((250.0 + 250.0 * _accuracy / BANDS.size() + 10.0 * _level) / 10.0) * 10


func penalty() -> int:
	return 6 + floori(4.0 * _level / LEVELS)


func tally(count: int) -> String:
	var tens := count % 100
	var ones := count % 10
	if ones == 1 and tens != 11:
		return "%d токен" % count
	if ones in [2, 3, 4] and tens not in [12, 13, 14]:
		return "%d токена" % count
	return "%d токенов" % count


func _width() -> float:
	return BANDS[mini(caught, BANDS.size() - 1)] * (1.0 - 0.02 * _level)


func _strike() -> void:
	var miss := absf(marker() - _centre) / (_width() / 2.0)
	hit = miss <= 1.0
	flash = FLASH_S
	tries -= 1
	if hit:
		_accuracy += 1.0 - miss
		caught += 1
	if caught == BANDS.size():
		_settle(true)
	elif caught + tries < BANDS.size():
		_settle(false)
	else:
		_hop()


func _hop() -> void:
	var half := _width() / 2.0
	var spot := _rng.randf_range(0.5 + half, 1.0 - half)
	_centre = spot if marker() < 0.5 else 1.0 - spot


func _settle(victory: bool) -> void:
	phase = Phase.WON if victory else Phase.LOST
	_clock = 0.0
	settled.emit(victory)
