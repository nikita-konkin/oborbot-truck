extends RefCounted
## Световые скульптуры вдоль маршрута праздничного эфира.

const STEEL := Color("394961")
const BRASS := Color("d78b41")
const GOLD := Color("ffcb69")
const ICE := Color("94e6ff")
const RED := Color("ff452a")
const SNOW := Color("dae7f0")
var _parts := {}


func build(world: WorldBuilder, hub: Node3D, id: String) -> void:
	var site := Node3D.new()
	site.name = "Beacon"
	hub.add_child(site)
	match id:
		"pesochny":
			site.position = Vector3(17, 0, -13)
			site.rotation.y = -1.55
			_radio()
		"sertolovo":
			site.position = Vector3(-16, 0, 9)
		"chernaya_rechka":
			site.position = Vector3(-4, 0, 19)
			site.rotation.y = 1.05
			_waves()
		"arfa":
			site.position = Vector3(-18, 0, -6)
			site.rotation.y = 2.44
			_harp()
	site.position = world.above_ground(hub.position + site.position, 0) - hub.position
	if id == "sertolovo":
		_mast(site, hub.position.y + site.position.y)
	for color: Color in _parts:
		var beam := BoxMesh.new()
		if color in [RED, GOLD, ICE]:
			beam.material = world._emissive_material(color, 4.0 if color == RED else 2.2)
			if id == "sertolovo":
				beam.material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
				beam.material.emission_energy_multiplier = 5.0 if color == GOLD else 3.2
		else:
			var finish := StandardMaterial3D.new()
			finish.albedo_color = color
			finish.metallic = 0.0 if color == SNOW else 0.48
			finish.roughness = 0.54
			beam.material = finish
		site.add_child(PropBatch.batch(beam, _parts[color], Vector3.ZERO, 3100 if id == "sertolovo" else 370))
	world._winter_lamp(site, Vector3(0, 6, 0), GOLD if id in ["arfa", "pesochny"] else ICE)


