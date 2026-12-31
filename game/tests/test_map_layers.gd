extends SceneTree

func _init() -> void:
	var layers := preload("res://scripts/map_layers.gd").new()
	var errors := []
	if layers.caption(3, false, 1.0, false) or not layers.caption(3, true, 1.0, false):
		errors.append("overview")
	for area in [Rect2(900, 20, 206, 446), Rect2(64, 900, 880, 146)]:
		for box: Rect2 in layers.buttons(area).values():
			if not area.encloses(box):
				errors.append("overflow")
		layers.press(area, layers.buttons(area).races.get_center())
		if layers.enabled("races"):
			errors.append("races")
		layers.press(area, layers.buttons(area).all.get_center())
		if not layers.enabled("races"):
			errors.append("restore")
	layers.toggle("all")
	layers.toggle("labels")
	layers.toggle("labels")
	var loaded := preload("res://scripts/map_layers.gd").new()
	loaded.restore(JSON.parse_string(JSON.stringify(layers.save())))
	if loaded.enabled("places") or loaded.caption(2, false, 2.0, true) or not loaded.caption(0, false, 1.0, false):
		errors.append("saved preferences")
	if not loaded.caption(3, true, 1.0, false):
		errors.append("hover")
	print("Map layers failures ", errors)
	quit(0 if errors.is_empty() else 1)
