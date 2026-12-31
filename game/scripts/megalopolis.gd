class_name Megalopolis
extends Node3D
## Arranges the closed city around the needle and lights its waterfront.

const VENTS := {
	"cooling_pair": [Vector3(-44, 92, 5), Vector3(44, 92, -7)],
	"chimneys": [Vector3(-40, 129, -24), Vector3(0, 129, -24), Vector3(40, 129, -24)],
}
const DISTRICT := [
	["spire", 0, 0, 688],
	["tower_slab", 180, -1790, 99], ["tower_twin", -30, -1480, 128],
	["tower_curve", 410, -1230, 168], ["tower_step", -55, -1040, 139],
	["tower_slab", 188, -880, 220], ["tower_twin", -6, -697, 194],
	["tower_step", 242, -558, 317], ["tower_twin", -171, -480, 208],
	["tower_slab", 155, -347, 252], ["tower_step", -86, -232, 352],
	["tower_curve", -132, -157, 241], ["tower_wedge", 335, -102, 210],
	["tower_slab", 72, 196, 368], ["tower_curve", -78, 291, 230],
	["tower_twin", 324, 375, 262], ["tower_step", -46, 516, 311],
	["tower_twin", -160, 649, 196], ["tower_slab", 130, 760, 218],
	["tower_step", -40, 926, 182], ["tower_curve", 269, 1084, 177],
	["tower_slab", -90, 1330, 135], ["tower_twin", 286, 1620, 107],
	["hall_curve", -250, -286, 44], ["hall_curve", -228, 115, 51],
	["cooling_pair", -5, -1260, 155], ["cooling_pair", 28, 1185, 147],
	["chimneys", 490, -770, 246], ["chimneys", 433, 849, 241],
	["isaac", -527, 278, 131], ["admiralty", -529, 482, 90],
	["peter_paul", -529, -1075, 133], ["narva_gate", -612, -488, 58],
]
const QUAY := -602.0
const SPANS := -975.0
const FAN := [
	[-862, -0.62, 688], [-580, -0.35, 919], [-435, 0.39, 654],
	[-169, -0.23, 860], [-54, 0.46, 784], [127, -0.32, 638],
	[357, 0.29, 974], [518, 0.57, 802], [803, 0.22, 615],
]

var _materials := {}
var _lamps: Array[Transform3D] = []
var _clouds := NoiseTexture2D.new()
var _windows := _panes()
var _models := CityModel.new()
var stars := preload("res://scripts/stars.gd").new()


func build(sites: BaySites, ice: ShaderMaterial) -> OmniLight3D:
	_materials.ice = ice
	ice.set_shader_parameter("shore", Vector2(position.x + QUAY - 33.0, position.z))
	_air()
	for parcel in DISTRICT:
		_place(sites, parcel[0], Vector3(parcel[1], 0, parcel[2]), parcel[3])
	_rows(sites)
	_waterfront(sites)
	_lights()
	var beacon := OmniLight3D.new()
	beacon.light_color = Color(1.0, 0.1, 0.1)
	beacon.omni_range = 250.0
	beacon.light_energy = 10.0
	beacon.position = Vector3.UP * 688.0
	add_child(beacon)
	return beacon


func weather(day: float, storm: float) -> void:
	stars.weather(day, storm)
	for material: ShaderMaterial in _materials.values():
		material.set_shader_parameter("day", day)
		material.set_shader_parameter("storm", storm)


func _rows(sites: BaySites) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2033
	for row in [-391, 524, 713]:
		for i in range(-16, 17):
			var z := i * 107.0 + rng.randf_range(-32, 32)
			var fall := 1.0 - smoothstep(450, 1980, absf(z))
			var height := rng.randf_range(22, 56) if row < 0 else rng.randf_range(73, 188)
			var at := Vector3(row + rng.randf_range(-41, 41), 0, z)
			_place(sites, ["block_a", "block_b", "block_c"][rng.randi_range(0, 2)], at, 21 + height * fall)


func _waterfront(sites: BaySites) -> void:
	for i in range(-15, 15):
		var at := Vector3(QUAY, 0, i * 120 + 60)
		_place(sites, ["embankment_a", "embankment_b", "embankment_c"][posmod(i, 3)], at, 32)
		for j in 4:
			_lamp(at + Vector3(-33, 14, j * 30 - 45), 33 if j == 1 else 19)
	for i in range(-19, 3):
		var at := Vector3(SPANS, 0, i * 60 + 30)
		_place(sites, "palace_bridge", at, 21)
		_lamp(at + Vector3(-12, 26, 0), 26)
		_lamp(at + Vector3(-12, 26, 30), 14)


