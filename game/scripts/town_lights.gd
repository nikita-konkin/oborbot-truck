extends MultiMeshInstance3D
## Distant windows and reflected light above settlements around the bay.

const SITES := {
	"pesochny": Vector3(172, 0.075, 0.16),
	"sertolovo": Vector3(228, 0.105, 0.54),
	"sestroretsk_garage": Vector3(308, 0.123, 0.04),
	"sestroretsk_azs": Vector3(74, 0.033, 0.29),
	"gsk_u_deda": Vector3(123, 0.061, 0.12),
	"zelenogorsk": Vector3(379, 0.161, 0.0),
	"zelenogorsk_azs": Vector3(72, 0.031, 0.21),
	"gorskaya_dam_entry": Vector3(160, 0.061, 0.24),
	"gorskaya_azs": Vector3(75, 0.027, 0.34),
	"pesochny_azs": Vector3(75, 0.027, 0.34),
	"dam_dps_post": Vector3(98, 0.039, 0.75),
	"kronstadt": Vector3(406, 0.175, 0.12),
	"kronstadt_azs": Vector3(76, 0.029, 0.24),
	"bronka": Vector3(254, 0.113, 0.78),
	"bronka_azs": Vector3(75, 0.027, 0.38),
	"peterhof": Vector3(286, 0.121, 0.02),
	"peterhof_azs": Vector3(76, 0.034, 0.21),
	"kpp_lakhta": Vector3(110, 0.044, 0.72),
	"kpp_strelna": Vector3(121, 0.046, 0.81),
	"crystal_island": Vector3(89, 0.033, 0.44),
	"arfa": Vector3(142, 0.064, 0.08),
	"chernaya_rechka": Vector3(154, 0.069, 0.36),
	"arfa_azs": Vector3(75, 0.027, 0.34),
}


func build(world: WorldBuilder) -> void:
	name = "TownLights"
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material := ShaderMaterial.new()
	material.shader = preload("res://scripts/town_lights.gdshader")
	material_override = material
	var points := PackedVector3Array()
	var colors := PackedColorArray()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2033
	for id: String in SITES:
		var site: Vector3 = SITES[id]
		var center := world.above_ground(world.poi_position(id), 11.0)
		points.append(center)
		colors.append(Color(site.x, site.y, site.z, 0.0))
		for i in roundi(site.x / 16.0):
			var offset := Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(0.08, 0.69) * site.x
			points.append(world.above_ground(center + offset, rng.randf_range(5.5, 9.0 + site.x * 0.024)))
			colors.append(Color(1.0, rng.randf_range(0.39, 1.38), rng.randf_range(0.0, site.z + 0.15), 1.0))
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = QuadMesh.new()
	multimesh.instance_count = points.size()
	for i in points.size():
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i]))
		multimesh.set_instance_custom_data(i, colors[i])
	extra_cull_margin = 450.0


func weather(day: float, storm: float) -> void:
	material_override.set_shader_parameter("gain", (1.0 - day) * (1.0 - storm) * (1.0 - storm))
