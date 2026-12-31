class_name RoadInfrastructure
extends Node3D
## Decoupled metric (1 unit = 1 m) road infrastructure across Neva Bay:
## Russian GOST directional highway signposts, batched reflective winter ice
## crossing poles ("вешки") avoiding thin ice, and 5 visual hub loading bays
## that preserve a 18 m collision-free drive-in zone around every POI.

const UiArt := preload("res://scripts/ui_art.gd")
const SignLabelFit := preload("res://scripts/sign_label_fit.gd")
const PROTECTED_RADIUS_M := 18.0
const ICE_STEP_M := 85.0
const ICE_CORRIDOR_HALF_W := 6.5

var _signpost_count: int = 0
var _ice_marker_count: int = 0
var _loading_bay_count: int = 0

var _steel: StandardMaterial3D
var _concrete: StandardMaterial3D
var _corrugated: StandardMaterial3D
var _wood: StandardMaterial3D
var _blue_sign: StandardMaterial3D
var _green_sign: StandardMaterial3D
var _white_frame: StandardMaterial3D
var _amber_emissive: StandardMaterial3D
var _red_stripe: StandardMaterial3D
var _white_stripe: StandardMaterial3D


func build_all(world: WorldBuilder) -> void:
	if world == null or get_child_count() > 0:
		return
	_init_materials()
	_build_signposts(world)
	_build_gost_signs(world)
	_build_billboards(world)
	_build_ice_markers(world)
	_build_loading_bays(world)
	PropBatch.cull_ranges(self, 360.0, 220.0, 2400.0)


func signpost_count() -> int:
	return _signpost_count


func ice_marker_count() -> int:
	return _ice_marker_count


func loading_bay_count() -> int:
	return _loading_bay_count


func _init_materials() -> void:
	_steel = _mat(Color("3c4c5d"), 0.55)
	_concrete = _mat(Color("7d868e"), 0.88)
	_corrugated = _mat(Color("4c5c6b"), 0.72)
	_wood = _mat(Color("7a5838"), 0.86)
	_blue_sign = _mat(Color("124a8c"), 0.35, Color("103a72"), 0.45)
	_green_sign = _mat(Color("14663a"), 0.35, Color("105430"), 0.48)
	_white_frame = _mat(Color("e6edf2"), 0.4, Color("cbd9e6"), 0.25)
	_amber_emissive = _mat(Color("ffb64c"), 0.3, Color("ffaa3b"), 3.4, true)
	_red_stripe = _mat(Color("dc281e"), 0.4, Color("d82418"), 0.35)
	_white_stripe = _mat(Color("eef4f8"), 0.4, Color("dce8f0"), 0.25)


