extends RefCounted
## Lamp positions measured on the GLB optics in vehicle space (+X side, front is -Z).
## Player, traffic and trailer use the same meshes and mounting points.

const GLOW := preload("res://scripts/lamp_glow.gdshader")
const SCATTER := preload("res://scripts/headlamp_scatter.gdshader")
const SCATTER_LENGTH := 4.0
const CAB_LAYER := 1 << 1
const HEAD_COLOR := Color(1.0, 0.82, 0.57)
const TAIL_COLOR := Color(1.0, 0.035, 0.012)
const MOUNTS := {
	"gaz_24.glb": [Vector3(0.665, 0.657, -2.308), Vector3(0.735, 0.667, 2.284)],
	"gaz_3110.glb": [Vector3(0.565, 0.601, -2.282), Vector3(0.600, 0.613, 2.268)],
	"granta.glb": [Vector3(0.500, 0.616, -2.057), Vector3(0.580, 0.750, 2.051)],
	"moskvich_2141.glb": [Vector3(0.545, 0.575, -2.118), Vector3(0.605, 0.644, 2.104)],
	"niva.glb": [Vector3(0.605, 0.727, -1.804), Vector3(0.620, 0.737, 1.774)],
	"uaz_469.glb": [Vector3(0.590, 0.820, -1.872), Vector3(0.720, 0.765, 1.852)],
	"vaz_2101.glb": [Vector3(0.590, 0.619, -1.991), Vector3(0.586, 0.619, 1.957)],
	"vaz_2106.glb": [Vector3(0.525, 0.622, -2.030), Vector3(0.585, 0.619, 2.004)],
	"vaz_2107.glb": [Vector3(0.530, 0.639, -1.990), Vector3(0.590, 0.589, 1.986)],
	"vaz_2109.glb": [Vector3(0.530, 0.584, -1.944), Vector3(0.585, 0.629, 1.932)],
	"vesta.glb": [Vector3(0.520, 0.624, -2.113), Vector3(0.506, 0.781, 2.106)],
	"gazelle.glb": [Vector3(0.680, 0.880, -2.732), Vector3(0.720, 0.740, 2.700)],
	"kamaz_plow.glb": [Vector3(0.860, 0.880, -3.365), Vector3(0.900, 0.740, 3.625)],
	"liaz_5256.glb": [Vector3(0.780, 0.880, -5.705), Vector3(1.040, 0.940, 5.685)],
	"liaz_677.glb": [Vector3(0.820, 0.920, -5.267), Vector3(0.920, 0.920, 5.265)],
	"paz_3205.glb": [Vector3(0.840, 0.960, -3.496), Vector3(0.960, 0.980, 3.495)],
	"drandulet_with_crew.glb": [Vector3(0.882, 1.059, -3.171), Vector3(0.911, 0.861, 3.256)],
	"rutrike_reys.glb": [Vector3(0.293, 0.721, -1.520), Vector3(0.408, 0.580, 1.726)],
	"gazon_next.glb": [Vector3(0.799, 0.986, -3.284), Vector3(0.850, 0.836, 3.047)],
	"ural_4320.glb": [Vector3(0.860, 1.072, -3.386), Vector3(0.892, 1.028, 3.588)],
	"kamaz_54901.glb": [Vector3(1.055, 1.075, -3.163), Vector3(0.955, 0.677, 3.003)],
	"uaz_452.glb": [Vector3(0.595, 0.976, -2.147), Vector3(0.834, 0.858, 2.104)],
	"ford_etransit_ev.glb": [Vector3(0.670, 0.939, -2.926), Vector3(0.934, 1.536, 2.990)],
	"trailer_curtain.glb": [Vector3.ZERO, Vector3(0.955, 0.956, 5.216)],
	"trailer_flatbed.glb": [Vector3.ZERO, Vector3(0.92, 0.82, 6.748)],
	"trailer_lowboy.glb": [Vector3.ZERO, Vector3(1.11, 0.94, 6.618)],
	"trailer_reefer.glb": [Vector3.ZERO, Vector3(0.92, 0.82, 6.748)],
	"trailer_container.glb": [Vector3.ZERO, Vector3(0.92, 0.82, 6.418)],
	"trailer_tanker.glb": [Vector3.ZERO, Vector3(0.92, 0.82, 6.488)],
	"trailer_logs.glb": [Vector3.ZERO, Vector3(0.92, 0.82, 6.618)],
}

var color := HEAD_COLOR
var head: Vector3
var tail: Vector3
var _tail_spots: Array[SpotLight3D] = []
var _head_glow: ShaderMaterial
var _fog: ShaderMaterial
var _tail_glow: ShaderMaterial
var _on := false
var _braking := false


