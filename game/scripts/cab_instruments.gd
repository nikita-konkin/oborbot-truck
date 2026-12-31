extends RefCounted
## Instrument surfaces are local to the player's cab. Parked copies of the same
## GLB keep their original materials and never share the driver's readings.

const Layout := preload("res://scripts/cab_layout.gd")
const WHEEL_SHADER := preload("res://scripts/cab_wheel.gdshader")
const DIAL_SHADER := preload("res://scripts/cab_dials.gdshader")
const DISPLAY_SHADER := preload("res://scripts/cab_display.gdshader")
const ATLAS := preload("res://assets/textures/cab/instruments.png")
const AMBER := Color("ffcf80")
const ICE := Color("95edf7")
const MINT := Color("83ffbd")
const IVORY := Color("fff0ca")

var navigation_display: MeshInstance3D
var _faces: ShaderMaterial
var _needles: ShaderMaterial
var _screen: ShaderMaterial
var _lights := false
var _speed_scale := 160.0


func _init(visual: Node3D, path: String, electric: bool) -> void:
	var model := path.get_file().get_basename()
	var layout := Layout.new()
	layout.build(visual, model)
	var ink := IVORY
	if electric:
		ink = MINT if model in ["rutrike_reys", "streetscooter_ev"] else ICE
		if model == "smith_newton_ev":
			ink = Color("ffb959")
	elif model in ["gazon_next", "kamaz_43118", "kamaz_65115", "maz_4371", "gaz_3309", "zil_4331"]:
		ink = Color("b0eda3")
	elif model in ["kamaz_54901", "maz_5440"]:
		ink = ICE
	elif model in ["drandulet_with_crew", "ural_4320", "uaz_452", "gaz_53", "chevrolet_coe", "zil_131", "gaz_66", "kraz_255"]:
		ink = AMBER
	if model in ["gaz_66", "kraz_255"]:
		_speed_scale = 100.0
	elif ink == AMBER:
		_speed_scale = 120.0
	var wheel := visual.get_node_or_null("SteeringWheel") as MeshInstance3D
	if wheel != null:
		_cover_wheel(wheel, ink, model)
	var panel := visual.get_node_or_null("Instruments") as MeshInstance3D
	if panel == null:
		return
	if electric or model in ["kamaz_54901", "drandulet_with_crew"]:
		_screen = _material(DISPLAY_SHADER, ink)
		_screen.set_shader_parameter("electric", electric)
		_screen.set_shader_parameter("tablet", model == "tesla_semi_ev")
		_screen.set_shader_parameter("arc", model == "ford_etransit_ev")
		_screen.set_shader_parameter("fh", model == "volvo_fh_electric")
		_screen.set_shader_parameter("courier", model == "streetscooter_ev")
		_screen.set_shader_parameter("trike", model == "rutrike_reys")
	match model:
		"rutrike_reys":
			_display(panel, Vector3(-0.0167, 1.0294, -1.0616), Vector2(0.262, 0.125), -0.54)
			return
		"ford_etransit_ev":
			_display(panel, Vector3(-0.483, 1.3043, -1.6455), Vector2(0.359, 0.103), -0.157)
			_display(panel, Vector3(0.0, 1.2293, -1.5595), Vector2(0.296, 0.155), -0.135, true)
			return
		"kamaz_54901":
			_screen.set_shader_parameter("compact", true)
			_display(panel, Vector3(-0.626, 2.098, -2.135), Vector2(0.119, 0.117))
		"drandulet_with_crew":
			_trip_meter(panel)
	for screen in layout.screens:
		var display := _display(panel, screen.frame.origin, screen.size, 0.0, screen.navigation)
		display.basis = screen.frame.basis
	_fit_dials(panel, model, ink)


