extends RefCounted
## The wheels of one body in the roadside heaps. They climb the snow, the snow
## brakes the body and nudges it back, and a light vehicle that crawls into a
## heap loses its pull until it backs out the way it came.

const RIDE := 0.7
const LIFT_MPS := 1.2
const CREST_M := 0.5
const PUSH := 6.0
const DRAG := 1.2
const BRUSH := 0.3
const NUDGE := 3.0
const BITE := 8.0
const LIGHT_KG := 3500.0
const HEAVY_KG := 4200.0
const CRAWL_MPS := Vector2(1.5, 4.0)

var _lifts := PackedFloat32Array()
var _heaps := PackedVector3Array()
var _entry := 0.0


func _init(wheels: int) -> void:
	_lifts.resize(wheels)
	_heaps.resize(wheels)


func clear() -> void:
	_heaps.fill(Vector3.ZERO)


# How far a wheel stood above the ground, so its ray still has to find it.
func lift(wheel: int) -> float:
	return _lifts[wheel]


# How far the snow under a wheel holds it above the ground.
func climb(body: RigidBody3D, wheel: int, hit: Vector3, world: WorldBuilder, delta: float) -> float:
	if world != null and world.banks != null:
		_heaps[wheel] = world.banks.heap(hit)
	var heap := _heaps[wheel]
	_lifts[wheel] = move_toward(_lifts[wheel], heap.y * RIDE, LIFT_MPS * delta)
	if heap.y > 0.0:
		body.apply_force(Vector3(-heap.x, 0.0, -heap.z) * body.mass * NUDGE / _heaps.size(),
			Vector3(hit.x, body.to_global(body.center_of_mass).y, hit.z) - body.global_position)
	return _lifts[wheel]


func drag(body: RigidBody3D, share: float = 1.0) -> void:
	var depth := _depth()
	if depth <= 0.0:
		_entry = 0.0
		return
	var velocity := Vector3(body.linear_velocity.x, 0.0, body.linear_velocity.z)
	var speed := velocity.length()
	if speed > 0.0:
		body.apply_central_force(-velocity / speed * body.mass * share * depth * lerpf(BRUSH, 1.0, _square(velocity))
			* (PUSH * minf(speed * 2.0, 1.0) + DRAG * speed))


# The share of the engine that still reaches the ground.
func pull(body: RigidBody3D, throttle: float) -> float:
	var depth := _depth()
	if depth <= 0.0:
		return 1.0
	var ahead := -body.global_basis.z
	var speed := body.linear_velocity.dot(ahead)
	if _entry == 0.0:
		_entry = signf(speed) if absf(speed) > 0.3 else signf(throttle)
	if signf(throttle) != _entry:
		return 1.0
	return 1.0 - (clampf((HEAVY_KG - body.mass) / (HEAVY_KG - LIGHT_KG), 0.0, 1.0)
		* (1.0 - smoothstep(CRAWL_MPS.x, CRAWL_MPS.y, absf(speed))) * minf(depth * BITE, 1.0) * _square(ahead))


func _depth() -> float:
	var sum := 0.0
	for heap in _heaps:
		sum += minf(heap.y / CREST_M, 1.0)
	return sum / maxf(_heaps.size(), 1.0)


# How squarely a heading meets the heaps under the wheels, from along to across.
func _square(heading: Vector3) -> float:
	var flat := Vector2(heading.x, heading.z).normalized()
	var sum := 0.0
	var weight := 0.0
	for heap in _heaps:
		var rise := Vector2(heap.x, heap.z)
		if not rise.is_zero_approx():
			sum += absf(flat.dot(rise.normalized())) * heap.y
			weight += heap.y
	return sum / weight if weight > 0.0 else 0.0
