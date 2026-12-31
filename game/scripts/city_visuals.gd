class_name CityVisuals
extends RefCounted
## Builds 4 distinct 3D Russian/2033 winter building archetypes (dacha, panelka,
## industrial hangar, tower) in spatially-chunked MultiMeshes, plus upgraded
## winter night sky, volumetric fog, and ACES bloom atmosphere.

const CHUNK_SIZE_M := 550.0
const DACHA_PAINTS := [Color("c9b79c"), Color("7f9a86"), Color("86a0b4"), Color("d0a25a"), Color("9c7a5c"), Color("b8b4a8")]
const BLOCK_PAINTS := [Color("d8d6d0"), Color("c9c2b0"), Color("b9c2ca"), Color("cfc6b8")]
const HANGAR_PAINTS := [Color("8fa3ad"), Color("7d9488"), Color("a8a49c"), Color("a3765e")]


static func choose_archetype(x: float, z: float, levels: int, seed_val: int) -> String:
	if levels >= 7:
		return "tower_2033"
	var near_port := (
		Vector2(x + 4944.0, z - 5911.0).length() < 900.0 # Bronka
		or Vector2(x + 782.0, z + 1904.0).length() < 550.0 # GSK U Deda
		or Vector2(x + 3263.0, z - 3340.0).length() < 650.0 and (seed_val % 3 == 0) # Kronstadt docks
	)
	if levels <= 2:
		if near_port or (seed_val % 5 == 0):
			return "industrial_hangar"
		return "dacha_winter"
	if levels <= 3 and near_port:
		return "industrial_hangar"
	return "khrushchevka_panel"


static func build_city_buildings(parent: Node3D, placements: Array[Dictionary]) -> Dictionary:
	var mats := _create_materials()
	var meshes := {
		"khrushchevka_panel": _build_panelka_mesh(mats.panelka, mats.snow_roof, mats.trim_concrete),
		"industrial_hangar": _build_industrial_mesh(mats.industrial, mats.snow_roof, mats.trim_dark),
		"tower_2033": _build_tower_mesh(mats.tower, mats.snow_roof, mats.trim_concrete, mats.beacon_red),
	}

	var tier_nodes := {}
	for tname in ["BuildingsLow", "BuildingsMid", "BuildingsHigh"]:
		var n := Node3D.new()
		n.name = tname
		parent.add_child(n)
		tier_nodes[tname] = n

	# Group placements by (tier_name, archetype, chunk_x, chunk_z) for clean frustum culling!
	var buckets: Dictionary = {}
	var houses := {}
	var counts := {"dacha_winter": 0, "khrushchevka_panel": 0, "industrial_hangar": 0, "tower_2033": 0}
	for item: Dictionary in placements:
		var x := float(item.x)
		var y := float(item.y)
		var z := float(item.z)
		var w := float(item.w)
		var h := float(item.h)
		var d := float(item.d)
		var yaw := float(item.yaw)
		var levels := int(item.levels)
		var arch := String(item.archetype)
		if not item.get("model", "").is_empty():
			var cell := Vector2i(floori(x / 128.0), floori(z / 128.0))
			if item.model.begins_with("stalinka_"):
				cell = Vector2i(roundi(x), roundi(z))
			var poses: Array = houses.get_or_add(item.model, {}).get_or_add(cell, [])
			poses.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(x, y, z)))
			counts[arch] += 1
			continue
		if arch == "khrushchevka_panel":
			Settlement.dress(item, houses)
		var tier_name := "BuildingsLow" if levels <= 3 else ("BuildingsMid" if levels <= 6 else "BuildingsHigh")
		var cx := floori(x / CHUNK_SIZE_M)
		var cz := floori(z / CHUNK_SIZE_M)
		var key := "%s|%s|%d|%d" % [tier_name, arch, cx, cz]
		if not buckets.has(key):
			buckets[key] = {"tier": tier_name, "arch": arch, "xforms": [], "colors": []}
		# Local-axis scaling after rotation preserves rectangular footprints without shearing!
		var basis := Basis(Vector3.UP, yaw).scaled_local(Vector3(w, h, d))
		buckets[key].xforms.append(Transform3D(basis, Vector3(x, y, z)))
		buckets[key].colors.append(item.color)
		counts[arch] = int(counts.get(arch, 0)) + 1

	var chunk_count := _houses(tier_nodes.BuildingsLow, houses)
	for key in buckets.keys():
		var bucket: Dictionary = buckets[key]
		var xforms: Array = bucket.xforms
		var cols: Array = bucket.colors
		if xforms.is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = meshes[String(bucket.arch)]
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
			mm.set_instance_color(i, cols[i])
		var inst := MultiMeshInstance3D.new()
		inst.name = "%s_%d" % [String(bucket.arch), chunk_count]
		inst.multimesh = mm
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var tier_key := String(bucket.tier)
		inst.visibility_range_end = 3800.0 if tier_key == "BuildingsHigh" else (2600.0 if tier_key == "BuildingsMid" else 2200.0)
		var holder: Node3D = tier_nodes[tier_key]
		holder.add_child(inst)
		chunk_count += 1

	return {"chunks": chunk_count, "counts": counts}


