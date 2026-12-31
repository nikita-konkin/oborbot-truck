extends RefCounted
## Diegetic 3D cab props (Stage 7 of GRAPHICS_PLAN): Mikha's Soviet thermos,
## roll of blue electrical tape, screwdriver, cigarette pack & lighter,
## CB radio handset ("Лён-33"), rugged Android phone running MEHA · 546,
## and Oborbot's taped power/USB cables.
## Mounted directly onto OborbotPad so they appear in all 22 cabs and inherit
## warm CabLamp lighting automatically.

const UiArt := preload("res://scripts/ui_art.gd")


static func populate(pad: Node3D, compact := false) -> void:
	if pad == null or pad.get_node_or_null("CabProps") != null:
		return
	var group := Node3D.new()
	group.name = "CabProps"
	pad.add_child(group)

	var steel := _mat(Color("b6bcc2"), 0.28, 0.85)
	var dark_steel := _mat(Color("262b30"), 0.52, 0.45)
	var crimson := _mat(Color("b82a24"), 0.42, 0.12)
	var tape_blue := _mat(Color("2274d6"), 0.36, 0.05)
	var cardboard := _mat(Color("bda67c"), 0.88, 0.0)
	var brass := _mat(Color("b89a5a"), 0.38, 0.72)
	var cream := _mat(Color("e8dec2"), 0.72, 0.0)
	var amber_glow := _mat(Color("f0a030"), 0.25, 0.1, Color("f09a28"), 0.45)
	var led_green := _mat(Color("52e686"), 0.2, 0.0, Color("52e686"), 2.4)
	var cable_mat := _mat(Color("181a1c"), 0.68, 0.05)

	# 1. Soviet stainless thermos in a brass dash ring (to Oborbot's right)
	var thermos := Node3D.new()
	thermos.name = "Thermos"
	thermos.position = Vector3(0.205, 0.0, 0.038)
	group.add_child(thermos)
	_cyl(thermos, "Ring", Vector3(0, 0.018, 0), 0.038, 0.036, brass)
	_cyl(thermos, "Body", Vector3(0, 0.072, 0), 0.031, 0.132, steel)
	_cyl(thermos, "Grip", Vector3(0, 0.068, 0), 0.0325, 0.044, dark_steel)
	_cyl(thermos, "Cap", Vector3(0, 0.150, 0), 0.032, 0.032, crimson)

	# 2. Iconic roll of bright blue electrical tape ("Синяя изолента")
	var tape := Node3D.new()
	tape.name = "BlueTape"
	tape.position = Vector3(0.145, 0.014, 0.132)
	group.add_child(tape)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.018
	torus.outer_radius = 0.033
	torus.rings = 16
	torus.ring_segments = 12
	var tape_mi := MeshInstance3D.new()
	tape_mi.mesh = torus
	tape_mi.material_override = tape_blue
	tape_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tape.add_child(tape_mi)
	_cyl(tape, "Core", Vector3.ZERO, 0.019, 0.018, cardboard)

	# 3. Red-handled screwdriver next to the tape
	var driver := Node3D.new()
	driver.name = "Screwdriver"
	driver.position = Vector3(0.082, 0.010, 0.144)
	driver.rotation = Vector3(0.0, 0.28, PI * 0.5)
	group.add_child(driver)
	_cyl(driver, "Handle", Vector3(0, -0.036, 0), 0.009, 0.058, crimson)
	_cyl(driver, "Shaft", Vector3(0, 0.026, 0), 0.0024, 0.072, steel)

	# 4. Mikha's cigarette pack + amber lighter ("брошу с 1 января")
	var smokes := Node3D.new()
	smokes.name = "SmokesAndLighter"
	smokes.position = Vector3(-0.155, 0.0, 0.125)
	smokes.rotation.y = 0.22
	group.add_child(smokes)
	_box(smokes, "Pack", Vector3(0, 0.010, 0), Vector3(0.056, 0.020, 0.082), cream)
	_box(smokes, "PackStripe", Vector3(0, 0.0205, -0.018), Vector3(0.0565, 0.002, 0.026), crimson)
	_box(smokes, "LighterBody", Vector3(0.044, 0.008, 0.010), Vector3(0.022, 0.014, 0.062), amber_glow)
	_box(smokes, "LighterCap", Vector3(0.044, 0.008, -0.025), Vector3(0.022, 0.0145, 0.016), steel)

	# 5. CB Radio "Лён-33" handset with glowing green RX LED
	var cb := Node3D.new()
	cb.name = "CbHandset"
	cb.position = Vector3(-0.143, 0.016, 0.036) if compact else Vector3(-0.215, 0.016, 0.088)
	cb.rotation = Vector3(0.0, -0.35, 0.0)
	group.add_child(cb)
	_box(cb, "Body", Vector3.ZERO, Vector3(0.046, 0.028, 0.072), dark_steel)
	_box(cb, "Grille", Vector3(0, 0.0148, -0.010), Vector3(0.034, 0.003, 0.030), steel)
	_box(cb, "PttButton", Vector3(-0.024, 0.0, 0.0), Vector3(0.005, 0.014, 0.026), crimson)
	_box(cb, "RxLed", Vector3(0.012, 0.015, 0.020), Vector3(0.007, 0.004, 0.007), led_green)

	# 6. Taped USB / power cables snaking behind Oborbot into the dash
	var cables := Node3D.new()
	cables.name = "OborbotCables"
	cables.position = Vector3(0.035, 0.012, -0.085)
	group.add_child(cables)
	for i in 2:
		var seg := _cyl(cables, "Wire%d" % i, Vector3(float(i) * 0.016, 0.010, -0.025), 0.005, 0.13, cable_mat)
		seg.rotation = Vector3(0.95, 0.18 * float(i), 0.25)
	for b in 2:
		var wrap := _cyl(cables, "TapeWrap%d" % b, Vector3(0.008, 0.012, -0.015 - float(b) * 0.032), 0.012, 0.014, tape_blue)
		wrap.rotation.x = 0.95

	# 7. Rugged dashboard smartphone cradle running Mikha's MEHA · 546 Android agent
	var phone := Node3D.new()
	phone.name = "MehaPhone"
	phone.position = Vector3(0.165, 0.056, -0.042)
	phone.rotation = Vector3(-0.24, -0.34, 0.0)
	group.add_child(phone)
	_box(phone, "Cradle", Vector3(0, -0.044, -0.006), Vector3(0.032, 0.022, 0.018), dark_steel)
	_box(phone, "Chassis", Vector3.ZERO, Vector3(0.058, 0.102, 0.011), dark_steel)
	var screen_tex := UiArt.load_texture(UiArt.MEHA_PHONE_SCREEN)
	if screen_tex != null:
		var q := QuadMesh.new()
		q.size = Vector2(0.050, 0.088)
		var smat := StandardMaterial3D.new()
		smat.albedo_texture = screen_tex
		smat.roughness = 0.28
		smat.emission_enabled = true
		smat.emission_texture = screen_tex
		smat.emission_energy_multiplier = 0.95
		var scr := MeshInstance3D.new()
		scr.name = "Screen"
		scr.mesh = q
		scr.material_override = smat
		scr.position = Vector3(0.0, 0.0, 0.0062)
		scr.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		phone.add_child(scr)


static func _box(parent: Node3D, node_name: String, pos: Vector3, size: Vector3, mat: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _cyl(parent: Node3D, node_name: String, pos: Vector3, radius: float, height: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 14
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
