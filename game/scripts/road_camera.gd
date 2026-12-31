## A swivelling roadside camera with a fixed mast and a single exposure per pass.
extends MeshInstance3D

const PIVOT := Vector3(0, 4.55, 0.46)
static var _mast := ArrayMesh.new()
static var _housing := ArrayMesh.new()
var head := MeshInstance3D.new()
var _lamp := StandardMaterial3D.new()
var _time := 0.0
var _flash := 0.0
var _ready_for_pass := true


func mount(model: Mesh) -> void:
	if _mast.get_surface_count() == 0:
		_split(model)
	mesh = _mast
	head.name = "Housing"
	head.mesh = _housing
	head.visibility_range_end = 110.0
	head.custom_aabb = model.get_aabb()
	add_child(head)
	var diode := MeshInstance3D.new()
	diode.name = "Indicator"
	var bulb := SphereMesh.new()
	bulb.radius = 0.042
	bulb.height = 0.084
	bulb.radial_segments = 10
	bulb.rings = 5
	diode.mesh = bulb
	diode.position = Vector3(0.32, 4.72, 0.79)
	diode.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	diode.visibility_range_end = 95.0
	_lamp.emission_enabled = true
	_lamp.albedo_color = Color.BLACK
	diode.material_override = _lamp
	head.add_child(diode)
	_time = fposmod(position.x + position.z, TAU)
	track(0.0, Vector3.BACK * 100.0)


func _split(model: Mesh) -> void:
	for surface in model.get_surface_count():
		var arrays := model.surface_get_arrays(surface)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		var base := PackedInt32Array()
		var top := PackedInt32Array()
		for i in range(0, indices.size(), 3):
			var triangle := indices.slice(i, i + 3)
			var center := (points[triangle[0]] + points[triangle[1]] + points[triangle[2]]) / 3.0
			if center.y > 4.09 and (center.y > 4.79 or Vector2(center.x, center.z).length() > 0.12):
				top.append_array(triangle)
			else:
				base.append_array(triangle)
		for part in [_mast, _housing]:
			var faces := base if part == _mast else top
			if not faces.is_empty():
				arrays[Mesh.ARRAY_INDEX] = faces
				part.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
				var finish := model.surface_get_material(surface)
				if finish == Surfaces.named("glass"):
					var lens := ShaderMaterial.new()
					lens.shader = preload("res://scripts/camera_lens.gdshader")
					finish = lens
				part.surface_set_material(part.get_surface_count() - 1, finish)


func flashing() -> bool:
	return _flash > 0.0


func track(delta: float, target: Vector3) -> bool:
	_time += delta
	var lit := flashing()
	_flash = maxf(0.0, _flash - delta)
	var distance := target.length()
	var bearing := atan2(target.x, target.z)
	var following := distance < 68.0 and bearing > -2.55 and bearing < 0.55
	var yaw := bearing if following else -0.22 + 0.18 * sin(_time * 0.85)
	var pitch := clampf(atan2(PIVOT.y - target.y, maxf(1.0, Vector2(target.x, target.z).length() - PIVOT.z)), -0.12, 0.44) if following else 0.085
	var turn := Basis(Vector3.UP, move_toward(head.rotation.y, yaw, 3.6 * delta))
	var tilt := Basis(Vector3.RIGHT, move_toward(head.rotation.x, pitch, 1.4 * delta))
	head.transform = Transform3D(turn * tilt, turn * (PIVOT - tilt * PIVOT))
	if distance > 36.0:
		_ready_for_pass = true
	if following and _ready_for_pass and distance < 18.0 and absf(yaw - head.rotation.y) < 0.2:
		_ready_for_pass = false
		_flash = 0.16
	_lamp.emission = Color("ff3825") if following else Color("49efac")
	_lamp.emission_energy_multiplier = 5.0 if following else 1.5 + 0.9 * sin(_time * 3.0)
	if flashing():
		_lamp.emission = Color("fff3de")
		_lamp.emission_energy_multiplier = 22.0
	if lit != flashing():
		head.set_instance_shader_parameter("exposure", 8.0 if flashing() else 0.0)
	return not lit and flashing()