static func _houses(parent: Node3D, houses: Dictionary) -> int:
	var count := 0
	for model: String in houses:
		var folder := "industry" if model in ["boiler_house", "factory"] else "houses"
		var part := model == "porch" or model in Settlement.BALCONIES
		if model in Settlement.LOTS or part or model.begins_with("stalinka_"):
			folder = "city"
		if model in Works.SHEDS:
			folder = "works"
		var mesh := PropBatch.shape(folder, model)
		var distant := PropBatch.shape(folder, model + "_far")
		for cell: Vector2i in houses[model]:
			var poses: Array = houses[model][cell]
			var center: Vector3 = poses[0].origin
			var near := PropBatch.batch(mesh, poses, center, 130.0)
			var far := PropBatch.batch(distant, poses, center, 220.0 if part else 2000.0, 130.0)
			far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			near.visibility_range_end = far.visibility_range_begin
			near.name = "%s_near_%d" % [model, count]
			far.name = "%s_far_%d" % [model, count]
			var bounds := AABB()
			for pose: Transform3D in poses:
				var local := pose.translated(-center)
				bounds = bounds.merge(local * mesh.get_aabb()).merge(local * distant.get_aabb())
			if model.begins_with("stalinka_"):
				var offset := Vector3.ZERO if model == "stalinka_corner" else Vector3(24.5, 0, 6.5)
				var turn: Basis = poses[0].basis
				bounds = Transform3D(turn, Vector3.ZERO) * AABB(Vector3(-13, 0, -13) - offset, Vector3(52, 27, 26))
			near.custom_aabb = bounds
			far.custom_aabb = near.custom_aabb
			parent.add_child(near)
			parent.add_child(far)
			count += 1
	return count


static func apply_winter_atmosphere(world_env: WorldEnvironment, moon_light: DirectionalLight3D) -> Dictionary:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.012, 0.022, 0.055)
	sky_mat.sky_horizon_color = Color(0.065, 0.095, 0.165)
	sky_mat.sky_curve = 0.22
	sky_mat.ground_bottom_color = Color(0.015, 0.020, 0.032)
	sky_mat.ground_horizon_color = Color(0.055, 0.075, 0.130)
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.35
	sky.sky_material = sky_mat
	env.sky = sky

	# ACES Filmic tonemapping + subtle bloom for warm apartment windows, headlights, AZS neon & spire.
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.tonemap_white = 4.5
	env.ssao_enabled = true
	env.ssao_radius = 1.15
	env.ssao_intensity = 1.4
	env.ssao_power = 1.2
	env.ssao_light_affect = 0.22
	env.glow_enabled = true
	env.glow_bloom = 0.12
	env.glow_intensity = 0.48
	env.glow_strength = 0.85
	env.glow_hdr_threshold = 0.95
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# Crisp winter night depth fog + subtle volumetric fog for real headlight beams.
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_density = 0.00038
	env.fog_light_color = Color(0.32, 0.42, 0.58)
	env.fog_aerial_perspective = 0.35
	env.fog_sky_affect = 0.15
	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0028
	env.volumetric_fog_albedo = Color(0.42, 0.52, 0.68)
	env.volumetric_fog_emission = Color(0.02, 0.03, 0.05)
	env.volumetric_fog_anisotropy = 0.62
	env.volumetric_fog_length = 120.0

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.36, 0.42, 0.52)
	env.ambient_light_sky_contribution = 0.45
	env.ambient_light_energy = 0.92
	world_env.environment = env

	if moon_light != null:
		moon_light.sky_mode = DirectionalLight3D.SKY_MODE_LIGHT_ONLY
		moon_light.light_color = Color(0.62, 0.72, 0.92)
		moon_light.light_energy = 0.82
		moon_light.rotation_degrees = Vector3(-44.0, -35.0, 0.0)
		moon_light.shadow_enabled = true
		moon_light.directional_shadow_max_distance = 135.0
		moon_light.shadow_blur = 0.82
		moon_light.shadow_bias = 0.08
		moon_light.shadow_normal_bias = 1.45

	return {"env": env, "sky_material": sky_mat}