func _build_signposts(world: WorldBuilder) -> void:
	var group := Node3D.new()
	group.name = "RoadSignposts"
	add_child(group)
	var specs: Array[Dictionary] = [
		{
			"poi": "arfa", "offset": Vector3(-3, 0, -43), "toward": "arfa_azs",
			"green": false, "lines": ["АРФА", "ЛЕСНАЯ ЭСТРАДА"],
		},
		{
			"poi": "chernaya_rechka", "offset": Vector3(48, 0, 5), "toward": "sertolovo",
			"green": false, "lines": ["ЧЁРНАЯ РЕЧКА", "РАДИОПОСТ"],
		},
		{
			"poi": "pesochny", "offset": Vector3(-44, 0, -4), "toward": "pesochny_azs",
			"green": false, "lines": ["ПЕСОЧНЫЙ", "РАДИОМАСТЕРСКАЯ"],
		},
		{
			"poi": "sertolovo", "offset": Vector3(-9, 0, -42), "toward": "chernaya_rechka",
			"green": false, "lines": ["СЕРТОЛОВО", "УЗЕЛ СВЯЗИ"],
		},
		{
			"poi": "sestroretsk_azs", "offset": Vector3(24.0, 0.0, -18.0), "toward": "sestroretsk_garage",
			"green": false, "lines": [
				"← ЗЕЛЕНОГОРСК %d КМ" % _km(world, "sestroretsk_azs", "zelenogorsk"),
				"→ ДАМБА · КПП ЛАХТА %d КМ" % _km(world, "sestroretsk_azs", "kpp_lakhta"),
			],
		},
		{
			"poi": "ice_ramp_sestroretsk", "offset": Vector3(20.0, 0.0, -11.0), "toward": "sestroretsk_garage",
			"green": false, "lines": [
				"↓ СЪЕЗД НА ЛЁД · НЕВСКАЯ ГУБА",
				"ПО ВЕШКАМ · ОСТОРОЖНО ПОЛЫНЬИ",
			],
		},
		{
			"poi": "gorskaya_dam_entry", "offset": Vector3(21.0, 0.0, -10.0), "toward": "sestroretsk_azs",
			"green": true, "lines": [
				"← ДАМБА КЗС · КРОНШТАДТ %d КМ" % _km(world, "gorskaya_dam_entry", "kronstadt"),
				"→ КПП ЛАХТА · ЗСД 6А",
			],
		},
		{
			"poi": "dam_dps_post", "offset": Vector3(19.0, 0.0, 14.0), "toward": "gorskaya_dam_entry",
			"green": false, "lines": [
				"ПОСТ ДПС · РАДАР 60 КМ/Ч",
				"→ КРОНШТАДТ %d КМ" % _km(world, "dam_dps_post", "kronstadt"),
			],
		},
		{
			"poi": "kronstadt", "offset": Vector3(21.0, 0.0, -10.0), "toward": "dam_dps_post",
			"green": false, "lines": [
				"← МЫС РИФ · КРИСТАЛЬНЫЙ",
				"→ ТОННЕЛЬ С-1 · БРОНКА %d КМ" % _km(world, "kronstadt", "bronka"),
			],
		},
		{
			"poi": "tunnel_s1", "offset": Vector3(-19.5, 0.0, -12.0), "toward": "kronstadt",
			"green": false, "lines": [
				"ТОННЕЛЬ С-1 · ГАБАРИТ 5.4 М",
				"ВКЛЮЧИ БЛИЖНИЙ СВЕТ",
			],
		},
		{
			"poi": "bronka", "offset": Vector3(22.0, 0.0, -9.0), "toward": "tunnel_s1",
			"green": false, "lines": [
				"→ ПЕТЕРГОФ %d КМ · СТРЕЛЬНА" % _km(world, "bronka", "peterhof"),
				"↑ БРОНКА · КЛАДБИЩЕ ЖЕЛЕЗА",
			],
		},
		{
			"poi": "peterhof", "offset": Vector3(-18.0, 0.0, -14.0), "toward": "bronka",
			"green": false, "lines": [
				"→ КПП СТРЕЛЬНА · ЗСД 6Б %d КМ" % _km(world, "peterhof", "kpp_strelna"),
				"← БРОНКА · ДАМБА КЗС",
			],
		},
		{
			"poi": "zelenogorsk", "offset": Vector3(19.0, 0.0, 12.0), "toward": "gsk_u_deda",
			"green": false, "lines": [
				"ЗЕЛЕНОГОРСК · БАЗА МАКСИМА",
				"← СЕСТРОРЕЦК %d КМ" % _km(world, "zelenogorsk", "sestroretsk_garage"),
			],
		},
		{
			"poi": "gsk_u_deda", "offset": Vector3(20.0, 0.0, 11.0), "toward": "sestroretsk_garage",
			"green": false, "lines": [
				"ГСК «У ДЕДА» · АВТОРЫНОК",
				"РЕМОНТ · СОВЕТСКАЯ ТЕХНИКА",
			],
		},
		{
			"poi": "kpp_lakhta", "offset": Vector3(-20.0, 0.0, -15.0), "toward": "gorskaya_dam_entry",
			"green": true, "lines": [
				"ШЛЮЗ ЗСД 6А · КПП ЛАХТА",
				"ТОП-1 БЕСПЛАТНО · ТОП-3 500 ₽",
			],
		},
		{
			"poi": "kpp_strelna", "offset": Vector3(-20.0, 0.0, -15.0), "toward": "peterhof",
			"green": true, "lines": [
				"ШЛЮЗ ЗСД 6Б · КПП СТРЕЛЬНА",
				"ТРАНЗИТ НА СЕСТРОРЕЦК",
			],
		},
	]
	for spec in specs:
		var poi_id := String(spec.poi)
		if not world.pois.has(poi_id):
			continue
		var origin := world.poi_position(poi_id) + (spec.offset as Vector3)
		origin = _push_outside_pois(origin, world, PROTECTED_RADIUS_M + 1.5)
		origin = _push_outside_roads(origin, world, 8.5)
		origin.y = world.sample_height(origin.x, origin.z)
		var toward_id := String(spec.toward)
		var look_target := world.poi_position(toward_id) if world.pois.has(toward_id) else origin + Vector3.FORWARD
		_make_signpost(group, "Sign_" + poi_id, origin, look_target, spec.lines as Array, bool(spec.green))
		_signpost_count += 1