func _fit_dials(panel: MeshInstance3D, model: String, ink: Color) -> void:
	# Each builder emits the same vertex count per face within a cluster.
	# Sort across the dashboard to handle both circular fans and square decals
	# independently of GLB vertex ordering and chassis fit corrections.
	var faces := -1
	var pointers := -1
	for surface in panel.mesh.get_surface_count():
		match panel.mesh.surface_get_material(surface).resource_name:
			"Speedometer": faces = surface
			"Pointer": pointers = surface
	if faces < 0 or pointers < 0:
		return
	var vertices: PackedVector3Array = panel.mesh.surface_get_arrays(faces)[Mesh.ARRAY_VERTEX]
	var points := Array(vertices)
	points.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x < b.x)
	# Atlas tiles: speed, revs, fuel, throttle, charge. Angles are the parked
	# needle directions from the original Blender builders, clockwise from up.
	var scales := Vector4.ZERO
	var angles := []
	for dial in Layout.CLUSTERS.get(model, []):
		scales[angles.size()] = dial[3]
		angles.append(0.0)
	match model:
		"drandulet_with_crew", "ural_4320":
			scales = Vector4(1, 0, 2, 3)
			angles = [-0.27, -2.28, 0.32, 0.54]
		"gazon_next":
			scales = Vector4(2, 0, 1, 3)
			angles = [0.31, -2.28, -0.43, 0.56]
		"uaz_452":
			scales = Vector4(0, 1, 2, 3)
			angles = [-2.28, -0.43, 0.31, 0.56]
		"kamaz_54901":
			scales = Vector4(0, 1, 0, 0)
			angles = [atan2(0.033, 0.058), atan2(-0.054, 0.041)]
	if angles.is_empty() or points.size() % angles.size() != 0:
		push_warning("No matching instrument layout for " + model)
		return
	var dials := PackedVector4Array()
	dials.resize(4)
	@warning_ignore("integer_division")
	var count := points.size() / angles.size()
	for i in angles.size():
		var bounds := AABB(points[i * count], Vector3.ZERO)
		for j in count:
			bounds = bounds.expand(points[i * count + j])
		var center := bounds.get_center()
		dials[i] = Vector4(center.x, center.y, bounds.size.x * 0.5, angles[i])
	_faces = _material(DIAL_SHADER, ink)
	_faces.set_shader_parameter("dials", dials)
	_faces.set_shader_parameter("scales", scales)
	_faces.set_shader_parameter("round_face", Layout.CLUSTERS.has(model))
	_faces.set_shader_parameter("speed_scale", _speed_scale)
	_faces.set_shader_parameter("ivory", model == "chevrolet_coe")
	_needles = _faces.duplicate()
	_needles.set_shader_parameter("pointers", true)
	panel.set_surface_override_material(faces, _faces)
	panel.set_surface_override_material(pointers, _needles)


func update(truck: TruckController) -> void:
	var level := clampf(truck.economy.fuel_pct, 0.0, 100.0) if truck.economy != null else 100.0
	if _needles != null:
		_needles.set_shader_parameter("readings", Vector4(clampf(truck.speed_kmh / _speed_scale, 0.0, 1.0),
			truck.rpm_norm, level / 100.0, truck.throttle_load))
		if _lights != truck.headlights_on:
			_lights = truck.headlights_on
			_faces.set_shader_parameter("lights", _lights)
			_needles.set_shader_parameter("lights", _lights)
	if _screen != null:
		var gear := truck.current_gear_idx
		match truck.gear_label():
			"N": gear = 10
			"R": gear = 11
			"LOW": gear = 12
		var flags := int(truck.headlights_on) + 2 * int(truck.is_handbraking)
		_screen.set_shader_parameter("data", Vector4(floorf(truck.speed_kmh), level, gear, flags))