static func update_atmosphere_time(env: Environment, sky_mat: ProceduralSkyMaterial, moon_light: DirectionalLight3D, hour: float) -> float:
	if env == null or sky_mat == null or moon_light == null:
		return 0.0
	var twilight := clampf(sin(clampf((hour - 6.0) / 12.0, 0.0, 1.0) * PI), 0.0, 1.0)
	sky_mat.sky_top_color = Color(0.020, 0.030, 0.050).lerp(Color(0.085, 0.115, 0.165), twilight)
	sky_mat.sky_horizon_color = Color(0.085, 0.105, 0.145).lerp(Color(0.21, 0.25, 0.32), twilight)
	sky_mat.ground_horizon_color = sky_mat.sky_horizon_color.lerp(Color(0.22, 0.29, 0.41), 0.24)
	moon_light.rotation_degrees = Vector3(lerpf(-38, -19, twilight), -35, 0)
	moon_light.light_color = Color(0.72, 0.81, 0.96).lerp(Color(0.89, 0.91, 0.97), twilight)
	env.volumetric_fog_albedo = Color(0.46, 0.51, 0.60).lerp(Color(0.62, 0.66, 0.74), twilight)
	var daylight := smoothstep(0.0, 1.0, twilight)
	env.ambient_light_energy = lerpf(0.215, 0.95, daylight)
	var shade := Color(0.53, 0.61, 0.74).srgb_to_linear()
	var noon := Color(0.36, 0.42, 0.52).srgb_to_linear()
	env.ambient_light_color = shade.lerp(noon, daylight * 0.95 / env.ambient_light_energy).linear_to_srgb()
	moon_light.light_energy = lerpf(0.155, 1.08, daylight)
	return twilight


# --------------------------------------------------------------------------
# Materials
# --------------------------------------------------------------------------

static func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path) as Texture2D
	return null


static func _facade(prefix: String, wall: String, paints: Array, brick_share: float, glow: float) -> ShaderMaterial:
	var material := Surfaces.facade(wall, paints, brick_share, glow)
	for map in ["albedo", "normal", "emission"]:
		material.set_shader_parameter("sheet_" + map, _load_tex("res://assets/textures/buildings/%s_%s.png" % [prefix, map]))
	if prefix == "panelka":
		material.set_shader_parameter("storeys", 5.0)
	return material


static func _create_materials() -> Dictionary:
	var beacon_red := StandardMaterial3D.new()
	beacon_red.albedo_color = Color(0.95, 0.22, 0.18)
	beacon_red.emission_enabled = true
	beacon_red.emission = Color(1.0, 0.24, 0.16)
	beacon_red.emission_energy_multiplier = 2.4

	return {
		"panelka": _facade("panelka", "concrete", BLOCK_PAINTS, 0.2, 1.25),
		"industrial": _facade("industrial", "steel", HANGAR_PAINTS, 0.3, 1.15),
		"tower": _facade("tower", "concrete", BLOCK_PAINTS, 0.0, 1.30),
		"snow_roof": Surfaces.pack(),
		"trim_concrete": Surfaces.cladding("concrete"),
		"trim_dark": Surfaces.cladding("brick", Color(0.62, 0.55, 0.52)),
		"beacon_red": beacon_red,
	}


# --------------------------------------------------------------------------
# 3 Architectural 3D ArrayMeshes (ground-centered origin Y = 0..1)
# --------------------------------------------------------------------------

