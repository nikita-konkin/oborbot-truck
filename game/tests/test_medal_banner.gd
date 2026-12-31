extends SceneTree
## Проверяет, что плашка медали не накрывает строку уведомления.

const SCREENS: Array[Vector2] = [Vector2(1920, 1080), Vector2(1600, 900), Vector2(1280, 720)]

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var view := HudController.HudView.new()
	view.hud = HudController.new()
	root.add_child(view)
	view.hud.show_notice("ПОДВОЗ ТОПЛИВА", "Платный эвакуатор «Нева-Сервис» · топливо +42%")
	var hits := SCREENS.filter(func(screen: Vector2) -> bool:
		view.size = screen
		return view.medal_rect().intersects(view.notice_rect()))
	_check(hits.is_empty(), "Medal banner did not stay clear of the notice at %s" % [hits])
	print("Medal banner failures ", failures)
	view.hud.free()
	view.free()
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