func _make_signpost(parent: Node3D, node_name: String, pos: Vector3, look_at_pos: Vector3, lines: Array, is_green: bool) -> void:
	var sign_node := Node3D.new()
	sign_node.name = node_name
	sign_node.position = pos
	var flat_dir := Vector3(look_at_pos.x - pos.x, 0.0, look_at_pos.z - pos.z)
	if flat_dir.length_squared() > 0.01:
		sign_node.basis = Basis.looking_at(-flat_dir.normalized(), Vector3.UP)
	parent.add_child(sign_node)

	var board_w := 4.4
	var board_h := 1.45
	var board_y := 3.35
	for side: float in [-1.0, 1.0]:
		var post := _mesh_box(Vector3(0.11, board_y - board_h * 0.5, 0.11), _steel)
		post.position = Vector3(side * 1.45, (board_y - board_h * 0.5) * 0.5, 0.0)
		sign_node.add_child(post)

	var frame := _mesh_box(Vector3(board_w + 0.16, board_h + 0.16, 0.07), _white_frame)
	frame.position = Vector3(0.0, board_y, 0.0)
	sign_node.add_child(frame)

	var face := _mesh_box(Vector3(board_w, board_h, 0.10), _green_sign if is_green else _blue_sign)
	face.position = Vector3(0.0, board_y, 0.0)
	sign_node.add_child(face)

	var caption := "\n".join(PackedStringArray(lines))
	var backing := Vector2(board_w, board_h)
	var padding := Vector2(0.3, 0.18)
	for side_z: float in [0.07, -0.07]:
		SignLabelFit.mount(sign_node, Vector3(0.0, board_y, side_z), caption, backing, padding, 44, 0.0085, 5, Color("f6fbff"), Color("071524"), side_z < 0.0, false, 260.0)


func _build_gost_signs(world: WorldBuilder) -> void:
	var group := Node3D.new()
	group.name = "GostRoadSigns"
	add_child(group)
	var specs: Array[Dictionary] = [
		{"poi": "sestroretsk_garage", "offset": Vector3(24.0, 0.0, 20.0), "toward": "sestroretsk_azs", "sign": "speed_60"},
		{"poi": "sestroretsk_azs", "offset": Vector3(-22.0, 0.0, 18.0), "toward": "sestroretsk_garage", "sign": "azs"},
		{"poi": "sestroretsk_azs", "offset": Vector3(28.0, 0.0, 22.0), "toward": "kpp_lakhta", "sign": "rovers"},
		{"poi": "ice_ramp_sestroretsk", "offset": Vector3(-18.0, 0.0, 16.0), "toward": "sestroretsk_garage", "sign": "thin_ice"},
		{"poi": "zelenogorsk", "offset": Vector3(22.0, 0.0, 18.0), "toward": "gsk_u_deda", "sign": "slippery"},
		{"poi": "gsk_u_deda", "offset": Vector3(-20.0, 0.0, 18.0), "toward": "sestroretsk_garage", "sign": "speed_60"},
		{"poi": "dam_dps_post", "offset": Vector3(20.0, 0.0, -24.0), "toward": "sestroretsk_azs", "sign": "speed_40"},
		{"poi": "dam_dps_post", "offset": Vector3(-20.0, 0.0, 24.0), "toward": "kronstadt", "sign": "kpp"},
		{"poi": "kronstadt", "offset": Vector3(24.0, 0.0, -18.0), "toward": "dam_dps_post", "sign": "slippery"},
		{"poi": "bronka", "offset": Vector3(22.0, 0.0, -20.0), "toward": "kronstadt", "sign": "no_gps"},
		{"poi": "peterhof", "offset": Vector3(-22.0, 0.0, -18.0), "toward": "bronka", "sign": "rovers"},
		{"poi": "kpp_lakhta", "offset": Vector3(-22.0, 0.0, 18.0), "toward": "sestroretsk_azs", "sign": "kpp"},
		{"poi": "kpp_strelna", "offset": Vector3(22.0, 0.0, 16.0), "toward": "peterhof", "sign": "kpp"},
	]
	for idx in specs.size():
		var spec: Dictionary = specs[idx]
		var poi_id := String(spec.poi)
		if not world.pois.has(poi_id):
			continue
		var tex := UiArt.sign_texture(String(spec.sign))
		if tex == null:
			continue
		var origin := world.poi_position(poi_id) + (spec.offset as Vector3)
		origin = _push_outside_pois(origin, world, PROTECTED_RADIUS_M + 1.5)
		origin = _push_outside_roads(origin, world, 7.5)
		origin.y = world.sample_height(origin.x, origin.z)
		var toward_id := String(spec.toward)
		var look_target := world.poi_position(toward_id) if world.pois.has(toward_id) else origin + Vector3.FORWARD
		_make_gost_sign(group, "Gost_%02d_%s" % [idx, String(spec.sign)], origin, look_target, tex)


