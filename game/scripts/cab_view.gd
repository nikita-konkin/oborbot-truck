class_name CabView
extends RefCounted
## The driver's own look around the cab: the head turns with the mouse only
## while the right button is held and glides back to the road when released.
## The wheel zooms only through the helmet, and the bought optics carry it much
## further. A deep zoom also raises the resting gaze from the wheel to the road.

const YAW_LIMIT := deg_to_rad(150.0)
const PITCH_DOWN := deg_to_rad(-60.0)
const PITCH_UP := deg_to_rad(50.0)
const REST_PITCH := deg_to_rad(-11.0)
const REST_YAW_LIMIT := deg_to_rad(20.0)
const SIDE_VIEW := deg_to_rad(44.0)
const SENSITIVITY := 0.004
const FOV_HELMET := 60.0
const FOV_OPTICS := 20.0
const FOV_FAR := 95.0
const FOV_REST := 80.0
const ZOOM_RATIO := 1.1
const EASE := 14.0
const NEAR := 0.03

var fov := FOV_REST
var _span := Vector2(FOV_HELMET, FOV_FAR)
var _rest := Vector2(0.0, REST_PITCH)
var _aim := _rest
var _look := _rest


func handle(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: zoom(-1.0)
			MOUSE_BUTTON_WHEEL_DOWN: zoom(1.0)
			MOUSE_BUTTON_MIDDLE: recenter()


func look(relative: Vector2) -> void:
	var pace := SENSITIVITY * minf(1.0, fov / FOV_REST)
	_aim = Vector2(clampf(_aim.x - relative.x * pace, -YAW_LIMIT, YAW_LIMIT),
		clampf(_aim.y - relative.y * pace, PITCH_DOWN, PITCH_UP))


func wear(helmet: bool, optics: bool) -> void:
	_span = Vector2(FOV_OPTICS if optics else FOV_HELMET, FOV_FAR) if helmet else Vector2(FOV_REST, FOV_REST)
	fov = clampf(fov, _span.x, _span.y)


func zoom(steps: float) -> void:
	fov = clampf(fov * pow(ZOOM_RATIO, steps), _span.x, _span.y)


func recenter() -> void:
	_aim = _rest
	fov = FOV_REST


## Returns the gaze to the road without discarding the helmet zoom. Used when
## the right mouse button is released so the head glides forward.
func recenter_gaze() -> void:
	_aim = _rest


func face(mate: float) -> void:
	_rest.x = -clampf(mate - SIDE_VIEW, 0.0, REST_YAW_LIMIT)
	recenter()
	snap()


func snap() -> void:
	_look = _aim


func advance(delta: float) -> void:
	_look = _look.lerp(_aim, 1.0 - exp(-delta * EASE))


func basis() -> Basis:
	var way := _look - _rest * clampf((FOV_REST - fov) / (FOV_REST - FOV_OPTICS), 0.0, 1.0)
	return Basis.from_euler(Vector3(way.y, way.x, 0.0))
