class_name LandmarkBuilder
extends Node3D
## Metric scenery in WorldBuilder's coordinate space. Local +Z runs along a road,
## +X crosses it. Deck origins are on the running surface, not the slab centre.

const TUNNEL_LENGTH := preload("res://scripts/passage.gd").HALF * 2.0
const TUNNEL_WIDTH := 12.0
const PORTAL_LENGTH := 37.0
const CORE := TUNNEL_LENGTH - PORTAL_LENGTH * 2
const TUNNEL_HEIGHT := 5.5
const PIER_INTERVAL := 120.0
const SIDES := [-1.0, 1.0]

var _concrete := _material(Color("838b94"))
var _snow := _material(Color("e5eef5"))
var _steel := _material(Color("394c60"))
var _dark := _material(Color("19232b"))
var _asphalt := _material(Color("394047"))
var _rust := _material(Color("a34c30"))
var _amber := _material(Color("ffae46"), 3.2)
var _cyan := _material(Color("52dfff"), 3.0)
var _red := _material(Color("ff2816"), 4.0)
var _lighthouse: Node3D
var _deck_y := 0.0
var _north_ramp := Vector3.ZERO
var _gates: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _locks: Array[CollisionShape3D] = []
var _signals: Array[MeshInstance3D] = []
var _green := _material(Color("45ff82"), 4.0)
var _open := false
var _world: WorldBuilder
var _tunnel_node: Node3D = null

func get_tunnel_center() -> Vector3:
	return _tunnel_node.global_position if _tunnel_node != null else Vector3.ZERO

func is_inside_tunnel(pos: Vector3) -> bool:
	if _tunnel_node == null:
		return false
	var local := _tunnel_node.to_local(pos)
	return absf(local.x) <= TUNNEL_WIDTH * 0.55 and absf(local.z) <= TUNNEL_LENGTH * 0.52 and local.y >= -1.5 and local.y <= TUNNEL_HEIGHT + 1.5


func get_zsd_viaduct_deck_y() -> float:
	return _deck_y


func get_zsd_gate_positions() -> Array[Vector3]:
	var positions: Array[Vector3] = []
	for gate in _gates:
		positions.append(gate.global_position if gate.is_inside_tree() else gate.position)
	return positions


func get_zsd_north_ramp_point() -> Vector3:
	return to_global(_north_ramp) if is_inside_tree() else _north_ramp


func set_zsd_gates_open(open: bool) -> void:
	_open = open
	if _world:
		_world.set_zsd_barriers(open)
	for shape in _locks:
		shape.disabled = open
	for arm in _arms:
		arm.rotation.z = deg_to_rad(82.0) if open else 0.0
	for lamp in _signals:
		lamp.material_override = _green if open else _red


func build_all(world: WorldBuilder) -> void:
	if get_child_count() > 0:
		return
	_world = world
	_build_tunnel(world)
	_build_dam(world)
	_build_bronka(world)
	_build_finale(world)
	_build_viaduct(world)
	PropBatch.cull_ranges(self, 400.0, 260.0, 4500.0)


func built_landmark_names() -> PackedStringArray:
	var names := PackedStringArray()
	for child in get_children():
		names.append(child.name)
	return names


func get_tunnel_clearance_m() -> float:
	return TUNNEL_HEIGHT


func get_lighthouse_node() -> Node3D:
	return _lighthouse


func _process(delta: float) -> void:
	if _lighthouse != null:
		_lighthouse.rotate_y(delta * TAU / 15.0)


