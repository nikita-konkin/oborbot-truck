class_name Lanterns
extends Node3D
## The light of the wooden road lamps: a sodium cone under every head and a
## halo that can be seen far down the road, long after the cone has faded.
##
## A few cones serve all the lamps: they follow the camera to the nearest heads,
## because the renderer matches every light with every batch of the forest.

const SODIUM := Color(1.0, 0.62, 0.27)
const ENERGY := 10.0
const SCATTER := 3.5
const CONES := 16
const CONE_SEEN_M := 90.0
const CONE_FADE_M := 35.0
const CELL_M := 130.0
const PAUSE_S := 0.2
const HALO_SEEN_M := 700.0
const CHUNK_M := 400.0

var heads: Array[Vector3] = []
var _cells := {}
var _cones: Array[SpotLight3D] = []
var _uplights := {}
var _windows := {}
var _sills := {}
var _spill: Array[SpotLight3D] = []
var _rest := 0.0


func _process(delta: float) -> void:
	_rest -= delta
	var camera := get_viewport().get_camera_3d()
	if _rest > 0.0 or camera == null:
		return
	_rest = PAUSE_S
	var eye := camera.global_position
	var windows := _nearest(eye, _windows)
	for i in _spill.size():
		var lamp := _spill[i]
		lamp.visible = i < windows.size() and windows[i].distance_squared_to(eye) < 70.0 * 70.0
		if lamp.visible:
			lamp.transform = Transform3D(_sills[windows[i]], windows[i])
	var near := _nearest(eye, _cells)
	for i in CONES:
		_cones[i].visible = i < near.size()
		if i < near.size():
			var head := near[i]
			var cone := _cones[i]
			cone.position = head
			cone.basis = _uplights.get(head, Basis(Vector3.RIGHT, -PI / 2))
			cone.light_energy = 7.0 if _uplights.has(head) else ENERGY
			cone.spot_angle = 38.0 if _uplights.has(head) else 64.0
			cone.light_volumetric_fog_energy = 0.25 if _uplights.has(head) else SCATTER


func _nearest(eye: Vector3, cells: Dictionary) -> Array[Vector3]:
	var near: Array[Vector3] = []
	for column in range(-1, 2):
		for row in range(-1, 2):
			near.append_array(cells.get(_cell(eye) + Vector2i(column, row), [] as Array[Vector3]))
	near.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.distance_squared_to(eye) < b.distance_squared_to(eye))
	return near


func window(at: Vector3, outward: Vector3) -> void:
	_windows.get_or_add(_cell(at), [] as Array[Vector3]).append(at)
	_sills[at] = Basis.looking_at(outward - Vector3.UP)


func uplight(at: Vector3, target: Vector3) -> void:
	heads.append(at)
	_uplights[at] = Basis.looking_at(target - at)


func light() -> void:
	var chunks := {}
	for head in heads:
		_cells.get_or_add(_cell(head), [] as Array[Vector3]).append(head)
		if _uplights.has(head):
			continue
		chunks.get_or_add(Vector2i(floori(head.x / CHUNK_M), floori(head.z / CHUNK_M)), []).append(Transform3D(Basis.IDENTITY, head))
	for i in CONES:
		_cones.append(_cone())
		add_child(_cones[i])
	for i in 4:
		var lamp := _cone()
		lamp.light_color = Color("ffc281")
		lamp.spot_range = 7.5
		lamp.spot_angle = 57.0
		lamp.light_energy = 1.85
		lamp.light_volumetric_fog_energy = 0.6
		lamp.distance_fade_begin = 40.0
		lamp.distance_fade_length = 30.0
		_spill.append(lamp)
		add_child(lamp)
	var halo := _halo()
	for home: Vector2i in chunks:
		var glow := PropBatch.batch(halo, chunks[home], Vector3((home.x + 0.5) * CHUNK_M, 0.0, (home.y + 0.5) * CHUNK_M), HALO_SEEN_M)
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(glow)


func _cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / CELL_M), floori(at.z / CELL_M))


func _cone() -> SpotLight3D:
	var cone := SpotLight3D.new()
	cone.visible = false
	cone.rotation_degrees.x = -90.0
	cone.light_color = SODIUM
	cone.light_energy = ENERGY
	cone.light_volumetric_fog_energy = SCATTER
	cone.light_specular = 0.26
	cone.spot_range = 19.0
	cone.spot_angle = 64.0
	cone.spot_attenuation = 0.8
	cone.distance_fade_enabled = true
	cone.distance_fade_begin = CONE_SEEN_M
	cone.distance_fade_length = CONE_FADE_M
	return cone


func _halo() -> Mesh:
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 1.0, 1.0), Color(0.24, 0.24, 0.24), Color(0.05, 0.05, 0.05), Color.BLACK])
	fade.offsets = PackedFloat32Array([0.0, 0.16, 0.5, 1.0])
	var disc := GradientTexture2D.new()
	disc.gradient = fade
	disc.fill = GradientTexture2D.FILL_RADIAL
	disc.fill_from = Vector2(0.5, 0.5)
	disc.fill_to = Vector2(1.0, 0.5)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glow.disable_fog = true
	glow.albedo_texture = disc
	glow.albedo_color = SODIUM
	var sheet := QuadMesh.new()
	sheet.size = Vector2(6.5, 6.5)
	sheet.material = glow
	return sheet
