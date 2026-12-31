class_name SteeringColumn
extends RefCounted
## Turns a pressed key into a driver's hand movement: a tap nudges the wheel,
## a held key winds it to the lock, a skid gets the quickest answer, and the
## visible wheel follows at a speed human hands can keep up with.

const FOLLOW := 10.5
const FIRST_RATE := 0.70
const CRUISE_RATE := 0.35
const CRUISE_MPS := 25.0
const WIND_UP := 4.1
const RETURN_RATE := 3.6
const SKID_DEG := 6.0
const TURN_RAD := 2.4
const HANDLEBAR_RAD := 0.5
const HAND_SPEED := 5.5
const SKID_HAND_SPEED := 11.0
const HAND_FOLLOW := 12.0

var angle := 0.0
var _held := 0.0
var _side := 0.0
var _analog := false


func advance(current: float, axis: float, delta: float, speed: float, skid: bool) -> float:
	var partial := absf(axis) > 0.0 and absf(axis) < 1.0
	_analog = partial or (_analog and (axis != 0.0 or absf(current) > 0.01))
	_held = _held + delta if axis == _side else delta
	_side = axis
	if _analog or skid:
		return follow(current, axis, delta)
	if axis == 0.0:
		return move_toward(current, 0.0, RETURN_RATE * delta)
	if current * axis < 0.0:
		return move_toward(current, 0.0, 2.0 * RETURN_RATE * delta)
	var first := lerpf(FIRST_RATE, CRUISE_RATE, clampf(speed / CRUISE_MPS, 0.0, 1.0))
	return move_toward(current, axis, (first + WIND_UP * _held) * delta)


func turn(steer: float, delta: float, handlebar: bool, skid: bool) -> void:
	var target := -steer * (HANDLEBAR_RAD if handlebar else TURN_RAD)
	var step := (target - angle) * (1.0 - exp(-delta * HAND_FOLLOW))
	var limit := (SKID_HAND_SPEED if skid else HAND_SPEED) * delta
	angle += clampf(step, -limit, limit)


static func follow(current: float, axis: float, delta: float) -> float:
	return lerpf(current, axis, 1.0 - exp(-delta * FOLLOW))


static func is_skid(axis: float, drift_deg: float, drifting: bool, handbrake: bool) -> bool:
	return handbrake or drifting or (absf(drift_deg) > SKID_DEG and axis * drift_deg > 0.0)
