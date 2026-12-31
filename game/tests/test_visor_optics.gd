extends SceneTree
## Checks that the garage sells the helmet optics and that the cab zoom obeys
## the purchase and the helmet.

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if "oborbot-verify-scene-" not in OS.get_user_data_dir():
		quit(2)
		return
	var game: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for i in 5:
		await physics_frame
	_check(_closest(game) == CabView.FOV_HELMET, "The helmet without optics does not stop at its own zoom")
	game.economy.rubles = 9000
	game.career.buy_upgrade("vr_optics", game.economy)
	_check(_closest(game) == CabView.FOV_OPTICS, "The bought optics do not reach the cab")
	game._set_vr_visor(false, false)
	_check(_closest(game) == CabView.FOV_REST, "The cab zooms without the helmet")
	game._set_vr_visor(true, false)
	_check(_closest(game) == CabView.FOV_OPTICS, "The helmet put back on does not zoom again")
	print("Visor optics failures ", _failures)
	quit(1 if _failures else 0)


func _closest(game: Node) -> float:
	game.truck._view.zoom(-100.0)
	return game.truck._view.fov


func _check(passed: bool, message: String) -> void:
	if not passed:
		_failures += 1
		printerr(message)