func _make_gost_sign(parent: Node3D, node_name: String, pos: Vector3, look_at_pos: Vector3, tex: Texture2D) -> void:
	var holder := Node3D.new()
	holder.name = node_name
	holder.position = pos
	var flat_dir := Vector3(look_at_pos.x - pos.x, 0.0, look_at_pos.z - pos.z)
	if flat_dir.length_squared() > 0.01:
		holder.basis = Basis.looking_at(-flat_dir.normalized(), Vector3.UP)
	parent.add_child(holder)

	var pole := _mesh_box(Vector3(0.08, 3.1, 0.08), _steel)
	pole.position = Vector3(0.0, 1.55, 0.0)
	pole.visibility_range_end = 220.0
	holder.add_child(pole)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.42
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.48

	var quad := QuadMesh.new()
	quad.size = Vector2(0.98, 0.98)
	for side_z: float in [0.055, -0.055]:
		var face := MeshInstance3D.new()
		face.mesh = quad
		face.material_override = mat
		face.position = Vector3(0.0, 2.75, side_z)
		if side_z < 0.0:
			face.rotation.y = PI
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.visibility_range_end = 220.0
		holder.add_child(face)


func _build_billboards(world: WorldBuilder) -> void:
	var group := Node3D.new()
	group.name = "RoadsideBillboards"
	add_child(group)
	var specs: Array[Dictionary] = [
		{"poi": "sestroretsk_azs", "offset": Vector3(16, 0, 28), "poster": "petroelektrosbyt"},
		{"poi": "kpp_lakhta", "offset": Vector3(-32.0, 0.0, -24.0), "poster": "megalopolis"},
		{"poi": "sestroretsk_garage", "offset": Vector3(-16, 0, 28), "poster": "elochny_dvorik"},
		{"poi": "kronstadt", "offset": Vector3(32.0, 0.0, 26.0), "poster": "subnet_122"},
		{"poi": "dam_dps_post", "offset": Vector3(-30.0, 0.0, -26.0), "poster": "safety_ice"},
		{"poi": "kpp_strelna", "offset": Vector3(-31, 0, -8), "poster": "kaspersky_2033"},
		{"poi": "gsk_u_deda", "offset": Vector3(-23, 0, -23), "poster": "harnes_s"},
		{"poi": "zelenogorsk", "offset": Vector3(44, 0, 0), "poster": "meha_546"},
		{"poi": "peterhof", "offset": Vector3(-32, 0, 0), "poster": "design_s"},
		{"poi": "bronka", "offset": Vector3(0, 0, 32), "poster": "bitrix_mcp"},
	]
	for spec in specs:
		var poi_id := String(spec.poi)
		if not world.pois.has(poi_id):
			continue
		var tex := UiArt.poster_texture(String(spec.poster))
		if tex == null:
			continue
		var origin := world.poi_position(poi_id) + (spec.offset as Vector3)
		origin = _push_outside_pois(origin, world, PROTECTED_RADIUS_M + 5.0)
		origin = _push_outside_roads(origin, world, 13.0)
		origin.y = world.sample_height(origin.x, origin.z)
		_make_billboard(group, "Billboard_" + String(spec.poster), origin, world.nearest_road_point(origin), tex)