# S-1 is marked on level ice, east of the mapped dam. Leave the marker and
# its turning circle in front of the north portal, on the line to Bronka.
func _build_tunnel(world: WorldBuilder) -> void:
	var tunnel := _group(self, "TunnelS1")
	_tunnel_node = tunnel
	tunnel.transform = world.passage.frame
	tunnel.position.y = world.passage.FLOOR + 0.06
	_box(tunnel, Vector3(0, -0.2, 0), Vector3(TUNNEL_WIDTH, 0.4, TUNNEL_LENGTH), _asphalt, true).name = "Deck"
	_box(tunnel, Vector3(0, TUNNEL_HEIGHT + 0.4, 0), Vector3(TUNNEL_WIDTH + 2.4, 0.8, CORE), _concrete, true).name = "Roof"
	_box(tunnel, Vector3(0, TUNNEL_HEIGHT + 0.87, 0), Vector3(TUNNEL_WIDTH + 2.4, 0.14, CORE), _snow)
	var tile := Surfaces.cladding("concrete", Color("dae1dc"))
	var stripe := _material(Color("ae3e24"))
	for side: float in SIDES:
		var x := side * TUNNEL_WIDTH * 0.5
		_box(tunnel, Vector3(x + side * 0.6, TUNNEL_HEIGHT * 0.5, 0), Vector3(1.2, TUNNEL_HEIGHT, CORE), tile, true)
		_box(tunnel, Vector3(x, 1.3, 0), Vector3(0.04, 0.22, CORE), stripe)
		_box(tunnel, Vector3(x, 0.34, 0), Vector3(0.3, 0.68, CORE), _steel)
		for height: float in [4.1, 4.4]:
			_box(tunnel, Vector3(x, height, 0), Vector3(0.12, 0.09, CORE), _rust)
		for z in range(-48, 49, 8):
			_box(tunnel, Vector3(x - side * 0.16, 0.46, z), Vector3(0.04, 0.13, 0.42), _amber)
			_box(tunnel, Vector3(x - side * 3.2, TUNNEL_HEIGHT - 0.08, z), Vector3(0.38, 0.13, 2.5), _amber)
		_box(tunnel, Vector3(x - side * 0.46, 0.008, 0), Vector3(0.14, 0.012, CORE), _snow)
		var portal := _group(tunnel, "Exit" if side > 0 else "Entrance", Vector3(0, 0, side * TUNNEL_LENGTH * 0.5))
		portal.rotation.y = PI if side < 0 else 0.0
		_build_portal(world, portal)
		_cut(world, portal)
	for z in range(-45, 46, 10):
		_box(tunnel, Vector3(0, 0.008, z), Vector3(0.15, 0.012, 4), _snow)
	for z in range(-80, 81, 20):
		if absf(z) < CORE / 2:
			_box(tunnel, Vector3(0, TUNNEL_HEIGHT - 0.015, z), Vector3(4.8, 0.02, 0.34), _amber)
		_omni(tunnel, Vector3(0, 5.2, z), Color("ffaf55"), 24.0, 3.2)


func _cut(world: WorldBuilder, portal: Node3D) -> void:
	var reach: float = world.passage.CUT - world.passage.HALF
	var top := 1.75 - portal.global_position.y
	var panels := Surfaces.cladding("concrete", Color("a6b1b8"))
	for side: float in SIDES:
		var x := side * world.passage.WIDTH
		_box(portal, Vector3(x, top / 2 - 0.4, reach / 2), Vector3(1.0, top + 0.8, reach), panels, true)
		_box(portal, Vector3(x, top + 0.05, reach / 2), Vector3(1.08, 0.1, reach), _snow)
		for z in range(10, int(reach), 12):
			_box(portal, Vector3(x - side * 0.51, top / 2, z), Vector3(0.04, top, 0.1), _steel)
			var at := portal.to_global(Vector3(x - side, 0, z))
			var h := world.sample_height(at.x, at.z) - portal.global_position.y
			_box(portal, Vector3(x - side * 0.54, h + 1.1, z), Vector3(0.1, 0.26, 0.65), _amber)
		for z in range(0, 160, 40):
			_box(portal, Vector3(x, top + 1.6, z), Vector3(0.14, 3.2, 0.14), _steel)
			_box(portal, Vector3(x - side * 1.3, top + 3.2, z), Vector3(2.7, 0.12, 0.16), _steel)
			_box(portal, Vector3(x - side * 2.4, top + 3.1, z), Vector3(0.9, 0.1, 0.45), _amber)
			if side < 0:
				_omni(portal, Vector3(x - side * 2.4, top + 2.8, z), Color("ffca85"), 27, 4)


