extends RefCounted
## Сменное оборудование для цеха и дорожной модели.

const ROOT_NAME := "TuningVisuals"
const Fleet := preload("res://scripts/fleet.gd")
const Parts := preload("res://scripts/parts.gd")
const Paint := preload("res://scripts/paint.gd")
const ROOF_MOUNTS := [
	Vector3(0.0, 2.56, -1.1),
	Vector3(0.0, 1.79, -0.94),
	Vector3(0.0, 3.24, -0.44),
	Vector3(0.0, 2.78, -1.1),
	Vector3(0.0, 4.01, -2.0),
	Vector3(0.0, 2.14, -1.5),
	Vector3(0.0, 2.82, -0.96),
]
const METAL := Color(0.22, 0.24, 0.25)
const TRIM := Color(0.72, 0.62, 0.40)


static func roof_mount(index: int) -> Vector3:
	if index >= Fleet.FIRST:
		return Fleet.MODELS[index - Fleet.FIRST].roof
	return ROOF_MOUNTS[index]


static func apply(visual: Node3D, index: int, installed: Dictionary) -> void:
	var previous := visual.get_node_or_null(NodePath(ROOT_NAME))
	if previous != null:
		previous.free()
	for node in visual.get_children():
		if node is MeshInstance3D and node.name.begins_with("Wheel_"):
			var details := node.get_node_or_null("TuningWheelDetails")
			if details != null:
				details.free()
	var kit := Node3D.new()
	kit.name = ROOT_NAME
	visual.add_child(kit)
	var bounds := _bounds(visual)
	var body := int(installed.get("body", 0))
	var wheels := int(installed.get("wheels", 0))
	Paint.apply(visual, index, Paint.read(installed.get("paint")))
	if body > 0:
		_bullbar(kit, bounds, body == 2, index)
		if body == 2:
			_expedition(kit, bounds, index)
	if installed.get("heavy_winch") == 1:
		_winch(kit, bounds, body > 0, index)
	if wheels > 0:
		_wheel_details(visual, wheels)
	if int(installed.get("roof_lightbar", 0)) > 0:
		_lightbar(kit, index)


static func stance(visual: Node3D, index: int, installed: Dictionary) -> float:
	var lift: float = Parts.ratios(installed, index).lift
	for node in visual.get_children():
		if node is MeshInstance3D and node.name.begins_with("Wheel_"):
			if not node.has_meta("factory"):
				node.set_meta("factory", node.position)
			node.position = node.get_meta("factory") + Vector3.DOWN * lift
	return lift


static func lights(visual: Node3D, on: bool) -> void:
	var kit := visual.get_node_or_null(NodePath(ROOT_NAME))
	if kit == null:
		return
	var bar := kit.get_node_or_null("RoofLightbar")
	if bar == null:
		return
	for child in bar.get_children():
		if child is MeshInstance3D and child.name == "Lenses":
			var material := (child as MeshInstance3D).material_override as StandardMaterial3D
			if material != null:
				material.emission_enabled = on
				material.emission_energy_multiplier = 1.95 if on else 0.0


static func _bounds(visual: Node3D) -> AABB:
	var box := AABB()
	var found := false
	for node in visual.get_children():
		if not node is MeshInstance3D:
			continue
		var mesh := node as MeshInstance3D
		if mesh.mesh == null or mesh.name.begins_with("Wheel_"):
			continue
		var part := mesh.transform * mesh.mesh.get_aabb()
		if not found:
			box = part
			found = true
		else:
			box = box.merge(part)
	if not found:
		return AABB(Vector3(-0.9, 0.0, -2.0), Vector3(1.8, 2.0, 4.0))
	return box


static func _material(color: Color, metallic: float = 0.0, roughness: float = 0.48) -> StandardMaterial3D:
	var result := StandardMaterial3D.new()
	result.albedo_color = color
	result.metallic = metallic
	result.roughness = roughness
	return result


