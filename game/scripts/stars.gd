extends MeshInstance3D
## Projects the December catalogue into the local sky above Neva Bay.

const MIDNIGHT := 5.312355
const LATITUDE := PI / 3.0

var _air: ShaderMaterial
var _hour := 1.4
var _target := 1.4


func build(air: ShaderMaterial) -> void:
	name = "Stars"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16000
	_air = air
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/stars.gdshader")
	material.set_shader_parameter("clouds", air.get_shader_parameter("clouds"))
	material.render_priority = -11
	material_override = material
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/sky/hyg.json"))
	mesh = _points(catalog.stars)
	_rotate(_hour)
	set_process(false)


func _points(stars: Array) -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in stars.size():
		var star: Array = stars[i]
		var ra := deg_to_rad(star[1])
		var dec := deg_to_rad(star[2])
		var point := Vector3(cos(ra) * cos(dec), sin(ra) * cos(dec), sin(dec))
		var color := _color(star[4])
		color.a = (5.0 - star[3]) / 6.5
		surface.set_color(color)
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			surface.set_uv(corner)
			surface.add_vertex(point)
		for index: int in [0, 1, 2, 0, 2, 3]:
			surface.add_index(i * 4 + index)
	return surface.commit()


func _color(index: float) -> Color:
	var white := Color(0.94, 0.95, 1.0)
	if index < 0.32:
		return Color(0.49, 0.68, 1.0).lerp(white, smoothstep(-0.33, 0.32, index))
	return white.lerp(Color(1.0, 0.46, 0.20), smoothstep(0.32, 1.68, index))


func weather(day: float, storm: float) -> void:
	var gain := (1.0 - smoothstep(0.0, 0.35, day)) * (1.0 - smoothstep(0.0, 0.88, storm))
	material_override.set_shader_parameter("gain", gain)
	_air.set_shader_parameter("gain", gain)
	visible = gain > 0.0


func time(hour: float) -> void:
	_target = _hour + wrapf(hour - _hour, -12.0, 12.0)
	if absf(_target - _hour) > 0.01:
		_rotate(hour)
		set_process(false)
	else:
		set_process(true)


func _process(delta: float) -> void:
	_rotate(move_toward(_hour, _target, delta / (60.0 * EconomyState.REALTIME_SECONDS_PER_GAME_MINUTE)))
	if _hour == _target:
		set_process(false)


func _rotate(hour: float) -> void:
	_hour = hour
	var angle := (MIDNIGHT + hour) * TAU / 24.0
	var meridian := Vector3(0, cos(LATITUDE), sin(LATITUDE))
	basis = Basis(
		meridian * cos(angle) - Vector3.RIGHT * sin(angle),
		meridian * sin(angle) + Vector3.RIGHT * cos(angle),
		Vector3(0, sin(LATITUDE), -cos(LATITUDE))
	)
	_air.set_shader_parameter("equator", basis.transposed())