func _build_portal(world: WorldBuilder, portal: Node3D) -> void:
	_span(portal, Vector3.ZERO, Vector3(0, -0.08, 9), TUNNEL_WIDTH, 0.32)
	var gate := _group(portal, "tunnel_portal", Vector3.FORWARD * PORTAL_LENGTH / 2)
	TransportModel.pair(gate, "tunnel_portal", 0)
	for visual: Node3D in gate.get_children():
		visual.scale.y = 1.022
		visual.position.y = -0.12
	for side: float in SIDES:
		world._place_collider_box(gate, Vector3(side * 7.2, 2.75, 0), Vector3(2.4, 5.5, PORTAL_LENGTH))
	world._place_collider_box(gate, Vector3(0, 6.5, -5.2), Vector3(17, 2, 26.6))


# Sample a contiguous 104 m window along a cleaned dam polyline using cumulative arc length
# (segments are <= 40 m after topological cleanup), rejecting placement if no valid frame exists.
func _sample_polyline_at(pts: Array, cum: PackedFloat32Array, s: float) -> Vector3:
	if pts.is_empty():
		return Vector3.ZERO
	if s <= 0.0:
		return _xz(pts[0])
	var last := cum.size() - 1
	if s >= cum[last]:
		return _xz(pts[last])
	for i in range(1, cum.size()):
		if cum[i] >= s:
			var span := maxf(0.001, cum[i] - cum[i - 1])
			var t := clampf((s - cum[i - 1]) / span, 0.0, 1.0)
			return _xz(pts[i - 1]).lerp(_xz(pts[i]), t)
	return _xz(pts[last])


func _dam_frame(world: WorldBuilder, id: String) -> Dictionary:
	var poi := world.poi_position(id)
	var best := INF
	var found := false
	var frame := Transform3D.IDENTITY
	for road: Dictionary in world.get_map_roads():
		if road.kind != "dam":
			continue
		var pts: Array = road.pts
		if pts.size() < 2:
			continue
		var cum := PackedFloat32Array()
		cum.resize(pts.size())
		cum[0] = 0.0
		for i in range(1, pts.size()):
			cum[i] = cum[i - 1] + _xz(pts[i - 1]).distance_to(_xz(pts[i]))
		var total := cum[cum.size() - 1]
		if total < 104.0:
			continue
		for i in range(1, pts.size()):
			var a := _xz(pts[i - 1])
			var b := _xz(pts[i])
			var seg_len := a.distance_to(b)
			if seg_len < 0.1:
				continue
			var dir := (b - a) / seg_len
			var local_s := clampf((poi - a).dot(dir), 0.0, seg_len)
			var s_mid := clampf(cum[i - 1] + local_s, 52.0, total - 52.0)
			var p := _sample_polyline_at(pts, cum, s_mid)
			var dist := p.distance_squared_to(poi)
			if dist < best:
				var p_prev := _sample_polyline_at(pts, cum, s_mid - 30.0)
				var p_next := _sample_polyline_at(pts, cum, s_mid + 30.0)
				var axis := p_prev.direction_to(p_next)
				if axis.length_squared() < 0.01:
					continue
				best = dist
				found = true
				frame = Transform3D(Basis.looking_at(-axis), p)
	if not found:
		return {"valid": false, "transform": Transform3D.IDENTITY}
	frame.origin.y = world.sample_height(frame.origin.x, frame.origin.z)
	return {"valid": true, "transform": frame}


