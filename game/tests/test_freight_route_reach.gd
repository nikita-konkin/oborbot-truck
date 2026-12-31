extends SceneTree
## Проверяет, что грузовые рейсы физически доезжают до ГСК «У Деда» и КПП «Стрельна».
## These two hubs sit on short stub roads; in the freight graph (highway/dam/secondary,
## no forest_trail) the stubs used to be pruned, so the hub snapped to the highway
## ~107 m away and the freight truck stopped that far short of the gate.

const FREIGHT_KINDS := ["highway", "dam", "secondary"]
const MAX_APPROACH_M := 30.0

var failures := 0
var world: WorldBuilder


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	world = WorldBuilder.new()
	root.add_child(world)
	var planner := RoutePlanner.new(8.0, 24.0, FREIGHT_KINDS)
	planner.build_graph(world)
	await physics_frame
	await physics_frame
	var home := world.poi_position("sestroretsk_garage")
	for id in ["gsk_u_deda", "kpp_strelna"]:
		var goal := world.poi_position(id)
		var inbound := planner.compute_route(home, goal)
		var inbound_gap := inbound[-2].distance_to(inbound[-1]) if inbound.size() >= 2 else INF
		_check(inbound_gap < MAX_APPROACH_M, "Freight route to %s ends %0.1f m short of the gate" % [id, inbound_gap])
		var outbound := planner.compute_route(goal, home)
		var outbound_gap := outbound[0].distance_to(outbound[1]) if outbound.size() >= 2 else INF
		_check(outbound_gap < MAX_APPROACH_M, "Freight route from %s leaves %0.1f m off the road" % [id, outbound_gap])
	world.queue_free()
	await process_frame
	print("Freight route reach failures ", failures)
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