func _make_billboard(parent: Node3D, node_name: String, pos: Vector3, look_at_pos: Vector3, tex: Texture2D) -> void:
	var stand := Node3D.new()
	stand.name = node_name
	stand.position = pos
	var flat_dir := Vector3(look_at_pos.x - pos.x, 0.0, look_at_pos.z - pos.z)
	if flat_dir.length_squared() > 0.01:
		stand.basis = Basis.looking_at(-flat_dir.normalized(), Vector3.UP)
	parent.add_child(stand)

	var board_w := 3.0
	var board_h := 4.0
	var center_y := 3.8
	for side: float in [-1.0, 1.0]:
		var leg := _mesh_box(Vector3(0.18, 3.8, 0.18), _steel)
		leg.position = Vector3(side * 1.15, 1.9, 0.0)
		leg.visibility_range_end = 280.0
		stand.add_child(leg)

	var backing := _mesh_box(Vector3(board_w + 0.24, board_h + 0.24, 0.16), _steel)
	backing.position = Vector3(0.0, center_y, 0.0)
	backing.visibility_range_end = 280.0
	stand.add_child(backing)

	# Overhead amber floodlamp bar on both faces (pure emissive, zero GPU shadow cost)
	for side_z: float in [0.42, -0.42]:
		var hood := _mesh_box(Vector3(board_w * 0.72, 0.12, 0.24), _amber_emissive)
		hood.position = Vector3(0.0, center_y + board_h * 0.5 + 0.28, side_z)
		hood.visibility_range_end = 280.0
		stand.add_child(hood)

	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.68
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.52

	var quad := QuadMesh.new()
	quad.size = Vector2(board_w, board_h)
	for side_z: float in [0.095, -0.095]:
		var face := MeshInstance3D.new()
		face.mesh = quad
		face.material_override = mat
		face.position = Vector3(0.0, center_y, side_z)
		if side_z < 0.0:
			face.rotation.y = PI
		face.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		face.visibility_range_end = 280.0
		stand.add_child(face)


func _build_ice_markers(world: WorldBuilder) -> void:
	var group := Node3D.new()
	group.name = "IceCrossingMarkers"
	add_child(group)

	var corridors: Array = []
	if world.pois.has("ice_ramp_sestroretsk") and world.pois.has("dam_dps_post"):
		var start := _find_ice_entry(world, world.poi_position("ice_ramp_sestroretsk"), world.poi_position("dam_dps_post"))
		var dam := world.poi_position("dam_dps_post")
		var mid := start.lerp(dam, 0.5) + Vector3(-160.0, 0.0, 40.0)
		corridors.append([start, mid, dam])
	if world.pois.has("dam_dps_post") and world.pois.has("crystal_island"):
		var dam := world.poi_position("dam_dps_post")
		var rif := world.poi_position("crystal_island")
		var bend := dam.lerp(rif, 0.52) + Vector3(-120.0, 0.0, -240.0)
		corridors.append([dam, bend, rif])

	var chunk_white: Dictionary = {}
	var chunk_red: Dictionary = {}
	var chunk_cap: Dictionary = {}

	for pts: Array in corridors:
		var curve := Curve3D.new()
		curve.bake_interval = 12.0
		for p: Vector3 in pts:
			curve.add_point(Vector3(p.x, 0.0, p.z))
		var total_len := curve.get_baked_length()
		var s := 36.0
		while s < total_len - 45.0:
			var center := curve.sample_baked(s)
			var ahead := curve.sample_baked(minf(total_len, s + 10.0))
			var dir := (ahead - center)
			dir.y = 0.0
			if dir.length_squared() < 0.01:
				s += ICE_STEP_M
				continue
			dir = dir.normalized()
			var right := dir.cross(Vector3.UP).normalized()
			# Nudge corridor center away from thin-ice pockets so players can trust the poles.
			center = _avoid_thin_ice(center, right, world)
			if world.sample_height(center.x, center.z) <= 0.25:
				for side: float in [-1.0, 1.0]:
					var pole_pos := center + right * (side * ICE_CORRIDOR_HALF_W)
					var py := world.sample_height(pole_pos.x, pole_pos.z)
					if py > 0.35 or _near_thin_ice(pole_pos, world, 20.0):
						continue
					pole_pos.y = py
					var ckey := Vector2i(floori(pole_pos.x / 250.0), floori(pole_pos.z / 250.0))
					if not chunk_white.has(ckey):
						chunk_white[ckey] = [] as Array[Transform3D]
						chunk_red[ckey] = [] as Array[Transform3D]
						chunk_cap[ckey] = [] as Array[Transform3D]
					(chunk_white[ckey] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY, pole_pos + Vector3(0.0, 0.55, 0.0)))
					(chunk_red[ckey] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY, pole_pos + Vector3(0.0, 1.55, 0.0)))
					(chunk_cap[ckey] as Array[Transform3D]).append(Transform3D(Basis.IDENTITY, pole_pos + Vector3(0.0, 2.22, 0.0)))
					_ice_marker_count += 1
			s += ICE_STEP_M

	if _ice_marker_count == 0:
		return
	var lower_cyl := CylinderMesh.new()
	lower_cyl.top_radius = 0.06
	lower_cyl.bottom_radius = 0.07
	lower_cyl.height = 1.1
	lower_cyl.radial_segments = 6
	lower_cyl.material = _white_stripe

	var upper_cyl := CylinderMesh.new()
	upper_cyl.top_radius = 0.055
	upper_cyl.bottom_radius = 0.06
	upper_cyl.height = 1.05
	upper_cyl.radial_segments = 6
	upper_cyl.material = _red_stripe

	var cap_box := BoxMesh.new()
	cap_box.size = Vector3(0.16, 0.22, 0.16)
	cap_box.material = _amber_emissive

	# Spatially chunked MultiMeshes (250 m cells) prevent 4.5 km bounds from culling nearby poles.
	for ckey: Vector2i in chunk_white.keys():
		var suffix := "_%d_%d" % [ckey.x, ckey.y]
		_add_multimesh(group, "IcePolesWhite" + suffix, lower_cyl, chunk_white[ckey] as Array[Transform3D], 380.0)
		_add_multimesh(group, "IcePolesRed" + suffix, upper_cyl, chunk_red[ckey] as Array[Transform3D], 380.0)
		_add_multimesh(group, "IcePoleReflectors" + suffix, cap_box, chunk_cap[ckey] as Array[Transform3D], 420.0)