func _build_dam(world: WorldBuilder) -> void:
	var dam := _group(self, "DamSluiceGantry")
	for id: String in ["dam_dps_post", "gorskaya_dam_entry"]:
		var res := _dam_frame(world, id)
		if not bool(res.valid):
			continue
		var road := _group(dam, id)
		road.transform = res.transform
		for side: float in SIDES:
			for i in 10:
				var pos := Vector3(side * 7.2, 0, i * 6 - 27)
				var p := road.transform * pos
				pos.y = world.sample_height(p.x, p.z) - road.position.y
				_box(road, pos + Vector3.UP * 0.32, Vector3(0.28, 0.94, 5.98), _concrete)
				_box(road, pos + Vector3.UP * 0.16, Vector3(0.4, 0.38, 5.96), _steel)
				var rail := BoxShape3D.new()
				rail.size = Vector3(0.4, 0.94, 5.98)
				_collider(road, rail, pos + Vector3.UP * 0.32)
				_box(road, pos + Vector3.UP * 0.81, Vector3(0.32, 0.12, 5.98), _snow)
				_box(road, pos + Vector3.UP * 0.94, Vector3(0.13, 0.16, 0.1), _amber)
		if id == "dam_dps_post":
			_build_sluice(world, road)


func _build_sluice(world: WorldBuilder, road: Node3D) -> void:
	var ice := _material(Color("83a6bb"))
	# Measure the 6.4 m opening from the high edge of the cambered ribbon.
	var truss := _group(road, "Truss")
	for x: float in SIDES:
		for z: float in SIDES:
			var p := road.transform * Vector3(x * 7, 0, z * 1.71)
			truss.position.y = maxf(truss.position.y, world.sample_height(p.x, p.z) + 0.07 - road.position.y)
	for side: float in SIDES:
		var x := side * 8.75
		_box(road, Vector3(x, 7, 0), Vector3(3, 14, 6), _concrete, true)
		_box(road, Vector3(x, 13.6, 0), Vector3(3.6, 0.8, 6.4), _steel)
		_box(road, Vector3(x, 14.06, 0), Vector3(3.6, 0.12, 6.4), _snow)
		_mesh(road, _sphere(0.3, _red), Vector3(x, 14.38, 0))
		_omni(road, Vector3(x, 14.6, 0), Color("ff3020"), 9, 2.4)
		var z := side * 1.5
		for y: float in [6.6, 9.0]:
			_box(truss, Vector3(0, y, z), Vector3(14.5, 0.4, 0.42), _steel, true)
		for i in 6:
			var a := Vector3(-7.25 + 14.5 * i / 6, 6.6 if i % 2 == 0 else 9.0, z)
			var b := Vector3(a.x + 14.5 / 6, 15.6 - a.y, z)
			_beam(truss, a, b, 0.24, _steel)
	# The inner bay lies south (+Z in world coordinates).
	var bay := signf(road.basis.x.z)
	for i in 2:
		var x := bay * (17.25 + 14 * i)
		_box(road, Vector3(x, 3.5, 0), Vector3(14, 7, 1.2), ice, true)
		for j in 5:
			_box(road, Vector3(x, j * 1.3 + 0.65, 0), Vector3(14, 0.22, 1.6), _steel)
		_box(road, Vector3(x + bay * 6, 5, 0), Vector3(2, 10, 4), _concrete, true)
		_box(road, Vector3(x, 7, 0), Vector3(14, 0.18, 1.4), _snow)


# The southeastern sector between the dam, service road and forest track
# leaves both through routes and the depot's western storefront accessible.
func _build_bronka(world: WorldBuilder) -> void:
	var yard := _group(self, "BronkaGraveyard", world.poi_position("bronka"))
	for i in 6:
		var angle := (i + 0.5) * PI / 12
		var radius := 46.0 if i == 2 or i == 3 else 24.0
		var rack := _at_ground(world, yard, "ServerRelic", Vector3(sin(angle), 0, cos(angle)) * radius)
		rack.rotation = Vector3(0.08 * (i % 3), angle, 0.18 * cos(i * 2.0))
		_box(rack, Vector3(0, 0.74, 0), Vector3(0.85, 2.1, 1.0), _steel, true)
		for j in 6:
			_box(rack, Vector3(0, 0.61 + j * 0.2, -0.52), Vector3(0.72, 0.15, 0.09), _dark)
		_box(rack, Vector3(0, 1.84, 0), Vector3(0.96, 0.14, 1.08), _snow)
		_mesh(rack, _sphere(1.0, _snow), Vector3.ZERO).scale = Vector3(2.4, 0.73, 1.8)


