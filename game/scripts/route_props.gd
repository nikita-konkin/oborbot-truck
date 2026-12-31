extends RefCounted
## First-route winter environmental props for Mikha's Sestroretsk Garage and
## AZS №14 (GRAPHICS_PLAN Stages 4 & 5): spare tire stacks, oil drums, crates,
## snow shovel, fire-safety sand box, and the iconic Petroelektrosbyt 4.92 ₽
## "Подпитка мозгов" transformer cabinet.

const UiArt := preload("res://scripts/ui_art.gd")


static func decorate_garage(root: Node3D) -> void:
	if root == null or root.get_node_or_null("GarageProps") != null:
		return
	var props := Node3D.new()
	props.name = "GarageProps"
	root.add_child(props)

	var rubber := _mat(Color("1c2024"), 0.88)
	var rim := _mat(Color("667078"), 0.48, 0.55)
	var snow := _mat(Color("d6e4f0"), 0.86)
	var drum_red := _mat(Color("8e2c26"), 0.56, 0.25)
	var drum_teal := _mat(Color("2c6268"), 0.56, 0.25)
	var wood := _mat(Color("785838"), 0.88)
	var steel := _mat(Color("3c444c"), 0.52, 0.5)
	var amber := _mat(Color("ffb854"), 0.25, 0.0, Color("ffb854"), 2.6)

	# 1. Right front brick wall: framed "Ёлочный дворик" poster + lamp hood
	_poster(props, "GarageNoticePoster", Vector3(3.15, 2.05, 3.30), Vector2(1.08, 1.44), 0.0, UiArt.poster_texture("elochny_dvorik"), 0.36)
	_box(props, "PosterLampHood", Vector3(3.15, 2.86, 3.36), Vector3(0.74, 0.09, 0.22), steel)
	_box(props, "PosterLampGlow", Vector3(3.15, 2.81, 3.36), Vector3(0.56, 0.04, 0.12), amber)

	# 2. Left exterior flank: stack of 3 weathered ZIL spare tires + 2 snow-capped oil drums
	var tire_mesh := TorusMesh.new()
	tire_mesh.inner_radius = 0.22
	tire_mesh.outer_radius = 0.48
	tire_mesh.rings = 18
	tire_mesh.ring_segments = 12
	for i in 3:
		var t := MeshInstance3D.new()
		t.name = "SpareTire%d" % i
		t.mesh = tire_mesh
		t.material_override = rubber
		t.position = Vector3(-5.55 + float(i % 2) * 0.05, 0.34 + float(i) * 0.26, 1.55)
		t.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		props.add_child(t)
	_cyl(props, "TireSnowCap", Vector3(-5.55, 1.01, 1.55), 0.44, 0.08, snow)
	_cyl(props, "TireHub", Vector3(-5.55, 0.62, 1.55), 0.22, 0.52, rim)

	for d_idx in 2:
		var dz := 0.35 - float(d_idx) * 0.82
		_cyl(props, "OilDrum%d" % d_idx, Vector3(-5.55, 0.68, dz), 0.32, 0.96, drum_red if d_idx == 0 else drum_teal)
		_cyl(props, "OilDrumSnow%d" % d_idx, Vector3(-5.55, 1.19, dz), 0.31, 0.06, snow)

	# 3. Right exterior flank: pallet + spare parts crate + leaning winter snow shovel
	_box(props, "PartsPallet", Vector3(5.65, 0.28, 1.35), Vector3(1.25, 0.16, 1.25), wood)
	_box(props, "PartsCrate", Vector3(5.65, 0.78, 1.35), Vector3(0.95, 0.84, 0.92), wood)
	_box(props, "CrateSnowCap", Vector3(5.65, 1.24, 1.35), Vector3(0.97, 0.09, 0.94), snow)
	var shovel := Node3D.new()
	shovel.name = "SnowShovel"
	shovel.position = Vector3(5.15, 0.82, 2.75)
	shovel.rotation = Vector3(-0.24, 0.15, 0.18)
	props.add_child(shovel)
	_cyl(shovel, "Shaft", Vector3(0, 0.18, 0), 0.022, 1.25, wood)
	_box(shovel, "Scoop", Vector3(0, -0.45, 0.02), Vector3(0.42, 0.34, 0.05), drum_red)