func _build_loading_bays(world: WorldBuilder) -> void:
	var group := Node3D.new()
	group.name = "HubLoadingBays"
	add_child(group)
	var hubs: Array[Dictionary] = [
		{"id": "zelenogorsk", "label": "ЗЕЛЕНОГОРСК · БАЗА МАКСИМА", "shed_offset": Vector3(0.0, 0.0, -24.0), "emblem": "karpyza", "posters": ["meha_546", "safety_ice"]},
		{"id": "gsk_u_deda", "label": "ГСК «У ДЕДА» · ПОГРУЗКА", "shed_offset": Vector3(23.0, 0.0, -10.0), "emblem": "player", "posters": ["elochny_dvorik", "harnes_s"]},
		{"id": "kronstadt", "label": WorldBuilder.KRONSTADT_GARAGE_NAME.to_upper(), "shed_offset": Vector3(-23.0, 0.0, -10.0), "emblem": "galina", "posters": ["subnet_122", "kaspersky_2033"]},
		{"id": "peterhof", "label": "ПЕТЕРГОФ · БАР И РОВЕРЫ", "shed_offset": Vector3(0.0, 0.0, 24.0), "emblem": "sharynin", "posters": ["design_s", "megalopolis"]},
		{"id": "bronka", "label": "БРОНКА · СКЛАД ЖЕЛЕЗА", "shed_offset": Vector3(-24.0, 0.0, 8.0), "emblem": "konkin", "posters": ["bitrix_mcp", "safety_ice"]},
	]
	for hub in hubs:
		var id := String(hub.id)
		if not world.pois.has(id):
			continue
		var center := world.poi_position(id)
		center.y = world.sample_height(center.x, center.z)
		var bay := Node3D.new()
		bay.name = "LoadingBay_" + id
		bay.position = center
		group.add_child(bay)

		# Terrain-conformed amber loading perimeter strips around the drive-in zone (purely visual, zero colliders).
		var half_w := 8.0
		var half_l := 6.0
		for sx: float in [-1.0, 1.0]:
			var sy := maxf(world.sample_height(center.x + sx * half_w, center.z - half_l), world.sample_height(center.x + sx * half_w, center.z + half_l)) - center.y + 0.14
			var strip_x := _mesh_box(Vector3(0.28, 0.06, half_l * 2.0), _amber_emissive)
			strip_x.position = Vector3(sx * half_w, sy, 0.0)
			strip_x.visibility_range_end = 260.0
			bay.add_child(strip_x)
		for sz: float in [-1.0, 1.0]:
			var sy := maxf(world.sample_height(center.x - half_w, center.z + sz * half_l), world.sample_height(center.x + half_w, center.z + sz * half_l)) - center.y + 0.14
			var strip_z := _mesh_box(Vector3(half_w * 2.0, 0.06, 0.28), _amber_emissive)
			strip_z.position = Vector3(0.0, sy, sz * half_l)
			strip_z.visibility_range_end = 260.0
			bay.add_child(strip_z)

		# Metric industrial shed + pallet stacks + floodlight mast strictly OUTSIDE 18 m POI radius AND clear of road centerlines!
		var shed_world := _push_outside_pois(center + (hub.shed_offset as Vector3), world, PROTECTED_RADIUS_M + 4.0)
		shed_world = _push_outside_roads(shed_world, world, 15.0)
		shed_world = _push_outside_pois(shed_world, world, PROTECTED_RADIUS_M + 3.0)
		shed_world.y = world.sample_height(shed_world.x, shed_world.z)
		var shed := Node3D.new()
		shed.name = "Shed"
		shed.position = shed_world - center
		var face_dir := Vector3(center.x - shed_world.x, 0.0, center.z - shed_world.z)
		if face_dir.length_squared() > 0.01:
			shed.basis = Basis.looking_at(-face_dir.normalized(), Vector3.UP)
		bay.add_child(shed)

		# Corrugated canopy shed (14 x 5.5 x 4.6 m, open front facing the loading bay).
		var back_wall := _solid_box(shed, Vector3(0.0, 2.2, -2.65), Vector3(14.0, 4.4, 0.25), _corrugated)
		back_wall.name = "BackWall"
		for side: float in [-1.0, 1.0]:
			_solid_box(shed, Vector3(side * 6.9, 2.2, 0.0), Vector3(0.25, 4.4, 5.5), _corrugated)
		var roof := _mesh_box(Vector3(14.6, 0.32, 6.2), _steel)
		roof.position = Vector3(0.0, 4.55, 0.0)
		shed.add_child(roof)

		# Timber cargo pallet stacks inside the shed.
		for px: float in [-4.2, -1.5, 2.0, 4.5]:
			var stack := _mesh_box(Vector3(1.4, 1.35, 1.2), _wood)
			stack.position = Vector3(px, 0.68, -1.35)
			shed.add_child(stack)

		# Diegetic Neo-USSR 2033 posters & TK company emblem mounted on the inner back wall.
		var hub_posters: Array = hub.get("posters", [])
		if hub_posters.size() >= 2:
			_mount_decal(shed, "PosterLeft", Vector3(-4.2, 2.55, -2.49), Vector2(1.9, 2.53), UiArt.poster_texture(String(hub_posters[0])), false)
			_mount_decal(shed, "PosterRight", Vector3(4.2, 2.55, -2.49), Vector2(1.9, 2.53), UiArt.poster_texture(String(hub_posters[1])), false)
		_mount_decal(shed, "HubEmblem", Vector3(0.0, 2.68, -2.49), Vector2(1.65, 1.65), UiArt.emblem_texture(String(hub.get("emblem", ""))), true)

		# Fascia signboard above the shed opening.
		var fascia := _mesh_box(Vector3(11.0, 1.05, 0.16), _blue_sign)
		fascia.position = Vector3(0.0, 4.55, 3.12)
		shed.add_child(fascia)
		SignLabelFit.mount(shed, Vector3(0.0, 4.55, 3.24), String(hub.label), Vector2(11.0, 1.05), Vector2(0.35, 0.16), 54, 0.0095, 5, Color("fff2cc"), Color("0a1420"), false, false, 300.0)

		# Single 8.5 m floodlight mast with lean warm OmniLight3D (no shadow).
		var mast := _mesh_box(Vector3(0.22, 8.5, 0.22), _steel)
		mast.position = Vector3(7.6, 4.25, 2.6)
		shed.add_child(mast)
		var lamp := _mesh_box(Vector3(0.85, 0.26, 0.45), _amber_emissive)
		lamp.position = Vector3(7.2, 8.45, 2.8)
		shed.add_child(lamp)
		var light := OmniLight3D.new()
		light.position = Vector3(6.6, 7.8, 4.2)
		light.light_color = Color("ffc878")
		light.omni_range = 24.0
		light.light_energy = 3.2
		light.shadow_enabled = false
		shed.add_child(light)

		_loading_bay_count += 1


