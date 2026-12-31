extends Node3D
## Roadside assembly point, illuminated gates and the moving fleet.

const Heat := preload("res://scripts/race_heat.gd")
const Course := preload("res://scripts/race_course.gd")
const Lights := preload("res://scripts/vehicle_lights.gd")
const AMBER := Color("ffad3f")
const ICE := Color("59efd8")

var trucks: Array[Node3D] = []
var wheels: Array[Array] = []
var gates: Array[Node3D] = []
var arrows: Array[Node3D] = []
var arches: Array[Node3D] = []
var fires: Array[Node3D] = []

func remove(key: String) -> void:
	for arch in arches:
		if arch.name == key:
			fires = fires.filter(func(flame: Node3D) -> bool: return not arch.is_ancestor_of(flame))
			arches.erase(arch)
			arch.free()
			return

func build(course: Course) -> void:
	var arch := Node3D.new()
	arch.name = course.key
	add_child(arch)
	arches.append(arch)
	arch.transform = course.pose(0)
	var timber := course.key in ["forest", "trail", "pines"]
	var crane := course.key in ["port", "shift", "north", "east"]
	var model := "race_arch_logs" if timber else ("race_arch_crane" if crane else "race_arch_pipes")
	var frame := MeshInstance3D.new()
	frame.name = "Gantry"
	frame.mesh = PropBatch.shape("race", model)
	frame.visibility_range_end = 480
	frame.scale = Vector3(1.25, 1.24 if timber else 1.07, 1)
	arch.add_child(frame)
	for side in [-1, 1]:
		_fire(arch, Vector3(5.5 * side, 0, 3.7))
		for step in 4:
			_box(arch, Vector3(5 * side, 0.36, 7 + 4 * step), Vector3(0.16, 0.72, 0.16), AMBER)
	var height := (4.47 if timber else (5.10 if crane else 5.37)) * frame.scale.y
	var span := 8.6 if timber else 10.1
	var face := 0.32 if crane or timber else 0.72
	_box(arch, Vector3(0, height, face - 0.08), Vector3(span, 0.94, 0.14), Color("102735"))
	for side in [-1, 1]:
		for row in 3:
			for col in 4:
				if (row + col) % 2 == 0:
					_box(arch, Vector3(side * (span * 0.5 - 1.05 + col * 0.3), height - 0.3 + row * 0.3, face), Vector3(0.3, 0.3, 0.04), Color.WHITE)
	var caption := "СТАРТ   /   " + String(course.spec.title).to_upper()
	var width := ThemeDB.fallback_font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 50).x
	_label(arch, caption, Vector3(0, height, face + 0.04), minf(0.011, (span - 2.6) / width))
	for index in course.spec.crew.size():
		var parked := _truck(course, index, false, course.spec.crew[index][1])
		arch.add_child(parked)
		var shoulder := -7.0 if course.key in ["pines", "trail"] else 8.6
		parked.global_transform = course.pose(13 + 11 * index, shoulder)
	if course.key not in ["loop", "trail", "east", "pines", "shift", "north"]:
		return
	_prop(arch, course, "race", "race_booth", Vector3(-9.2, 0, 6), PI / 2)
	_prop(arch, course, "race", "race_samovar", Vector3(6.6, 0, 6), -PI / 2)
	_prop(arch, course, "race", "race_flags", Vector3(6.1, 0, 17), -PI / 2)
	for side in [-1, 1]:
		var pole := _prop(arch, course, "race", "race_floodlight", Vector3(8.1 * side, 0, 10), -side * PI / 2)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3.UP * 4.35
		lamp.light_color = Color("ffe0b6")
		lamp.light_energy = 7
		lamp.omni_range = 14
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 80
		lamp.distance_fade_length = 20
		pole.add_child(lamp)
		_prop(arch, course, "people", "waiting_a" if side == 1 else "trucker_smoke", Vector3(6.45 * side, 0, 5), -side * 1.15)
		_prop(arch, course, "people", "attendant" if side == 1 else "mechanic", Vector3(6.7 * side, 0, 7), -side * 2.0)

func _prop(arch: Node3D, course: Course, group: String, model: String, location: Vector3, yaw: float) -> Node3D:
	var prop := MeshInstance3D.new()
	prop.mesh = PropBatch.shape(group, model)
	prop.visibility_range_end = 180
	var spot := arch.global_transform * location
	spot.y = course.world.sample_height(spot.x, spot.z)
	spot.y = maxf(spot.y + course.world.banks.heap(spot).y, WorldBuilder.ICE_LEVEL)
	arch.add_child(prop)
	prop.global_transform = Transform3D(Basis(Vector3.UP, arch.global_rotation.y + yaw), spot)
	return prop