static func decorate_azs(root: Node3D) -> void:
	if root == null or root.get_node_or_null("AzsProps") != null:
		return
	var props := Node3D.new()
	props.name = "AzsProps"
	root.add_child(props)

	var olive := _mat(Color("34463b"), 0.64, 0.38)
	var dark_steel := _mat(Color("242a2e"), 0.52, 0.55)
	var snow := _mat(Color("d6e4f0"), 0.86)
	var cable_mat := _mat(Color("16181a"), 0.72)
	var hazard := _mat(Color("e6ae36"), 0.52)
	var red_fire := _mat(Color("b62822"), 0.46, 0.15)
	var amber := _mat(Color("ffb854"), 0.25, 0.0, Color("ffb854"), 2.4)

	# 1. Iconic Petroelektrosbyt 4.92 ₽ "Подпитка мозгов" transformer cabinet beside the rear kiosk
	var cab := Node3D.new()
	cab.name = "TransformerCabinet492"
	cab.position = Vector3(-2.35, 0.20, -6.15)
	props.add_child(cab)
	_box(cab, "Base", Vector3(0, 0.10, 0), Vector3(1.66, 0.20, 0.96), dark_steel)
	_box(cab, "Body", Vector3(0, 1.22, 0), Vector3(1.54, 2.08, 0.84), olive)
	_box(cab, "RoofLip", Vector3(0, 2.30, 0.04), Vector3(1.68, 0.10, 0.96), dark_steel)
	_box(cab, "SnowCap", Vector3(0, 2.39, 0.02), Vector3(1.60, 0.10, 0.88), snow)
	_box(cab, "SideBreakerBox", Vector3(0.86, 1.25, 0.0), Vector3(0.20, 0.68, 0.44), dark_steel)
	_box(cab, "LampHood", Vector3(0, 2.32, 0.56), Vector3(1.10, 0.08, 0.22), dark_steel)
	_box(cab, "LampGlow", Vector3(0, 2.27, 0.56), Vector3(0.88, 0.04, 0.12), amber)
	_box(cab, "HazardKick", Vector3(0, 0.24, 0.43), Vector3(1.50, 0.10, 0.04), hazard)
	# Emissive textured front face with 3 glowing amber analog gauges & "4.92 ₽"
	_poster(cab, "CabinetFace492", Vector3(0, 1.25, 0.43), Vector2(1.44, 1.92), 0.0, UiArt.load_texture("res://assets/textures/azs_cabinet_492.png"), 0.62)
	# Coiled thick high-voltage charging cable hanging on the left hook
	var coil_mesh := TorusMesh.new()
	coil_mesh.inner_radius = 0.16
	coil_mesh.outer_radius = 0.24
	coil_mesh.rings = 16
	coil_mesh.ring_segments = 10
	for c_idx in 2:
		var coil := MeshInstance3D.new()
		coil.name = "ChargeCable%d" % c_idx
		coil.mesh = coil_mesh
		coil.material_override = cable_mat
		coil.position = Vector3(-0.82 - float(c_idx) * 0.05, 1.05, 0.08)
		coil.rotation.z = PI * 0.5
		coil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cab.add_child(coil)

	# 2. Framed Petroelektrosbyt 4.92 poster mounted on the front face of the brick kiosk
	_poster(props, "AzsKioskPoster", Vector3(2.5, 1.85, -4.74), Vector2(1.05, 1.40), 0.0, UiArt.poster_texture("petroelektrosbyt"), 0.34)

	# 3. Red Soviet fire-safety sand box ("ПЕСОК") + extinguisher beside the kiosk
	var fire := Node3D.new()
	fire.name = "FireSafetyCorner"
	fire.position = Vector3(5.65, 0.20, -5.85)
	props.add_child(fire)
	_box(fire, "SandBox", Vector3(0, 0.42, 0), Vector3(1.25, 0.84, 0.78), red_fire)
	_box(fire, "SandBoxLid", Vector3(0, 0.88, 0), Vector3(1.32, 0.08, 0.84), dark_steel)
	_box(fire, "SandBoxSnow", Vector3(0, 0.95, 0), Vector3(1.24, 0.07, 0.76), snow)
	_cyl(fire, "Extinguisher", Vector3(-0.84, 0.42, 0.15), 0.12, 0.78, red_fire)
	_cyl(fire, "ExtinguisherValve", Vector3(-0.84, 0.86, 0.15), 0.05, 0.12, dark_steel)


static func _poster(parent: Node3D, node_name: String, pos: Vector3, size_xy: Vector2, yaw: float, tex: Texture2D, emit_e: float) -> void:
	if tex == null:
		return
	var quad := QuadMesh.new()
	quad.size = size_xy
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.68
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = emit_e
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = yaw
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	parent.add_child(mi)


static func _box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 16
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 220.0
	parent.add_child(mi)
	return mi


static func _mat(albedo: Color, rough: float, metal: float = 0.0, emission: Color = Color.BLACK, emit_e: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	if emit_e > 0.0:
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = emit_e
	return m