func _mount_decal(parent: Node3D, node_name: String, pos: Vector3, size_xy: Vector2, tex: Texture2D, transparent: bool) -> void:
	if tex == null:
		return
	var quad := QuadMesh.new()
	quad.size = size_xy
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.35
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = quad
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 240.0
	parent.add_child(mi)


func _find_ice_entry(world: WorldBuilder, start: Vector3, toward: Vector3) -> Vector3:
	var dir := Vector3(toward.x - start.x, 0.0, toward.z - start.z).normalized()
	for i in 18:
		var probe := start + dir * float(i * 25.0)
		if world.sample_height(probe.x, probe.z) <= 0.2:
			return probe
	return start


func _avoid_thin_ice(point: Vector3, right: Vector3, world: WorldBuilder) -> Vector3:
	var out := point
	for c: Vector3 in world.thin_ice_centers:
		var delta := Vector2(out.x - c.x, out.z - c.z)
		if delta.length() < 34.0:
			var side := 1.0 if delta.dot(Vector2(right.x, right.z)) >= 0.0 else -1.0
			out += right * (side * (36.0 - delta.length()))
	return out


func _near_thin_ice(point: Vector3, world: WorldBuilder, margin: float) -> bool:
	for c: Vector3 in world.thin_ice_centers:
		if Vector2(point.x - c.x, point.z - c.z).length() < margin:
			return true
	return false