func _build_finale(world: WorldBuilder) -> void:
	var cape := _group(self, "CrystalIslandFinale", world.poi_position("crystal_island"))
	_build_lighthouse(_at_ground(world, cape, "CapeRifLighthouse", Port.BEACON))
	_build_radio(_at_ground(world, cape, "CrystalRadioTower", Vector3(-29, 0, -20)))
	_build_spruce(_at_ground(world, cape, "NewYearSpruce", Vector3(-11, 0, -22)))


func _build_lighthouse(tower: Node3D) -> void:
	_lighthouse = _group(tower, "RotatingLantern", Vector3(0, 19.5, 0))
	var spot := SpotLight3D.new()
	spot.rotation.x = deg_to_rad(-5)
	spot.spot_angle = 4.5
	spot.spot_range = 235
	spot.light_color = Color("fff1d2")
	spot.light_energy = 16
	_lighthouse.add_child(spot)
	var haze := _material(Color(1.0, 0.89, 0.65, 0.014))
	haze.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	haze.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	haze.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	haze.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	haze.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cone := _cylinder(spot, 0, 0.5, 18.5, spot.spot_range, haze)
	cone.position.z = -spot.spot_range / 2
	cone.rotation.x = -PI / 2


func _build_radio(tower: Node3D) -> void:
	_box(tower, Vector3(0, 0.6, 0), Vector3(6, 1.2, 6), _concrete, true)
	var lights: Array[Transform3D] = []
	for i in 4:
		var side := _group(tower, "Truss")
		side.rotation.y = i * PI / 2
		_beam(side, Vector3(-2.4, 1, 2.4), Vector3(-0.65, 21, 0.65), 0.28, _steel)
		for j in 8:
			var r := 2.4 - j * 1.75 / 8
			var next := r - 1.75 / 8
			var y := 1 + j * 2.5
			var s := -1.0 if j % 2 == 0 else 1.0
			_beam(side, Vector3(s * r, y, r), Vector3(-s * next, y + 2.5, next), 0.16, _steel)
			lights.append(Transform3D(Basis.IDENTITY, side.basis * Vector3(-r, y, r + 0.18)))
	_batch(tower, "MastLights", _sphere(0.16, _amber), lights)
	_cylinder(tower, 21, 2.3, 2.3, 0.45, _steel)
	_cylinder(tower, 22.8, 0.12, 2.4, 3.2, _cyan, 6)
	_cylinder(tower, 26.4, 2.4, 0.0, 4, _material(Color("adeeff"), 2.0), 6)
	_omni(tower, Vector3(0, 22, 0), Color("51e6ff"), 35, 5)


func _build_spruce(tree: Node3D) -> void:
	var pine := _material(Color("16443c"))
	_box(tree, Vector3(0, 1.4, 0), Vector3(1.2, 2.8, 1.2), _rust, true)
	var warm: Array[Transform3D] = []
	var cool: Array[Transform3D] = []
	for i in 5:
		var radius := 4.3 - i * 0.65
		var y := 1.4 + i * 2
		_cylinder(tree, y + 2.3, radius, 0, 4.6, pine, 16)
		_cylinder(tree, y + 2.84, radius * 0.8, 0, 3.75, _snow, 16)
		var count := 40 - i * 5
		for j in count:
			var a := j * TAU / count
			var h := 0.36 + 0.25 * sin(a * 5)
			var r := radius * (1.0 - h / 4.6) + 0.1
			var bulb := Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, y + h, sin(a) * r))
			if (i + j) % 2 == 0:
				warm.append(bulb)
			else:
				cool.append(bulb)
	_batch(tree, "AmberGarland", _sphere(0.13, _amber), warm)
	_batch(tree, "CyanGarland", _sphere(0.13, _cyan), cool)
	var star := _group(tree, "Star", Vector3(0, 14, 0))
	star.rotation.y = PI / 4
	for i in 4:
		_box(star, Vector3.ZERO, Vector3(0.16, 1.52, 0.16), _amber).rotation.z = i * PI / 4
	_omni(tree, Vector3(0, 8, 3), Color("ffbf66"), 21, 3.4)


