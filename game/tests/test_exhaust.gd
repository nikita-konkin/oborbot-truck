extends SceneTree
## Проверяет, что пар из выхлопной трубы виден и в темноте.

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var effects := WheelEffects.new()
	root.add_child(effects)
	var steam: GPUParticles3D = effects.find_child("ExhaustSteam", true, false)
	_check(steam.draw_pass_1.surface_get_material(0).shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED, "Exhaust steam does not stay visible in the dark")
	print("Exhaust failures ", failures)
	effects.free()
	quit(1 if failures else 0)


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
