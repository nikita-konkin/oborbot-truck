class_name HellShortcut
extends Node3D
## Secret forest shortcut "Филиал ада" linking Sestroretsk and Zelenogorsk:
## snowy forest track with narrow timber plank bridges, fallen tree trunks
## usable as real winch anchors, deep snowdrift ruts, and the canonical
## "Открытка с розами" lore Easter egg. Metric 1:1, decoupled from logic.

signal shortcut_entered()

var _center_pos: Vector3 = Vector3.ZERO
var _anchors: Array[Vector3] = []
var _entered_once: bool = false
var _built: bool = false


func build_all(world: WorldBuilder) -> void:
	if world == null or _built:
		return
	if not world.pois.has("sestroretsk_garage") or not world.pois.has("gsk_u_deda") or not world.pois.has("zelenogorsk"):
		return
	_built = true
	var root := Node3D.new()
	root.name = "HellShortcutProps"
	add_child(root)

	var p0 := world.poi_position("sestroretsk_garage")
	var p1 := world.poi_position("gsk_u_deda")
	var p2 := world.poi_position("zelenogorsk")
	# Place the shortcut corridor through the forest flank between Sestroretsk, GSK and Zelenogorsk.
	var mid_a := p0.lerp(p1, 0.52) + Vector3(110.0, 0.0, -45.0)
	var mid_b := p1.lerp(p2, 0.45) + Vector3(95.0, 0.0, 65.0)
	_center_pos = mid_a
	_center_pos.y = world.sample_height(_center_pos.x, _center_pos.z)

	var timber := _mat(Color("66492d"), 0.88)
	var bark := _mat(Color("453425"), 0.92)
	var rose := _mat(Color("d9506a"), 0.35, Color("ff5c7c"), 1.6)
	var amber := _mat(Color("ffae42"), 0.3, Color("ffaa38"), 2.8, true)

	var waypoints: Array[Vector3] = [mid_a, mid_a.lerp(mid_b, 0.5), mid_b]
	for idx in waypoints.size():
		var wp := waypoints[idx]
		var seg_vec: Vector3
		if idx < waypoints.size() - 1:
			seg_vec = waypoints[idx + 1] - wp
		else:
			seg_vec = wp - waypoints[idx - 1]
		var dir := Vector3(seg_vec.x, 0.0, seg_vec.z).normalized()
		var right := dir.cross(Vector3.UP).normalized()
		# Fit timber bridge deck height and slope to its sampled start & end ground points.
		var p_start := wp - dir * 7.0
		var p_end := wp + dir * 7.0
		p_start.y = world.sample_height(p_start.x, p_start.z) + 0.08
		p_end.y = world.sample_height(p_end.x, p_end.z) + 0.08
		var span_vec := p_end - p_start
		var span_len := maxf(14.0, span_vec.length())
		wp = (p_start + p_end) * 0.5

		# Narrow 4.4 m timber plank bridge deck with solid collider across forest ruts.
		var bridge := StaticBody3D.new()
		bridge.name = "TimberBridge_" + str(idx)
		bridge.collision_layer = WorldBuilder.WORLD_LAYER
		bridge.collision_mask = WorldBuilder.WORLD_LAYER
		bridge.position = wp
		bridge.basis = Basis.looking_at(span_vec.normalized(), Vector3.UP)
		var col := CollisionShape3D.new()
		var box_s := BoxShape3D.new()
		box_s.size = Vector3(4.4, 0.24, span_len)
		col.shape = box_s
		bridge.add_child(col)
		var deck := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(4.4, 0.24, span_len)
		bm.material = timber
		deck.mesh = bm
		deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bridge.add_child(deck)
		# Guard rails on bridge sides.
		for side: float in [-1.0, 1.0]:
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.18, 0.28, span_len)
			rm.material = bark
			rail.mesh = rm
			rail.position = Vector3(side * 2.1, 0.22, 0.0)
			rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			bridge.add_child(rail)
		root.add_child(bridge)

		# Fallen pine log beside the track — doubles as a genuine winch anchor!
		var log_pos := wp + right * 7.5 + dir * 10.0
		log_pos.y = world.sample_height(log_pos.x, log_pos.z) + 0.35
		var log_cyl := CylinderMesh.new()
		log_cyl.top_radius = 0.28
		log_cyl.bottom_radius = 0.38
		log_cyl.height = 7.2
		log_cyl.radial_segments = 8
		log_cyl.material = bark
		var log_mi := MeshInstance3D.new()
		log_mi.mesh = log_cyl
		log_mi.position = log_pos
		log_mi.rotation = Vector3(0.0, float(idx) * 0.7, PI * 0.5)
		log_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(log_mi)
		_anchors.append(log_pos)
		if world._winch_anchors != null:
			world._winch_anchors.append(log_pos)

		# Reflective orange lantern post marking the forest cut at night.
		var post_pos := wp - right * 5.2
		post_pos.y = world.sample_height(post_pos.x, post_pos.z)
		var post_mi := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 2.6, 0.14)
		pm.material = bark
		post_mi.mesh = pm
		post_mi.position = post_pos + Vector3(0.0, 1.3, 0.0)
		post_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(post_mi)
		var cap_mi := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.28, 0.28, 0.28)
		cm.material = amber
		cap_mi.mesh = cm
		cap_mi.position = post_pos + Vector3(0.0, 2.65, 0.0)
		cap_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(cap_mi)

	# Lore Easter egg sign at the entrance of "Филиал ада" with glowing rose postcard accent.
	var sign_root := Node3D.new()
	sign_root.name = "HellShortcutSign"
	sign_root.position = _center_pos + Vector3(-6.5, 0.0, 6.0)
	root.add_child(sign_root)
	var board := MeshInstance3D.new()
	var bmesh := BoxMesh.new()
	bmesh.size = Vector3(3.6, 1.15, 0.12)
	bmesh.material = rose
	board.mesh = bmesh
	board.position = Vector3(0.0, 2.4, 0.0)
	board.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_root.add_child(board)
	var lbl := Label3D.new()
	lbl.text = "СРЕЗКА «ФИЛИАЛ АДА»\nОТКРЫТКИ С РОЗАМИ · ЛЕБЁДКА G/V"
	lbl.position = Vector3(0.0, 2.4, 0.09)
	lbl.font_size = 40
	lbl.pixel_size = 0.0075
	lbl.modulate = Color("fff4f6")
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sign_root.add_child(lbl)
	lbl.double_sided = false
	preload("res://scripts/sign_label_fit.gd").fit(lbl, Vector2(3.6, 1.15), Vector2(0.09, 0.05), lbl.pixel_size)


func check_entry(truck_pos: Vector3) -> bool:
	if not _built or _entered_once:
		return false
	if Vector2(truck_pos.x - _center_pos.x, truck_pos.z - _center_pos.z).length() < 95.0:
		_entered_once = true
		shortcut_entered.emit()
		return true
	return false


func get_center_position() -> Vector3:
	return _center_pos


func anchor_count() -> int:
	return _anchors.size()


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