func _build_viaduct(world: WorldBuilder) -> void:
	var line := world.viaduct
	if not line:
		return
	var bridge := _group(self, "ZsdViaduct")
	var route := line.route
	var first := line.water.x
	var last := line.water.y
	var a := line.north
	var b := line.south
	var deck_y := line.deck()
	var north := route.sample_baked(first) + Vector3.UP * deck_y
	var south := route.sample_baked(last) + Vector3.UP * deck_y
	_bridge_span(bridge, a, north)
	var previous := north
	var distance := 0.0
	for i in range(1, route.point_count):
		var p := route.get_point_position(i)
		distance += p.distance_to(route.get_point_position(i - 1))
		if distance > first and distance < last:
			p.y = deck_y
			_bridge_span(bridge, previous, p)
			previous = p
	_bridge_span(bridge, previous, south)
	_bridge_span(bridge, south, b)
	_build_piers(world, bridge, route, first, last, deck_y)
	_deck_y = deck_y
	_north_ramp = route.sample_baked(first - line.RAMP - 22.0)
	_north_ramp.y = world.sample_height(_north_ramp.x, _north_ramp.z)
	_gate(bridge, a, north, "ZsdGateNorth", "ШЛЮЗ ЗСД · 6А ЛАХТА")
	_gates.append(world.plaza)
	set_zsd_gates_open(_open)
	_deck_lights(bridge, route, first, last)


func _gate(bridge: Node3D, foot: Vector3, top: Vector3, title: String, caption: String) -> void:
	var gate := _group(bridge, title, foot)
	# Front face (+Z) looks out toward approaching traffic. Keep uprights plumb.
	gate.basis = Basis.looking_at((top - foot) * Vector3(1, 0, 1))
	_gates.append(gate)
	for side: float in SIDES:
		_box(gate, Vector3(side * 8.65, 3.6, 0), Vector3(0.7, 9.2, 1.1), _steel, true)
		_box(gate, Vector3(side * 6.7, 6.9, 0.48), Vector3(1, 1, 0.35), _dark)
		_signals.append(_mesh(gate, _sphere(0.35, _red), Vector3(side * 6.7, 6.9, 0.69)))
	for y: float in [6.1, 7.95]:
		_box(gate, Vector3(0, y, 0), Vector3(17.3, 0.3, 0.65), _steel, true)
	for i in 10:
		var a := Vector3(-8.65 + 1.73 * i, 6.1 if i % 2 == 0 else 7.95, 0)
		_beam(gate, a, Vector3(a.x + 1.73, 14.05 - a.y, 0), 0.17, _steel)
	_box(gate, Vector3(0, 7, 0.45), Vector3(11.6, 1.7, 0.2), _material(Color("105437"), 0.8))
	_label(gate, Vector3(0, 7, 0.58), caption, 0.65)
	# Hinge in front of the truss, so the raised boom clears the crossbeam.
	_box(gate, Vector3(-8.2, 0.65, 1.15), Vector3(0.7, 1.6, 0.7), _steel)
	var arm := _group(gate, "BarrierArm", Vector3(-8.2, 1.2, 1.15))
	_arms.append(arm)
	var boom := _box(arm, Vector3(8.1, 0, 0), Vector3(16.2, 0.24, 0.16), _snow, true)
	_locks.append(boom.get_child(0) as CollisionShape3D)
	var bands: Array[Transform3D] = []
	for i in 18:
		bands.append(Transform3D(Basis.IDENTITY, Vector3(0.45 + i * 0.9, 0, 0)))
	_batch(arm, "RedBands", _block(Vector3(0.45, 0.25, 0.17), _material(Color("dc241d"))), bands)


