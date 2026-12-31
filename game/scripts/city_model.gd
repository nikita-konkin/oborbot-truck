class_name CityModel
extends RefCounted
## Fuses every finish of a distant building into one surface, so that whole
## districts are drawn together.

const TINTS := {
	"concrete": Color(0.050, 0.056, 0.066), "stone": Color(0.045, 0.045, 0.050), "slate": Color(0.035, 0.042, 0.055),
	"steel": Color(0.040, 0.045, 0.055), "snow": Color(0.115, 0.145, 0.205), "white": Color(0.120, 0.120, 0.125),
	"red": Color(0.160, 0.030, 0.020), "facade_ochre": Color(0.170, 0.100, 0.042), "facade_cream": Color(0.150, 0.122, 0.082),
	"plaster": Color(0.140, 0.110, 0.080), "copper": Color(0.030, 0.070, 0.055), "gold": Color(0.560, 0.300, 0.080),
}
const GLOWS := {
	"rib": Color(0.480, 0.270, 0.100), "halo_ring": Color(0.900, 0.540, 0.220), "uplit": Color(0.420, 0.225, 0.078),
	"lamp": Color(1.000, 0.680, 0.330), "aviation": Color(1.000, 0.050, 0.030),
}
const DARK := Color(0.020, 0.026, 0.038)

var _meshes := {}


func shape(model: String) -> Mesh:
	if not _meshes.has(model):
		_meshes[model] = _fused(model)
	return _meshes[model]


func _fused(model: String) -> Mesh:
	var scene: Node = load("res://assets/models/capital/%s.glb" % model).instantiate()
	var source: Mesh = scene.find_children("*", "MeshInstance3D", true, false)[0].mesh
	scene.free()
	var fusion := SurfaceTool.new()
	fusion.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in source.get_surface_count():
		var title := source.surface_get_material(i).resource_name.get_slice(".", 0)
		var tint: Color = GLOWS.get(title, TINTS.get(title, DARK))
		var kind := 1.0 if GLOWS.has(title) else 0.0
		if title == "window":
			kind = 0.33 if model.begins_with("tower") or model.begins_with("block") or model in ["spire", "hall_curve", "chimneys"] else 0.66
		var sheet := source.surface_get_arrays(i)
		for index: int in sheet[Mesh.ARRAY_INDEX]:
			var shade: float = 1.0 if kind == 1.0 else sheet[Mesh.ARRAY_COLOR][index].r
			fusion.set_color(Color(sqrt(tint.r * shade), sqrt(tint.g * shade), sqrt(tint.b * shade), kind))
			fusion.set_normal(sheet[Mesh.ARRAY_NORMAL][index])
			fusion.set_uv(sheet[Mesh.ARRAY_TEX_UV][index])
			fusion.add_vertex(sheet[Mesh.ARRAY_VERTEX][index])
	fusion.index()
	return fusion.commit()
