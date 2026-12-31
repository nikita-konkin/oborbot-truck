extends RefCounted
## Patience of a scripted driver blocked by the player. After a while the driver
## reverses a little, so two vehicles never lock each other on the road.

const WAIT_S := 4.0
const BACK_S := 3.5
const BACK_MPS := 3.0

var _waited := 0.0


func retreat(delta: float, blocked: bool) -> float:
	if _waited < WAIT_S:
		_waited = _waited + delta if blocked else 0.0
		return 0.0
	_waited += delta
	if _waited >= WAIT_S + BACK_S:
		_waited = 0.0
	return BACK_MPS * delta