func start(heat: Heat) -> void:
	for arch in arches:
		arch.hide()
	for index in heat.course.spec.crew.size():
		var truck := _truck(heat.course, index, true, heat.models[index])
		trucks.append(truck)
		wheels.append(truck.find_children("Wheel_*", "MeshInstance3D", true, false))
		add_child(truck)
	for index in 3:
		var gate := Node3D.new()
		gates.append(gate)
		add_child(gate)
		var color := ICE if index == 0 else Color("367993")
		for side in [-1, 1]:
			_box(gate, Vector3(side * 7, 3.2, 0), Vector3(0.19, 7, 0.19), color)
			_box(gate, Vector3(side * 6.2, 6.6, 0), Vector3(1.7, 0.24, 0.24), color)
		_label(gate, "", Vector3(0, 6.7, 0), 0.016)
	for index in 9:
		var arrow := Node3D.new()
		arrows.append(arrow)
		add_child(arrow)
		for side in [-1, 1]:
			var bar := _box(arrow, Vector3(side * 0.32, 0.14, 0), Vector3(0.15, 0.04, 1.15), ICE)
			bar.rotation.y = side * 0.65
	update(heat)

func update(heat: Heat) -> void:
	for index in trucks.size():
		var body := trucks[index]
		if heat.times[index] > 0:
			body.hide()
			body.process_mode = Node.PROCESS_MODE_DISABLED
		else:
			body.transform = heat.course.pose(heat.distances[index], heat.sides[index])
			var radius: float = TruckController.VEHICLES[heat.models[index]].radius
			for wheel: MeshInstance3D in wheels[index]:
				wheel.basis = Basis(Vector3.RIGHT, -heat.distances[index] / radius)
	for index in arrows.size():
		var metre := floorf(heat.progress / 10) * 10 + (index + 1) * 10
		arrows[index].visible = metre < heat.course.length()
		if arrows[index].visible:
			arrows[index].transform = heat.course.pose(metre)
	for index in gates.size():
		var gate := gates[index]
		var number := heat.gate + index
		gate.visible = number < heat.course.gates.size()
		if gate.visible:
			gate.transform = heat.course.pose(heat.course.gates[number])
			gate.get_child(-1).text = "ФИНИШ" if number == heat.course.gates.size() - 1 else "%02d" % number

func clear() -> void:
	for body in trucks + gates + arrows:
		body.queue_free()
	trucks.clear()
	wheels.clear()
	arrows.clear()
	gates.clear()
	for arch in arches:
		arch.show()

func _truck(course: Course, index: int, solid: bool, model: int) -> Node3D:
	var driver: Array = course.spec.crew[index]
	var body := Node3D.new()
	var path: String = TruckController.VEHICLES[model].path
	var visual: Node3D = load(path).instantiate()
	body.add_child(visual)
	for child in visual.get_children():
		if child.name in TrafficManager.STRIP_NODES:
			child.free()
	preload("res://scripts/tuning_visuals.gd").apply(visual, model, course.kit(index))
	preload("res://scripts/tuning_visuals.gd").lights(visual, true)
	Lights.new(visual, path).set_state(true, false)
	if solid:
		body.add_child(MovingHull.new(visual))
		var tag := _label(body, driver[0], Vector3.UP * 4.3, 0.008)
		tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	return body

func _label(parent: Node3D, title: String, spot: Vector3, scale_m: float) -> Label3D:
	var tag := Label3D.new()
	tag.text = title
	tag.pixel_size = scale_m
	tag.font_size = 50
	tag.position = spot
	tag.outline_size = 8
	tag.visibility_range_end = 370
	parent.add_child(tag)
	return tag

func _box(parent: Node3D, spot: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = dimensions
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.position = spot
	piece.visibility_range_end = 480
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 1.5
	piece.material_override = material
	parent.add_child(piece)
	return piece

func _fire(arch: Node3D, spot: Vector3) -> void:
	var drum := preload("res://assets/models/race/race_fire_barrel.glb").instantiate() as Node3D
	arch.add_child(drum)
	drum.position = spot
	var flame := drum.find_child("Fire", true, false) as MeshInstance3D
	for piece: MeshInstance3D in drum.find_children("*", "MeshInstance3D", true, false):
		piece.visibility_range_end = 220
		for surface in piece.mesh.get_surface_count():
			var title := piece.mesh.surface_get_material(surface).resource_name
			piece.set_surface_override_material(surface, Surfaces.named("lamp" if piece == flame else title))
	fires.append(flame)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color("ff812f")
	lamp.position = spot + Vector3.UP * 1.35
	lamp.omni_range = 9
	lamp.light_energy = 5
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 65
	lamp.distance_fade_length = 35
	arch.add_child(lamp)

func _process(_delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for index in fires.size():
		if fires[index].global_position.distance_squared_to(camera.global_position) < 40000:
			var pulse := 0.16 * sin(Time.get_ticks_msec() * 0.017 + index * 17)
			fires[index].scale.y = 1.0 + pulse
			fires[index].position.y = -0.76 * pulse
