class_name VehicleLabels
extends RefCounted
## Diegetic weathered stencil markings referencing github.com/mibazarow projects
## mounted flush on both sides of playable vehicles and semi-trailers.

const UiArt := preload("res://scripts/ui_art.gd")
const ROOT_NAME := "VehicleLabels"

## Per-model side decal layout: [decal_id, half_x, y, z, width_m, height_m]
const SPECS := {
	"chevrolet_coe.glb": ["coe_elochny", 1.094, 1.80, 1.12, 2.30, 1.15],
	"uaz_452.glb": ["uaz_meha", 0.953, 1.098, 0.45, 1.70, 0.43],
	"rutrike_reys.glb": ["rutrike_seo", 0.627, 0.751, 0.99, 0.72, 0.20],
	"ural_4320.glb": ["door_meha", 1.055, 1.52, -1.05, 0.76, 0.38],
	"tesla_semi_ev.glb": ["tesla_docs", 1.251, 1.36, -0.45, 0.90, 0.39],
	"gazon_next.glb": ["van_design", 1.166, 2.15, 1.35, 2.30, 1.00],
	"smith_newton_ev.glb": ["van_design", 1.236, 2.30, 1.00, 3.10, 1.35],
	"streetscooter_ev.glb": ["van_design", 0.989, 1.40, 1.25, 1.42, 0.62],
	"ford_etransit_ev.glb": ["van_design", 1.010, 1.52, 1.00, 2.15, 0.94],
	"maz_4371.glb": ["trailer_projects", 1.25, 2.38, 1.05, 3.60, 1.18],
}

const TRAILER_SPECS := {
	"curtain": ["trailer_projects", 1.256, 2.62, 0.0, 5.20, 1.70],
}


static func apply(visual: Node3D, model_path: String) -> void:
	if visual == null:
		return
	var filename := model_path.get_file()
	if not SPECS.has(filename):
		return
	_mount(visual, SPECS[filename])


static func apply_trailer(visual: Node3D, kind: String) -> void:
	if visual == null or not TRAILER_SPECS.has(kind):
		return
	_mount(visual, TRAILER_SPECS[kind])


static func _mount(visual: Node3D, spec: Array) -> void:
	var prev := visual.get_node_or_null(ROOT_NAME)
	if prev != null:
		prev.free()
	var tex := UiArt.decal_texture(String(spec[0]))
	if tex == null:
		return
	var root := Node3D.new()
	root.name = ROOT_NAME
	visual.add_child(root)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.roughness = 0.78
	mat.metallic = 0.04
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.08

	var quad := QuadMesh.new()
	quad.size = Vector2(float(spec[4]), float(spec[5]))
	var half_x := float(spec[1])
	var pos_y := float(spec[2])
	var pos_z := float(spec[3])

	for side: float in [-1.0, 1.0]:
		var plate := MeshInstance3D.new()
		plate.name = "SideLeft" if side < 0.0 else "SideRight"
		plate.mesh = quad
		plate.material_override = mat
		plate.position = Vector3(side * half_x, pos_y, pos_z)
		plate.rotation.y = -PI * 0.5 if side < 0.0 else PI * 0.5
		plate.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(plate)