static func _cover_wheel(wheel: MeshInstance3D, ink: Color, model: String) -> void:
	# The K5 has a separate Belt material. Other rims share Rubber with
	# the horn boss. Leave the UAZ tape and Ford center stripe intact.
	var rim := "Belt" if model == "kamaz_54901" else "Rubber"
	for surface in wheel.mesh.get_surface_count():
		if wheel.mesh.surface_get_material(surface).resource_name != rim:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = WHEEL_SHADER
		mat.set_shader_parameter("rim_radius", wheel.get_meta("rim_radius", wheel.get_aabb().size.x * 0.5 - 0.018))
		mat.set_shader_parameter("thread_color", ink)
		mat.set_shader_parameter("leather", model in ["kamaz_54901", "maz_5440", "volvo_fh_electric", "ford_etransit_ev", "tesla_semi_ev"])
		mat.set_shader_parameter("hard_rim", ink == AMBER)
		if model == "kraz_255":
			mat.set_shader_parameter("rim_color", Color("23659a"))
		elif model == "chevrolet_coe":
			mat.set_shader_parameter("rim_color", Color("842e28"))
		elif model == "gaz_53":
			mat.set_shader_parameter("tape", true)
		wheel.set_surface_override_material(surface, mat)
		break


static func _material(shader: Shader, ink: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("atlas", ATLAS)
	mat.set_shader_parameter("ink", ink)
	return mat


func _display(parent: Node3D, pos: Vector3, size: Vector2, tilt := 0.0, navigation := false) -> MeshInstance3D:
	var glass := QuadMesh.new()
	glass.size = size
	glass.material = _screen
	var display := MeshInstance3D.new()
	display.name = "NavigationDisplay" if navigation else "CabDisplay"
	display.set_instance_shader_parameter("battery_page", navigation)
	display.mesh = glass
	display.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	display.position = pos
	display.rotation.x = tilt
	parent.add_child(display, true)
	if navigation:
		navigation_display = display
	return display


func _trip_meter(panel: Node3D) -> void:
	# The ZiL horn obscures the stock speedometer from Mikha's eye point.
	# This retrofit sits on the padded dash, below the bottom of the windshield.
	var body := MeshInstance3D.new()
	body.name = "TripMeter"
	body.position = Vector3(-0.477, 1.822, -1.302)
	body.rotation.x = -0.37
	panel.add_child(body)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Successive chamfered rings form the shell, metal trim and recessed glass.
	var previous := PackedVector3Array()
	for profile: Vector3 in [Vector3(0.129, 0.052, -0.079), Vector3(0.141, 0.061, -0.008),
			Vector3(0.137, 0.057, 0.0), Vector3(0.134, 0.054, 0.001),
			Vector3(0.119, 0.044, 0.001), Vector3(0.115, 0.040, -0.005)]:
		var w := profile.x
		var h := profile.y
		var z := profile.z
		var ring := PackedVector3Array()
		var x := w - 0.009
		var y := h - 0.009
		for p: Vector2 in [Vector2(-x, h), Vector2(x, h), Vector2(w, y), Vector2(w, -y),
				Vector2(x, -h), Vector2(-x, -h), Vector2(-w, -y), Vector2(-w, y)]:
			ring.append(Vector3(p.x, p.y, z))
		if previous.is_empty():
			shell.set_color(Color("252423"))
			for i in range(1, 7):
				for vertex in [ring[0], ring[i + 1], ring[i]]:
					shell.add_vertex(vertex)
		else:
			shell.set_color(Color("b9a47b") if is_equal_approx(w, 0.134) else Color("302e29"))
			for i in 8:
				var j := (i + 1) % 8
				for vertex in [previous[i], previous[j], ring[j], previous[i], ring[j], ring[i]]:
					shell.add_vertex(vertex)
		previous = ring
	for x in [-0.126, 0.126]:
		for y in [-0.035, 0.035]:
			var center := Vector3(x, y, 0.002)
			shell.set_color(Color("af9d80"))
			for i in 8:
				shell.add_vertex(center + Vector3.BACK * 0.002)
				for j in [i, i + 1]:
					var angle := -TAU * float(j) / 8.0
					shell.add_vertex(center + Vector3(cos(angle), sin(angle), 0.0) * 0.0055)
	shell.generate_normals()
	body.mesh = shell.commit()
	var trim := StandardMaterial3D.new()
	trim.vertex_color_use_as_albedo = true
	trim.vertex_color_is_srgb = true
	trim.roughness = 0.49
	body.material_override = trim
	_display(body, Vector3(0, 0, -0.0055), Vector2(0.232, 0.082))