func _place(sites: BaySites, model: String, at: Vector3, height: float) -> void:
	var tower := model.begins_with("tower")
	var building := MeshInstance3D.new()
	building.name = model
	building.mesh = _models.shape(model)
	var rise := height / building.mesh.get_aabb().size.y
	var side := 1.0 if model.begins_with("embankment") or model == "palace_bridge" else clampf(rise, 0.75, 1.7)
	var turn := Basis(Vector3.UP, -PI / 2 + (sin(at.z) * 0.48 if tower else 0.0))
	building.transform = Transform3D(turn.scaled_local(Vector3(side, rise, side)), at)
	building.material_override = _material()
	building.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(building, true)
	sites.occupy(transform * building.transform, building.mesh.get_aabb())
	if tower or model == "spire":
		_card("Ruby", at + Vector3.UP * height, Vector2.ONE * (18 if tower else 95), 3)
	for vent: Vector3 in VENTS.get(model, []):
		_card("Steam", building.transform * vent, Vector2(320, 277), 2)
		_card("Ruby", building.transform * vent, Vector2.ONE * 16, 3)


func _panes() -> Texture2D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1986
	var sheet := Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
	for floor in 64:
		var share := rng.randf_range(0.06, 0.39)
		for room in 64:
			if rng.randf() > share:
				continue
			var tint := Color(0.25, 0.42, 0.62) if rng.randf() < 0.12 else Color(1.0, rng.randf_range(0.48, 0.77), 0.31)
			sheet.fill_rect(Rect2i(room * 8 + 1, floor * 8 + 2, 6, 3), tint * rng.randf_range(0.29, 1.0))
	sheet.generate_mipmaps()
	return ImageTexture.create_from_image(sheet)


func _material() -> ShaderMaterial:
	if not _materials.has("skyline"):
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/skyline.gdshader")
		material.set_shader_parameter("windows", _windows)
		material.set_shader_parameter("origin", position.x)
		_materials.skyline = material
	return _materials.skyline


func _air() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 2033
	noise.frequency = 0.012
	noise.fractal_octaves = 6
	_clouds.noise = noise
	_clouds.seamless = true
	_clouds.width = 768
	_clouds.height = 768
	var air := ShaderMaterial.new()
	air.shader = preload("res://scripts/city_air.gdshader")
	air.set_shader_parameter("tint", Vector3(0.69, 0.358, 0.102))
	air.set_shader_parameter("clouds", _clouds)
	air.render_priority = -10
	_materials.air = air
	var sky := MeshInstance3D.new()
	sky.name = "CityGlow"
	sky.mesh = QuadMesh.new()
	sky.mesh.size = Vector2(2, 2)
	sky.material_override = air
	sky.extra_cull_margin = 16000
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	stars.build(air)
	add_child(stars)
	var light := ShaderMaterial.new()
	light.shader = preload("res://scripts/city_light.gdshader")
	light.set_shader_parameter("clouds", _clouds)
	_materials.light = light


func _lights() -> void:
	for ray in FAN:
		_card("Shaft", Vector3(392, 34, ray[0]), Vector2(245 + sin(ray[0]) * 42, ray[2]), 1, ray[1])
	for i in range(-11, 12):
		_card("Haze", Vector3(-478, 33, i * 132), Vector2(440, 210), 4)
		_lamp(Vector3(-460, 28, i * 132), 58)
	lamps(self, _lamps, 10000)


func searchlight(tower: Node3D, source: Vector3, aim: Vector3) -> void:
	var beam := _card("Searchlight", source, Vector2.ONE, 5, 0.0, tower)
	beam.basis = Basis.looking_at(aim)
	beam.extra_cull_margin = 20
	beam.visibility_range_end = 900
	_card("Lens", source, Vector2.ONE * 3.2, 6, 0.0, tower).visibility_range_end = 900


func ember(post: Node3D, at: Vector3) -> void:
	_card("Ember", at, Vector2.ONE * 5.0, 3, 0.0, post).visibility_range_end = 700


func lamps(bridge: Node3D, points: Array[Transform3D], reach: float) -> void:
	var lamps := PropBatch.batch(QuadMesh.new(), points, Vector3.ZERO, reach)
	lamps.name = "Lamps"
	lamps.material_override = _materials.light
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bridge.add_child(lamps)


func _lamp(at: Vector3, size: float) -> void:
	_lamps.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), at))


func _card(label: String, at: Vector3, size: Vector2, kind: int, slope := 0.0, parent: Node3D = self) -> MeshInstance3D:
	var card := MeshInstance3D.new()
	card.name = label
	card.mesh = QuadMesh.new()
	card.position = at
	card.scale = Vector3(size.x, size.y, size.x)
	card.material_override = _materials.light
	card.set_instance_shader_parameter("kind", kind)
	card.set_instance_shader_parameter("slope", slope)
	card.extra_cull_margin = size.y
	card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(card, true)
	return card
