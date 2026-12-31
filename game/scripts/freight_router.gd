extends RefCounted
## Plans trips of scripted trucks off the main thread, one at a time, over its own
## graph of drivable roads, so that a long route never stalls a frame.

const Planner := preload("res://scripts/route_planner.gd")
const LanePath := preload("res://scripts/lane_path.gd")
const KINDS := ["highway", "dam", "secondary"]
const CELL_M := 8.0
const STEP_M := 24.0
const APPROACH_M := 45.0

var _world: WorldBuilder
var _planner: Planner = null
var _queue: Array[Dictionary] = []
var _job := {}
var _task := -1


func _init(world: WorldBuilder) -> void:
	_world = world


func ask(from: Vector2, to: Vector2, heading: Vector2, offset: float, short: float, done: Callable, parking := LanePath.PARK_M) -> void:
	_queue.append({"from": from, "to": to, "heading": heading, "offset": offset, "short": short, "parking": parking, "done": done, "path": null})


func step() -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_job.done.call(_job.path)
	if _task < 0 and not _queue.is_empty():
		_job = _queue.pop_front()
		_task = WorkerThreadPool.add_task(_plan.bind(_job))


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_job.done.call(_job.path)
	if _queue.is_empty():
		return
	if _planner == null:
		_planner = Planner.new(CELL_M, STEP_M, KINDS)
		_planner.build_graph(_world)
	var batch := _queue.duplicate()
	_queue.clear()
	var routes: Array[PackedVector2Array] = []
	routes.resize(batch.size())
	for i in batch.size():
		var job: Dictionary = batch[i]
		var from: Vector2 = job.from
		var route := _planner.compute_route(Vector3(from.x, 0.0, from.y), Vector3(job.to.x, 0.0, job.to.y))
		route.remove_at(route.size() - 1)
		routes[i] = route
	WorkerThreadPool.wait_for_group_task_completion(
		WorkerThreadPool.add_group_task(_build_lane.bind(batch, routes), batch.size(), mini(8, batch.size()), true, "Freight lanes"))
	for job: Dictionary in batch:
		job.done.call(job.path)


func _build_lane(i: int, batch: Array, routes: Array[PackedVector2Array]) -> void:
	var route := routes[i]
	if route.size() > 2 and route[0].distance_to(route[1]) < APPROACH_M:
		var job: Dictionary = batch[i]
		job.path = LanePath.new(route, job.heading, job.offset, job.short, false, job.parking)


func close() -> void:
	_queue.clear()
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


func _plan(job: Dictionary) -> void:
	if _planner == null:
		_planner = Planner.new(CELL_M, STEP_M, KINDS)
		_planner.build_graph(_world)
	var from: Vector2 = job.from
	var route := _planner.compute_route(Vector3(from.x, 0.0, from.y), Vector3(job.to.x, 0.0, job.to.y))
	route.remove_at(route.size() - 1)
	if route.size() > 2 and route[0].distance_to(route[1]) < APPROACH_M:
		job.path = LanePath.new(route, job.heading, job.offset, job.short, false, job.parking)