func _deck_lights(bridge: Node3D, route: Curve3D, first: float, last: float) -> void:
	var poles: Array[Transform3D] = []
	var brackets: Array[Transform3D] = []
	var lamps: Array[Transform3D] = []
	var distance := first
	while distance <= last:
		var p := route.sample_baked(distance)
		var frame := Basis.looking_at(p - route.sample_baked(distance + 1))
		p.y = _deck_y
		for side: float in SIDES:
			poles.append(Transform3D(frame, p + frame * Vector3(side * 7.8, 5, 0)))
			brackets.append(Transform3D(frame, p + frame * Vector3(side * 6.25, 9.9, 0)))
			lamps.append(Transform3D(frame, p + frame * Vector3(side * 4.9, 9.7, 0)))
		distance += 140.0
	_batch(bridge, "LightPoles", _block(Vector3(0.19, 10, 0.19), _steel), poles)
	_batch(bridge, "LightBrackets", _block(Vector3(3.2, 0.18, 0.18), _steel), brackets)
	_batch(bridge, "SodiumLamps", _block(Vector3(1.25, 0.25, 0.56), _amber), lamps)


func _bridge_span(bridge: Node3D, a: Vector3, b: Vector3) -> void:
	var span := _span(bridge, a, b, 16, 1.1, 1.7)
	span.name = "Span%d" % bridge.get_child_count()
	var length := a.distance_to(b)
	var markers: Array[Transform3D] = []
	var stripes: Array[Transform3D] = []
	for i in floori(length / 12):
		stripes.append(Transform3D(Basis.IDENTITY, Vector3(0, 0.012, 6 + 12 * i - length * 0.5)))
	_batch(span, "LaneDivider", _block(Vector3(0.18, 0.02, 5), _snow), stripes)
	for side: float in SIDES:
		_box(span, Vector3(side * 6.5, 0.012, 0), Vector3(0.16, 0.02, length), _snow)
		_box(span, Vector3(side * 7.45, 0.47, 0), Vector3(0.5, 1.06, length + 1.7), _concrete, true)
		_box(span, Vector3(side * 7.45, 1.08, 0), Vector3(0.32, 0.18, length + 1.7), _steel)
		_box(span, Vector3(side * 7.55, -0.9, 0), Vector3(0.52, 1.42, length + 1.7), _steel)
		for i in ceili(length / 24):
			var z := (i + 0.5) * length / ceili(length / 24) - length * 0.5
			markers.append(Transform3D(Basis.IDENTITY, Vector3(side * 7.45, 1.28, z)))
	_batch(span, "EdgeMarkers", _block(Vector3(0.45, 0.24, 0.72), _amber), markers)


func _build_piers(world: WorldBuilder, bridge: Node3D, route: Curve3D, first: float, last: float, deck_y: float) -> void:
	var shafts: Array[Transform3D] = []
	var heads: Array[Transform3D] = []
	var distance := first
	while distance <= last:
		var p := route.sample_baked(distance)
		var basis := Basis.looking_at(p - route.sample_baked(distance + 1))
		for side: float in SIDES:
			var foot := p + basis.x * side * 8.5
			var ground := world.sample_height(foot.x, foot.z) - 0.3
			var height := deck_y - 2.8 - ground
			if height <= 0:
				continue
			var pos := foot + Vector3.UP * (ground + height / 2)
			var size := Vector3(2.5, height, 3.2)
			shafts.append(Transform3D(basis.scaled_local(size), pos))
			var shape := BoxShape3D.new()
			shape.size = size
			_collider(bridge, shape, pos).basis = basis
			var cap := p + Vector3.UP * (deck_y - 1.95) + basis.x * side * 6.0
			heads.append(Transform3D(basis, cap))
		distance += PIER_INTERVAL
	_batch(bridge, "PierShafts", _block(Vector3.ONE, _concrete), shafts)
	_batch(bridge, "PierCrossheads", _block(Vector3(12, 1.7, 4), _concrete), heads)