func _bar(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var turn := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	var size := Vector3(width, a.distance_to(b) + width * 0.35, width)
	_parts.get_or_add(color, []).append(Transform3D(turn * Basis.from_scale(size), (a + b) * 0.5))


func _plinth(span: float) -> void:
	_parts.get_or_add(STEEL, []).append(Transform3D(Basis.from_scale(Vector3(span, 2.8, 2)), Vector3(0, -0.75, 0)))
	_parts.get_or_add(SNOW, []).append(Transform3D(Basis.from_scale(Vector3(span + 0.1, 0.18, 2.1)), Vector3(0, 0.7, 0)))


func _harp() -> void:
	_plinth(10)
	_bar(Vector3(-4, 0.7, 0), Vector3(4, 0.7, 0), 0.55, BRASS)
	_bar(Vector3(-4, 0.7, 0), Vector3(-4, 12, 0), 0.58, BRASS)
	_bar(Vector3(-4, 0.8, 0), Vector3(4, 7.6, 0), 0.78, BRASS)
	var crown := Vector3(-4, 12, 0)
	for i in range(1, 33):
		var t := i / 32.0
		var knot := Vector3(-4 + 8 * t, 12 - 4.4 * t - 1.25 * sin(t * TAU), 0)
		_bar(crown, knot, 0.47, BRASS)
		_bar(crown + Vector3.UP * 0.25, knot + Vector3.UP * 0.25, 0.1, GOLD)
		if i % 2 == 0 and i < 32:
			_bar(knot, Vector3(knot.x, 0.8 + 6.8 * t, 0), 0.092, ICE if i % 8 == 0 else GOLD)
		crown = knot


func _mast(site: Node3D, ground: float) -> void:
	var lamps: Array[Transform3D] = []
	for level in 24:
		var a := 0.85 + 4.45 * pow(1.0 - level / 24.0, 1.6)
		var b := 0.85 + 4.45 * pow(1.0 - (level + 1) / 24.0, 1.6)
		var y := level * 5.0
		for side in 4:
			var turn := Basis(Vector3.UP, side * PI * 0.5)
			var base := turn * Vector3(-a, y, a)
			var top := turn * Vector3(-b, y + 5, b)
			var outside := turn * Vector3(-0.2, 0, 0.2)
			_bar(base, top, 0.42, SNOW)
			_bar(base + outside, top + outside, 0.16, ICE)
			_bar(base, turn * Vector3(b, y + 5, b), 0.16, STEEL)
			_bar(top, turn * Vector3(a, y, a), 0.16, STEEL)
			_bar(top, turn * Vector3(b, y + 5, b), 0.2, SNOW)
			lamps.append(Transform3D(Basis.IDENTITY, top + outside))
			if level == 0:
				_bar(base - Vector3.UP * 2.5, base + Vector3.UP, 1.6, STEEL)
		if level in [5, 12, 18, 23]:
			_gallery(y + 5, b)
	for i in 8:
		_bar(Vector3.UP * (120 + i * 3), Vector3.UP * (123 + i * 3), 0.84 - 0.06 * i, RED if i % 2 else ICE)
	var apex := Vector3.UP * 144
	_bar(apex - Vector3.UP * 0.5, apex + Vector3.UP * 0.5, 1.1, RED)
	lamps.append(Transform3D(Basis.IDENTITY, apex))
	var bulb := QuadMesh.new()
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://scripts/mast_lights.gdshader")
	glow.set_shader_parameter("ground", ground)
	bulb.material = glow
	var lights := PropBatch.batch(bulb, lamps, apex, 3100)
	lights.name = "BeaconLights"
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lights.extra_cull_margin = 18.0
	site.add_child(lights)


func _gallery(height: float, span: float) -> void:
	var radius := span * 1.42 + 1.65
	for i in 16:
		var angle := PI / 8.0
		var turn := Basis(Vector3.UP, angle * i)
		var rim := turn * Vector3(0, height, radius)
		var next := rim.rotated(Vector3.UP, angle)
		_bar(rim, next, 0.45, STEEL)
		_bar(rim + Vector3.UP * 0.24, next + Vector3.UP * 0.24, 0.18, GOLD)
		_bar(rim, rim + Vector3.UP * 1.35, 0.105, SNOW)
		_bar(rim + Vector3.UP * 1.35, next + Vector3.UP * 1.35, 0.11, GOLD)
		_bar(rim, turn * Vector3(0, height - 1.75, span), 0.16, STEEL)
		if i % 4 == 0:
			_bar(rim, rim + Vector3.UP * 3.8, 0.36, STEEL)
			_bar(rim + Vector3.UP * 1.6, rim + Vector3.UP * 4.3, 0.75, SNOW)
			_bar(rim + Vector3.UP * 4.3, rim + Vector3.UP * 4.65, 0.45, RED)


func _waves() -> void:
	_plinth(15)
	for row in 3:
		var last := Vector3.ZERO
		for i in 49:
			var t := i / 48.0
			var knot := Vector3(14 * t - 7, 2.35 + row * 1.35 + sin(t * TAU * 1.5 + row * 0.55) * 1.25, 0)
			if i > 0:
				_bar(last, knot, 0.19, ICE if row != 1 else GOLD)
			if row == 2 and i % 12 == 0:
				_bar(Vector3(knot.x, 0.6, -0.15), knot, 0.12, STEEL)
			last = knot


func _radio() -> void:
	_plinth(11)
	_bar(Vector3(0, 0.65, 0), Vector3(0, 6, 0), 0.34, BRASS)
	_bar(Vector3(0, 5.85, 0), Vector3(0, 6.3, 0), 0.72, GOLD)
	for side: int in [-1, 1]:
		for radius: float in [1.75, 3.0, 4.25]:
			var last := Vector3.ZERO
			for i in 17:
				var angle := (i - 8) * 0.108
				var point := Vector3(side * cos(angle) * radius, 6 + sin(angle) * radius, 0)
				if i > 0:
					_bar(last, point, 0.18, GOLD)
				if i == 8:
					_bar(Vector3(0, 6, -0.2), point, 0.12, STEEL)
				last = point