static func _mesh(parent: Node3D, name: String, shape: PrimitiveMesh, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = name
	part.mesh = shape
	part.position = position
	part.rotation = rotation
	part.material_override = material
	parent.add_child(part)
	return part


static func _box(parent: Node3D, name: String, size: Vector3, position: Vector3, material: Material) -> MeshInstance3D:
	var shape := BoxMesh.new()
	shape.size = size
	return _mesh(parent, name, shape, position, material)


static func _cylinder(parent: Node3D, name: String, radius: float, height: float, position: Vector3, material: Material, rotation: Vector3 = Vector3.ZERO, sides: int = 16) -> MeshInstance3D:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.height = height
	shape.radial_segments = sides
	return _mesh(parent, name, shape, position, material, rotation)


static func _bullbar(parent: Node3D, bounds: AABB, expedition: bool, index: int) -> void:
	var front := bounds.position.z - 0.10
	var width: float = [1.40, 0.68, 1.32, 1.38, 1.52, 0.87, 1.02][index] if index < Fleet.FIRST else Fleet.MODELS[index - Fleet.FIRST].guard
	var y := bounds.position.y + clampf(bounds.size.y * 0.24, 0.28, 0.72)
	var metal := _material(METAL, 0.78, 0.27)
	var trim := _material(TRIM, 0.54, 0.3)
	var h := 0.13 if not expedition else 0.16
	_box(parent, "GuardCrossbar", Vector3(width, h, 0.12), Vector3(0.0, y, front), metal)
	if index == 1:
		_box(parent, "ForkShield", Vector3(width, 0.10, 0.27), Vector3(0, y - 0.10, front + 0.10), trim)
		return
	for side in [-1.0, 1.0]:
		var x: float = side * (width * 0.43)
		_cylinder(parent, "GuardUpright", 0.055, 0.66 if expedition else 0.52, Vector3(x, y + 0.24, front + 0.015), metal)
		_box(parent, "GuardFoot", Vector3(0.12, 0.16, 0.48), Vector3(x, y - 0.08, front + 0.19), trim)
	_cylinder(parent, "GuardRail", 0.041, width * 0.86, Vector3(0, y + (0.52 if expedition else 0.46), front), metal, Vector3(0, 0, PI * 0.5))
	for x: float in [-0.28, 0.28]:
		_box(parent, "Reflector", Vector3(width * 0.14, 0.04, 0.012), Vector3(width * x, y, front - 0.06), trim)
	if expedition:
		_box(parent, "LowerSkid", Vector3(width * 0.8, 0.10, 0.38), Vector3(0.0, y - 0.28, front + 0.12), metal)


static func _expedition(parent: Node3D, bounds: AABB, index: int) -> void:
	var metal := _material(METAL, 0.72, 0.32)
	var width := clampf(bounds.size.x * 0.78, 0.85, 1.9)
	var roof_y := roof_mount(index).y + 0.01
	var z := roof_mount(index).z + 0.50
	_box(parent, "RoofRackDeck", Vector3(width, 0.07, 0.68), Vector3(0.0, roof_y, z), metal)
	for side in [-1.0, 1.0]:
		_box(parent, "RackRail", Vector3(0.07, 0.17, 0.74), Vector3(side * width * 0.46, roof_y + 0.1, z), metal)
		_box(parent, "RackFoot", Vector3(0.065, 0.25, 0.56), Vector3(side * width * 0.32, roof_y - 0.13, z), metal)


static func _winch(parent: Node3D, bounds: AABB, guard: bool, index: int) -> void:
	var center := Vector3(0, bounds.position.y + clampf(bounds.size.y * 0.24, 0.28, 0.72), bounds.position.z - (0.25 if guard else 0.09))
	if index == 1:
		center.y = 0.43
	var steel := _material(Color("464c50"), 0.68, 0.28)
	var yellow := _material(Color("ef9f32"), 0.45, 0.4)
	var rope := _material(Color("aeb6b8"), 0.65, 0.33)
	_box(parent, "WinchBase", Vector3(0.61, 0.06, 0.40), center + Vector3(0, -0.10, 0.10), steel)
	for side: int in [-1, 1]:
		_box(parent, "WinchArm", Vector3(0.06, 0.21, 0.21), center + Vector3(0.25 * side, 0, 0), yellow)
	for n in 14:
		_cylinder(parent, "Cable", 0.083, 0.028, center + Vector3((n - 6.5) * 0.03, 0, 0), rope, Vector3(0, 0, PI * 0.5), 10)
	_box(parent, "Fairlead", Vector3(0.42, 0.038, 0.055), center + Vector3(0, -0.045, -0.11), yellow)


static func _wheel_details(visual: Node3D, variant: int) -> void:
	var metal := _material(METAL, 0.82, 0.24)
	var accent := _material(TRIM if variant == 1 else Color(0.40, 0.43, 0.44), 0.62, 0.25)
	for node in visual.get_children():
		if not node is MeshInstance3D or not node.name.begins_with("Wheel_"):
			continue
		var wheel := node as MeshInstance3D
		var aabb := wheel.mesh.get_aabb()
		var radius := maxf(aabb.size.y, aabb.size.z) * 0.5
		var half_width := maxf(aabb.size.x * 0.5, 0.055)
		var attached := Node3D.new()
		attached.name = "TuningWheelDetails"
		wheel.add_child(attached)
		for side in [-1.0, 1.0]:
			var offset: float = side * (half_width + 0.008)
			_cylinder(attached, "HubRim", radius * 0.40, 0.025, Vector3(offset, 0.0, 0.0), metal, Vector3(0.0, 0.0, PI * 0.5), 20)
			_cylinder(attached, "HubCap", radius * 0.17, 0.032, Vector3(offset + side * 0.018, 0.0, 0.0), accent, Vector3(0.0, 0.0, PI * 0.5), 12)
			for bolt in range(6):
				var angle := TAU * float(bolt) / 6.0
				_cylinder(attached, "Lug", maxf(radius * 0.035, 0.012), 0.028, Vector3(offset + side * 0.018, cos(angle) * radius * 0.29, sin(angle) * radius * 0.29), accent, Vector3(0.0, 0.0, PI * 0.5), 8)
		if variant == 2:
			for stud in range(12):
				var angle := TAU * float(stud) / 12.0
				var band := _box(attached, "Chain", Vector3(half_width * 1.85, 0.022, 0.036), Vector3(0.0, cos(angle), sin(angle)) * (radius - 0.006), accent)
				band.rotation.x = angle
				for signum: float in [-1, 1]:
					var link := _box(attached, "Link", Vector3(0.026, radius * 0.23, 0.032), Vector3(signum * half_width * 0.97, cos(angle) * radius * 0.88, sin(angle) * radius * 0.88), accent)
					link.rotation.x = angle


static func _lightbar(parent: Node3D, index: int) -> void:
	var bar := Node3D.new()
	bar.name = "RoofLightbar"
	bar.position = roof_mount(index)
	parent.add_child(bar)
	var metal := _material(Color(0.10, 0.12, 0.13), 0.75, 0.3)
	var lens := _material(Color("596569"), 0.42, 0.18)
	lens.emission_enabled = true
	lens.emission = Color("ffe6b5")
	lens.emission_energy_multiplier = 0.0
	var bounds := _bounds(parent.get_parent())
	var width := clampf(bounds.size.x * 0.62, 0.55, 1.48)
	_box(bar, "Housing", Vector3(width, 0.12, 0.18), Vector3.ZERO, metal)
	_box(bar, "Lenses", Vector3(width * 0.90, 0.085, 0.04), Vector3(0.0, 0.0, -0.10), lens)
	for i in range(-5, 6):
		_box(bar, "Divider", Vector3(0.012, 0.09, 0.012), Vector3(width * i * 0.075, 0, -0.122), metal)
	for side in [-1.0, 1.0]:
		_box(bar, "Mount", Vector3(0.07, 0.23, 0.18), Vector3(side * width * 0.36, -0.13, 0.0), metal)