static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, u1: float = 1.0, v1: float = 1.0, u0 := 0.0) -> void:
	# Guarantee Godot clockwise outward-facing winding: (v2 - v0) x (v1 - v0) aligns with n!
	var flip := (c - a).cross(b - a).dot(n) < 0.0
	st.set_normal(n)
	if not flip:
		st.set_uv(Vector2(u0, v1)); st.add_vertex(a)
		st.set_uv(Vector2(u0 + u1, v1)); st.add_vertex(b)
		st.set_uv(Vector2(u0 + u1, 0.0)); st.add_vertex(c)
		st.set_normal(n)
		st.set_uv(Vector2(u0, v1)); st.add_vertex(a)
		st.set_uv(Vector2(u0 + u1, 0.0)); st.add_vertex(c)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(d)
	else:
		st.set_uv(Vector2(u0, v1)); st.add_vertex(a)
		st.set_uv(Vector2(u0 + u1, 0.0)); st.add_vertex(c)
		st.set_uv(Vector2(u0 + u1, v1)); st.add_vertex(b)
		st.set_normal(n)
		st.set_uv(Vector2(u0, v1)); st.add_vertex(a)
		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(d)
		st.set_uv(Vector2(u0 + u1, 0.0)); st.add_vertex(c)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	var flip := (c - a).cross(b - a).dot(n) < 0.0
	st.set_normal(n)
	if not flip:
		st.set_uv(ua); st.add_vertex(a)
		st.set_uv(ub); st.add_vertex(b)
		st.set_uv(uc); st.add_vertex(c)
	else:
		st.set_uv(ua); st.add_vertex(a)
		st.set_uv(uc); st.add_vertex(c)
		st.set_uv(ub); st.add_vertex(b)


static func _add_box_walls_only(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float, u_rep: float, v_rep: float, u0 := 0.0) -> void:
	_quad(st, Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x0, y1, z0), Vector3(0, 0, -1), u_rep, v_rep, u0)
	_quad(st, Vector3(x1, y0, z1), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(0, 0, 1), u_rep, v_rep, u0)
	_quad(st, Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(-1, 0, 0), u_rep, v_rep, u0)
	_quad(st, Vector3(x1, y0, z0), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0), Vector3(1, 0, 0), u_rep, v_rep, u0)


static func _add_full_box(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	_add_box_walls_only(st, x0, x1, y0, y1, z0, z1, 1.0, 1.0)
	_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(0, 1, 0), 1.0, 1.0)


static func _build_panelka_mesh(wall_mat: Material, roof_mat: Material, trim_mat: Material) -> ArrayMesh:
	# Classic Leningrad 3-6 floor panel block: concrete walls + 3D projecting balconies + parapet + stairwell penthouse.
	var mesh := ArrayMesh.new()
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box_walls_only(st_w, -0.50, 0.50, 0.0, 0.94, -0.50, 0.50, 1.25, 1.25)
	st_w.commit(mesh)
	mesh.surface_set_material(0, wall_mat)

	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Thick snow roof inside parapet + stairwell penthouse snow cap
	_quad(st_r, Vector3(-0.47, 0.96, -0.47), Vector3(0.47, 0.96, -0.47), Vector3(0.47, 0.96, 0.47), Vector3(-0.47, 0.96, 0.47), Vector3(0, 1, 0), 1.0, 1.0)
	_quad(st_r, Vector3(-0.18, 1.09, -0.16), Vector3(0.18, 1.09, -0.16), Vector3(0.18, 1.09, 0.16), Vector3(-0.18, 1.09, 0.16), Vector3(0, 1, 0), 0.5, 0.5)
	st_r.commit(mesh)
	mesh.surface_set_material(1, roof_mat)

	var st_t := SurfaceTool.new()
	st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Roof parapet walls (4 sides)
	_add_full_box(st_t, -0.51, 0.51, 0.93, 1.00, -0.51, -0.46)
	_add_full_box(st_t, -0.51, 0.51, 0.93, 1.00, 0.46, 0.51)
	_add_full_box(st_t, -0.51, -0.46, 0.93, 1.00, -0.46, 0.46)
	_add_full_box(st_t, 0.46, 0.51, 0.93, 1.00, -0.46, 0.46)
	# Stairwell rooftop penthouse box
	_add_full_box(st_t, -0.18, 0.18, 0.95, 1.08, -0.16, 0.16)
	st_t.commit(mesh)
	mesh.surface_set_material(2, trim_mat)
	return mesh