# Shared geometry. All collider dimensions are in metres, with scale kept
# off physics nodes. Decorative meshes share materials and cast no shadows.
func _xz(p: Array) -> Vector3:
	return Vector3(p[0], 0, p[2])


static func _group(parent: Node3D, title: String, pos := Vector3.ZERO) -> Node3D:
	var node := Node3D.new()
	node.name = title
	node.position = pos
	parent.add_child(node)
	return node


func _at_ground(world: WorldBuilder, parent: Node3D, title: String, offset: Vector3) -> Node3D:
	var p := parent.position + offset
	offset.y = world.sample_height(p.x, p.z) - parent.position.y
	return _group(parent, title, offset)


static func _material(color: Color, energy := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.82
	if energy > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = energy
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _collider(parent: Node3D, shape: Shape3D, pos: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.collision_layer = WorldBuilder.WORLD_LAYER
	body.collision_mask = WorldBuilder.WORLD_LAYER
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body


static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)
	return instance


static func _block(size: Vector3, mat: Material) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	return mesh


func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: Material, solid := false) -> Node3D:
	var mesh := _block(size, mat)
	if not solid:
		return _mesh(parent, mesh, pos)
	var shape := BoxShape3D.new()
	shape.size = size
	var body := _collider(parent, shape, pos)
	var instance := _mesh(body, mesh, Vector3.ZERO)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return body


func _span(parent: Node3D, a: Vector3, b: Vector3, width: float, depth: float, overlap := 0.0) -> Node3D:
	var span := _group(parent, "Span", (a + b) / 2)
	span.basis = Basis.looking_at(a - b)
	_box(span, Vector3(0, -depth / 2, 0), Vector3(width, depth, a.distance_to(b) + overlap), _asphalt, true)
	return span


func _beam(parent: Node3D, a: Vector3, b: Vector3, width: float, mat: Material, solid := false) -> void:
	var beam := _box(parent, (a + b) / 2, Vector3(width, width, a.distance_to(b)), mat, solid)
	beam.basis = Basis.looking_at(a - b)


func _cylinder(parent: Node3D, y: float, bottom: float, top: float, height: float, mat: Material, sides := 24) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	mesh.material = mat
	return _mesh(parent, mesh, Vector3.UP * y)


func _sphere(radius: float, mat: Material) -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2
	mesh.radial_segments = 8
	mesh.rings = 4
	mesh.material = mat
	return mesh


static func _batch(parent: Node3D, title: String, mesh: Mesh, transforms: Array[Transform3D]) -> void:
	var multi := MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	var instance := MultiMeshInstance3D.new()
	instance.name = title
	instance.multimesh = multi
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


static func _omni(parent: Node3D, pos: Vector3, color: Color, radius: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.position = pos
	light.light_color = color
	light.omni_range = radius
	light.light_energy = energy
	parent.add_child(light)
	return light


static func _label(parent: Node3D, pos: Vector3, caption: String, height: float) -> void:
	var sign := Label3D.new()
	sign.position = pos
	sign.text = caption
	sign.font_size = 64
	sign.pixel_size = height / 64
	sign.modulate = Color("fff3cf")
	sign.double_sided = false
	sign.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(sign)
	sign.double_sided = false
	preload("res://scripts/sign_label_fit.gd").fit(sign, Vector2(11.6, 1.7), Vector2(0.09, 0.05), sign.pixel_size)
