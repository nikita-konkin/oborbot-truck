extends SceneTree
## Проверяет, что восемь новых сюжетных грузов строят видимую геометрию,
## не проваливаются в ящики по умолчанию и отличаются друг от друга.

var failures := 0


func _init() -> void:
	var fallback := _signature("crates")
	var plain_trees := _signature("trees")
	var seen := {}
	for kind in ["water", "tires", "discs", "fans", "frames", "antenna", "transformer", "festive"]:
		var signature := _signature(kind)
		_check(signature.y > 0, "Load '%s' does not build any visible geometry" % kind)
		_check(signature != fallback, "Load '%s' falls back to the default crates" % kind)
		_check(not seen.has(signature), "Load '%s' looks identical to load '%s'" % [kind, String(seen.get(signature, "?"))])
		seen[signature] = kind
	_check(_signature("festive") != plain_trees, "Festive load does not add cargo over the plain trees")
	_check_festive_contents()
	print("Cargo loads failures ", failures)
	quit(1 if failures else 0)


func _signature(kind: String) -> Vector2i:
	var body := Node3D.new()
	var cargo := CargoVisualizer.new()
	cargo.stow(kind, 0, body)
	var signature := Vector2i.ZERO
	if cargo._model != null and cargo._model.mesh is ArrayMesh:
		var mesh := cargo._model.mesh as ArrayMesh
		if kind in ["trees", "festive"]:
			var needles := false
			for i in mesh.get_surface_count():
				var material := mesh.surface_get_material(i) as StandardMaterial3D
				if material.albedo_texture != null and material.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR:
					needles = mesh.surface_get_array_len(i) > 4000
			_check(needles, kind + " lacks textured spruce boughs")
		var indices := 0
		for surface in mesh.get_surface_count():
			indices += mesh.surface_get_array_len(surface)
		signature = Vector2i(mesh.get_surface_count(), indices)
	body.free()
	return signature


func _check_festive_contents() -> void:
	var colors := _festive_colors()
	_check(_has_color(colors, Color("c9353b")) and _has_color(colors, Color("f4efe6")), "Festive load lacks striped red/white candy arches")
	_check(_has_color(colors, Color("5d7a55")), "Festive load omits the garland transformer")
	_check(_has_color(colors, Color("d98a2b")), "Festive transformer lacks tie-down straps")


func _festive_colors() -> Array[Color]:
	var body := Node3D.new()
	var cargo := CargoVisualizer.new()
	cargo.stow("festive", 14, body)
	var bounds := cargo._model.transform * cargo._model.get_aabb()
	_check(maxf(absf(bounds.position.x), absf(bounds.end.x)) < 1.15, "Festive load crosses the KAMAZ side boards")
	_check(bounds.end.z < 2.45, "Festive load sticks through the rear of the shorter bed")
	var colors: Array[Color] = []
	if cargo._model != null and cargo._model.mesh is ArrayMesh:
		var mesh := cargo._model.mesh as ArrayMesh
		for i in mesh.get_surface_count():
			var material := mesh.surface_get_material(i) as StandardMaterial3D
			if material != null and material.albedo_texture == null:
				colors.append(material.albedo_color)
	body.free()
	return colors


func _has_color(colors: Array[Color], target: Color) -> bool:
	for color in colors:
		if color.is_equal_approx(target):
			return true
	return false


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