func _init(visual: Node3D, path: String) -> void:
	var model := path.get_file()
	var embedded := visual.has_node("Headlamp")
	if embedded:
		head = visual.get_node("Headlamp").position
		tail = visual.get_node("RearLamp").position
	else:
		var mounts: Array = MOUNTS[model]
		head = mounts[0]
		tail = mounts[1]
	if model in ["ford_etransit_ev.glb", "kamaz_54901.glb", "rutrike_reys.glb", "volvo_fh_electric.glb", "tesla_semi_ev.glb", "maz_5440.glb", "streetscooter_ev.glb"]:
		color = Color("e4f2ff")
	_head_glow = _glow(head, color)
	if embedded:
		_head_glow.set_shader_parameter("dedicated", true)
		_fog = _glow(head, color)
		_fog.set_shader_parameter("dedicated", true)
	if model == "ford_etransit_ev.glb":
		_head_glow.set_shader_parameter("end_point", Vector3(0.962, 1.098, -2.677))
	elif model == "gazon_next.glb":
		_fog = _glow(Vector3(0.48, 0.92, -3.354), Color("ffbf52"))
		_head_glow.set_shader_parameter("end_point", Vector3(0.955, 1.006, -3.196))
	elif model == "kamaz_54901.glb":
		_head_glow.set_shader_parameter("end_point", Vector3(0.830, 1.026, -3.156))
	_tail_glow = _glow(tail, TAIL_COLOR)
	if model == "ford_etransit_ev.glb":
		_tail_glow.set_shader_parameter("end_point", Vector3(0.934, 1.24, 2.990))
	# Keep the imported glass, fluting and chrome. Only these instances get a
	# second, emissive pass, so F never changes another copy of the same GLB.
	for node in visual.get_children():
		if not node is MeshInstance3D:
			continue
		var front := node.name in [&"Bonnet", &"Cab"]
		if not front and node.name not in [&"Flatbed", &"Cargo", &"Chassis", &"Doors"]:
			continue
		var mesh := node as MeshInstance3D
		for i in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(i) as StandardMaterial3D
			if source == null:
				continue
			if front and source.resource_name not in ["Lens", "Optic", "Lamps", "LED", "DRL", "Fog"]:
				continue
			if not front and source.resource_name not in ["Stop", "Brake"]:
				continue
			var mat := source.duplicate() as StandardMaterial3D
			mat.emission_enabled = false
			mat.next_pass = _head_glow if front else _tail_glow
			if _fog and source.resource_name in ["Fog", "DRL"]:
				mat.next_pass = _fog
			mesh.set_surface_override_material(i, mat)
	if visual.has_node("Body") and "/transport/" in path:
		lenses(visual, model)
	set_state(true, false)


func lenses(visual: Node3D, model: String) -> void:
	var body := visual.get_node("Body") as MeshInstance3D
	_head_glow.set_shader_parameter("dedicated", true)
	_tail_glow.set_shader_parameter("dedicated", true)
	for i in body.mesh.get_surface_count():
		var title := body.mesh.surface_get_material(i).resource_name.get_slice(".", 0)
		if title not in ["headlight", "taillight"] and not (title == "indicator" and model == "kamaz_plow.glb"):
			continue
		var lens := body.get_active_material(i).duplicate() as StandardMaterial3D
		if title == "indicator":
			lens.next_pass = _glow(Vector3(0, 3.09, -2.35), Color("ff9c12"))
			lens.next_pass.set_shader_parameter("beacon", true)
		else:
			lens.next_pass = _head_glow if title == "headlight" else _tail_glow
		body.set_surface_override_material(i, lens)


func _glow(mount: Vector3, tint: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("mount", mount)
	mat.set_shader_parameter("end_point", mount)
	mat.set_shader_parameter("tint", tint)
	return mat


func set_state(on: bool, braking: bool) -> void:
	if on == _on and braking == _braking:
		return
	_on = on
	if _fog:
		_fog.set_shader_parameter("energy", 1.45 if on else 0.0)
	_braking = braking
	_head_glow.set_shader_parameter("energy", 1.85 if on else 0.0)
	_tail_glow.set_shader_parameter("energy", 3.25 if braking else (0.95 if on else 0.0))
	for light in _tail_spots:
		light.light_energy = 0.62 if braking else (0.15 if on else 0.0)


func head_transform(side: float) -> Transform3D:
	var pos := Vector3(side * head.x, head.y, head.z - 0.025)
	return Transform3D(Basis.from_euler(Vector3(deg_to_rad(-5.5), deg_to_rad(-side * 2.0), 0)), pos)


func add_scatter(light: SpotLight3D) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = SCATTER
	mat.set_shader_parameter("reach", SCATTER_LENGTH)
	mat.set_shader_parameter("tint", color)
	var volume := CylinderMesh.new()
	volume.height = SCATTER_LENGTH
	volume.bottom_radius = 0.11
	volume.top_radius = 1.42
	volume.radial_segments = 16
	volume.material = mat
	var beam := MeshInstance3D.new()
	beam.mesh = volume
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beam.rotation.x = -PI / 2.0
	beam.position.z = -SCATTER_LENGTH * 0.5
	light.add_child(beam)


func add_tail_spots(visual: Node3D) -> Array[SpotLight3D]:
	for side: float in [-1.0, 1.0]:
		var light := SpotLight3D.new()
		light.position = Vector3(side * tail.x, tail.y, tail.z + 0.025)
		light.rotation_degrees = Vector3(-22, 180, 0)
		light.light_color = TAIL_COLOR
		light.spot_range = 3.6
		light.spot_angle = 52.0
		light.light_specular = 0.15
		light.light_energy = 0.15
		visual.add_child(light)
		_tail_spots.append(light)
	return _tail_spots
