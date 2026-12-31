extends SceneTree
## Checks the diffuse response of painted and shaded industrial meshes.


func _init() -> void:
	var failures := 0
	for surface in ["concrete", "paint"]:
		var wall := Surfaces.named(surface) as ShaderMaterial
		if not wall or wall.get_shader_parameter("painted") != (surface == "paint") or wall.get_shader_parameter("wall_normal") != Surfaces.photo(surface, "normal"):
			printerr("The %s finish lost its normal map or paint treatment" % surface)
			failures += 1
	for surface in ["steel", "brick"]:
		var skin := Surfaces.skin(surface)
		if skin.emission_enabled or not skin.vertex_color_use_as_albedo or skin.albedo_color.get_luminance() < 1.0:
			printerr("The %s finish darkens vertex shading or emits light" % surface)
			failures += 1
	quit(1 if failures else 0)