static func _build_industrial_mesh(wall_mat: Material, roof_mat: Material, trim_mat: Material) -> ArrayMesh:
	# Corrugated metal & concrete warehouse/hangar with low-pitched gabled snow roof & loading hood.
	var mesh := ArrayMesh.new()
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	var eave_y := 0.78
	_add_box_walls_only(st_w, -0.50, 0.50, 0.0, eave_y, -0.50, 0.50, 1.4, 1.0)
	_tri(st_w, Vector3(-0.50, eave_y, -0.50), Vector3(0.50, eave_y, -0.50), Vector3(0.0, 1.00, -0.50), Vector3(0, 0, -1), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.7))
	_tri(st_w, Vector3(0.50, eave_y, 0.50), Vector3(-0.50, eave_y, 0.50), Vector3(0.0, 1.00, 0.50), Vector3(0, 0, 1), Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 0.7))
	st_w.commit(mesh)
	mesh.surface_set_material(0, wall_mat)

	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n_l := Vector3(-0.42, 0.91, 0.0).normalized()
	var n_r := Vector3(0.42, 0.91, 0.0).normalized()
	_quad(st_r, Vector3(-0.54, eave_y - 0.02, 0.54), Vector3(-0.54, eave_y - 0.02, -0.54), Vector3(0.0, 1.02, -0.54), Vector3(0.0, 1.02, 0.54), n_l, 1.2, 1.0)
	_quad(st_r, Vector3(0.54, eave_y - 0.02, -0.54), Vector3(0.54, eave_y - 0.02, 0.54), Vector3(0.0, 1.02, 0.54), Vector3(0.0, 1.02, -0.54), n_r, 1.2, 1.0)
	st_r.commit(mesh)
	mesh.surface_set_material(1, roof_mat)

	var st_t := SurfaceTool.new()
	st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cargo loading bay steel hood + corner buttresses
	_add_full_box(st_t, -0.24, 0.24, 0.42, 0.48, 0.50, 0.60)
	_add_full_box(st_t, -0.52, -0.46, 0.0, eave_y, -0.52, -0.46)
	_add_full_box(st_t, 0.46, 0.52, 0.0, eave_y, -0.52, -0.46)
	_add_full_box(st_t, -0.52, -0.46, 0.0, eave_y, 0.46, 0.52)
	_add_full_box(st_t, 0.46, 0.52, 0.0, eave_y, 0.46, 0.52)
	st_t.commit(mesh)
	mesh.surface_set_material(2, trim_mat)
	return mesh


static func _build_tower_mesh(wall_mat: Material, roof_mat: Material, trim_mat: Material, beacon_mat: Material) -> ArrayMesh:
	# Tall 7-20 floor urban block: darker podium + tower shaft + stepped mechanical crown + snow roof + red aviation marker.
	var mesh := ArrayMesh.new()
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box_walls_only(st_w, -0.48, 0.48, 0.12, 0.90, -0.48, 0.48, 1.25, 2.0)
	st_w.commit(mesh)
	mesh.surface_set_material(0, wall_mat)

	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	_quad(st_r, Vector3(-0.48, 0.905, -0.48), Vector3(0.48, 0.905, -0.48), Vector3(0.48, 0.905, 0.48), Vector3(-0.48, 0.905, 0.48), Vector3(0, 1, 0), 1.0, 1.0)
	_quad(st_r, Vector3(-0.34, 0.995, -0.34), Vector3(0.34, 0.995, -0.34), Vector3(0.34, 0.995, 0.34), Vector3(-0.34, 0.995, 0.34), Vector3(0, 1, 0), 0.7, 0.7)
	st_r.commit(mesh)
	mesh.surface_set_material(1, roof_mat)

	var st_t := SurfaceTool.new()
	st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Darker podium base + stepped mechanical penthouse
	_add_full_box(st_t, -0.52, 0.52, 0.0, 0.12, -0.52, 0.52)
	_add_full_box(st_t, -0.34, 0.34, 0.90, 0.99, -0.34, 0.34)
	st_t.commit(mesh)
	mesh.surface_set_material(2, trim_mat)

	var st_b := SurfaceTool.new()
	st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Subtle rooftop aviation warning marker cube
	_add_full_box(st_b, -0.05, 0.05, 0.99, 1.03, -0.05, 0.05)
	st_b.commit(mesh)
	mesh.surface_set_material(3, beacon_mat)
	return mesh