func _push_outside_pois(point: Vector3, world: WorldBuilder, min_dist: float) -> Vector3:
	var out := point
	for pid in world.pois.keys():
		var p := world.poi_position(String(pid))
		var delta := Vector2(out.x - p.x, out.z - p.z)
		var d := delta.length()
		if d < min_dist:
			var push := delta.normalized() if d > 0.05 else Vector2(1.0, 0.0)
			out.x = p.x + push.x * min_dist
			out.z = p.z + push.y * min_dist
	return out


func _push_outside_roads(point: Vector3, world: WorldBuilder, clearance: float) -> Vector3:
	var out := point
	for _iter in 3:
		var pt2 := Vector2(out.x, out.z)
		var best_d := clearance
		var best_closest := pt2
		var hit := false
		for road: Dictionary in world.get_map_roads():
			var pts: Array = road.get("pts", [])
			if pts.size() < 2:
				continue
			for i in pts.size() - 1:
				var a := Vector2(float(pts[i][0]), float(pts[i][2]))
				var b := Vector2(float(pts[i + 1][0]), float(pts[i + 1][2]))
				if absf(a.x - pt2.x) > 120.0 and absf(b.x - pt2.x) > 120.0:
					continue
				if absf(a.y - pt2.y) > 120.0 and absf(b.y - pt2.y) > 120.0:
					continue
				var c := Geometry2D.get_closest_point_to_segment(pt2, a, b)
				var d := pt2.distance_to(c)
				if d < best_d:
					best_d = d
					best_closest = c
					hit = true
		if not hit:
			break
		var away := pt2 - best_closest
		var push := away.normalized() if away.length_squared() > 0.01 else Vector2(1.0, 0.0)
		out.x = best_closest.x + push.x * (clearance + 1.0)
		out.z = best_closest.y + push.y * (clearance + 1.0)
	return out


func _km(world: WorldBuilder, a_id: String, b_id: String) -> int:
	if not world.pois.has(a_id) or not world.pois.has(b_id):
		return 1
	var a := world.poi_position(a_id)
	var b := world.poi_position(b_id)
	return maxi(1, roundi(Vector2(a.x - b.x, a.z - b.z).length() / 1000.0))


func _solid_box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = WorldBuilder.WORLD_LAYER
	body.collision_mask = WorldBuilder.WORLD_LAYER
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	var mi := _mesh_box(size, mat)
	body.add_child(mi)
	parent.add_child(body)
	return body


func _mesh_box(size: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	mi.mesh = box
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _add_multimesh(parent: Node3D, node_name: String, mesh: Mesh, transforms: Array[Transform3D], vis_end: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in transforms.size():
		mm.set_instance_transform(i, transforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = vis_end
	parent.add_child(mmi)


static func _mat(albedo: Color, rough: float, emit := Color.BLACK, energy := 0.0, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	if energy > 0.0:
		m.emission_enabled = true
		m.emission = emit
		m.emission_energy_multiplier = energy
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m
