class_name ViewerVote
extends RefCounted
## One timed ballot of the viewers: each author has one voice and may change it.

const CHOICES := 3

var left := 0.0
var _ballots := {}


func open(seconds: float) -> void:
	left = seconds
	_ballots.clear()


func is_open() -> bool:
	return left > 0.0


func cast(author: String, choice: int) -> void:
	if is_open() and choice >= 1 and choice <= CHOICES:
		_ballots[author] = choice


func count(choice: int) -> int:
	return _ballots.values().count(choice)


func total() -> int:
	return _ballots.size()


func winner() -> int:
	var best := 0
	for choice in range(1, CHOICES + 1):
		if count(choice) > (count(best) if best else 0):
			best = choice
	return best


func step(delta: float) -> bool:
	if not is_open():
		return false
	left = maxf(0.0, left - delta)
	return left == 0.0
