extends Node3D
## DepotYard parks every owned, inactive fleet vehicle as a static GLB in a
## marked winter lot beside its home workshop. The active vehicle is never
## parked. Overflow past a lot's visible capacity is held in a storage shed.
## Lots farther than CULL_RADIUS from the truck are hidden for performance.

const CULL_RADIUS := 520.0
const DEFAULT_DEPOT := "sestroretsk_garage"
const SLOT_MARGIN := 1.6
const PAD_Y_OFFSET := 0.11

# Anchor + slot grid chosen after inspecting the exported world so each lot
# sits on clear off-road snow, free of buildings, trees and the spawn apron.
const SITES := [
	{
		"poi": "sestroretsk_garage",
		"anchor": Vector3(10.0, 0.0, -30.0),
		"forward": Vector3(0.0, 0.0, 1.0),
		"cols": 3, "rows": 2, "slot_w": 4.2, "slot_d": 10.5, "row_gap": 2.5,
	},
	{
		"poi": "gsk_u_deda",
		"anchor": Vector3(-755.0, 0.0, -1875.0),
		"forward": Vector3(0.0, 0.0, -1.0),
		"cols": 3, "rows": 2, "slot_w": 4.2, "slot_d": 10.5, "row_gap": 2.5,
	},
]

var world: WorldBuilder = null
var truck: TruckController = null
var career: CareerManager = null

# vehicle_id -> {"site": int, "slot": int, "position": Vector3, "node": Node3D}
var parked: Dictionary = {}
# poi -> int count held beyond the visible slots
var overflow: Dictionary = {}
var _depots: Array = []


func setup(w: WorldBuilder, t: TruckController, c: CareerManager) -> void:
	world = w
	truck = t
	career = c
	_build_yards()
	refresh()


func _build_yards() -> void:
	for i in SITES.size():
		var site: Dictionary = SITES[i]
		var root := Node3D.new()
		root.name = "Depot_" + String(site.poi)
		add_child(root)
		var slots_root := Node3D.new()
		slots_root.name = "Slots"
		root.add_child(slots_root)
		_build_pad(root, site)
		var storage := _build_storage(root, site)
		_depots.append({
			"poi": String(site.poi),
			"anchor": site.anchor as Vector3,
			"root": root,
			"slots_root": slots_root,
			"storage_label": storage,
			"visible": true,
		})


func _build_pad(root: Node3D, site: Dictionary) -> void:
	var forward: Vector3 = (site.forward as Vector3).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var cols: int = int(site.cols)
	var rows: int = int(site.rows)
	var slot_w: float = float(site.slot_w)
	var slot_d: float = float(site.slot_d)
	var row_gap: float = float(site.row_gap)
	var anchor: Vector3 = site.anchor as Vector3
	var pad_w: float = cols * slot_w + SLOT_MARGIN * 2.0
	var pad_d: float = rows * slot_d + float(rows - 1) * row_gap + SLOT_MARGIN * 2.0
	var pad_center: Vector3 = anchor - forward * (pad_d * 0.5 - SLOT_MARGIN)

	var pad_root := Node3D.new()
	pad_root.name = "Pad"
	pad_root.position = Vector3(pad_center.x, world.sample_height(pad_center.x, pad_center.z) + PAD_Y_OFFSET, pad_center.z)
	var x0 := pad_center.x
	var z0 := pad_center.z
	var slope_x := (world.sample_height(x0 + 7, z0) - world.sample_height(x0 - 7, z0)) / 14.0
	var slope_z := (world.sample_height(x0, z0 + 12) - world.sample_height(x0, z0 - 12)) / 24.0
	var normal := Vector3(-slope_x, 1, -slope_z).normalized()
	var right := normal.cross(forward).normalized()
	pad_root.basis = Basis(right, normal, right.cross(normal))
	root.add_child(pad_root)

	_place_box(pad_root, Vector3(0.0, 0.0, 0.0), Vector3(pad_w, 0.08, pad_d), Color(0.30, 0.33, 0.38), false)
	var line_y := 0.06
	var line_h := 0.04
	for z in [-pad_d * 0.5 + 0.05, pad_d * 0.5 - 0.05]:
		_place_box(pad_root, Vector3(0.0, line_y, z), Vector3(pad_w, line_h, 0.08), Color(0.95, 0.93, 0.88), true)
	for x in [-pad_w * 0.5 + 0.05, pad_w * 0.5 - 0.05]:
		_place_box(pad_root, Vector3(x, line_y, 0.0), Vector3(0.08, line_h, pad_d), Color(0.95, 0.93, 0.88), true)
	for c in range(1, cols):
		var x := (float(c) - float(cols) * 0.5) * slot_w
		_place_box(pad_root, Vector3(x, line_y, 0.0), Vector3(0.08, line_h, pad_d), Color(0.95, 0.93, 0.88), true)
	for r in range(1, rows):
		var z := (float(rows) * 0.5 - r) * (slot_d + row_gap)
		_place_box(pad_root, Vector3(0.0, line_y, z), Vector3(pad_w, line_h, 0.08), Color(0.95, 0.93, 0.88), true)

	var sign := Label3D.new()
	sign.text = "СТОЯНКА"
	sign.font_size = 44
	sign.pixel_size = 0.016
	sign.modulate = Color(0.92, 0.9, 0.86)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0.0, 2.2, pad_d * 0.5 - 0.6)
	pad_root.add_child(sign)


func _build_storage(root: Node3D, site: Dictionary) -> Label3D:
	var forward: Vector3 = (site.forward as Vector3).normalized()
	var anchor: Vector3 = site.anchor as Vector3
	var rows: int = int(site.rows)
	var slot_d: float = float(site.slot_d)
	var row_gap: float = float(site.row_gap)
	var pad_d: float = rows * slot_d + float(rows - 1) * row_gap + SLOT_MARGIN * 2.0
	var center: Vector3 = anchor - forward * (pad_d + 5.0)
	var y := world.sample_height(center.x, center.z)
	var shed := Node3D.new()
	shed.name = "Storage"
	shed.position = Vector3(center.x, y, center.z)
	root.add_child(shed)
	_solid(shed, AABB(Vector3(-3, 0, -3), Vector3(6, 3, 6)))
	_place_box(shed, Vector3(0.0, 1.5, 0.0), Vector3(6.0, 3.0, 6.0), Color(0.32, 0.28, 0.24), false)
	_place_box(shed, Vector3(0.0, 3.2, 0.0), Vector3(6.6, 0.5, 6.6), Color(0.45, 0.48, 0.52), false)
	_place_box(shed, Vector3(0.0, 1.5, 3.1), Vector3(3.0, 2.4, 0.08), Color(0.18, 0.20, 0.22), false)
	var label := Label3D.new()
	label.text = ""
	label.font_size = 40
	label.pixel_size = 0.016
	label.modulate = Color(1.0, 0.78, 0.36)
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = Vector3(0.0, 3.8, 0.0)
	shed.add_child(label)
	return label


func _place_box(parent: Node3D, pos: Vector3, size: Vector3, color: Color, emissive: bool) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.85
	if emissive:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 0.55
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(instance)


func _slot_position(site: Dictionary, col: int, row: int) -> Vector3:
	var forward: Vector3 = (site.forward as Vector3).normalized()
	var side := Vector3(-forward.z, 0.0, forward.x)
	var cols: int = int(site.cols)
	var slot_w: float = float(site.slot_w)
	var slot_d: float = float(site.slot_d)
	var row_gap: float = float(site.row_gap)
	var anchor: Vector3 = site.anchor as Vector3
	var coff: float = (float(col) - (float(cols) - 1.0) * 0.5) * slot_w
	return anchor + side * coff - forward * (slot_d * 0.5 + float(row) * (slot_d + row_gap))


func _slot_clear(pos: Vector3) -> bool:
	if world == null:
		return true
	if world.sample_height(pos.x, pos.z) <= 0.6:
		return false
	if float(world.road_clearance_info(pos.x, pos.z).edge_dist) < 6.0:
		return false
	for b: Vector4 in world.placed_building_centers:
		if Vector2(b.x - pos.x, b.z - pos.z).length() < b.w + 8.0:
			return false
	for t in world._forest_trees:
		if Vector2(float(t[0]) - pos.x, float(t[2]) - pos.z).length() < 8.0:
			return false
	return true


func refresh() -> void:
	parked.clear()
	overflow.clear()
	for depot in _depots:
		overflow[String(depot.poi)] = 0
		for child in (depot.slots_root as Node3D).get_children():
			child.free()
		(depot.storage_label as Label3D).text = ""

	if career == null:
		update_culling()
		return
	var vehicles: Variant = career.get("vehicles")
	var active_id := str(career.get("active_id"))
	if not vehicles is Dictionary:
		update_culling()
		return
	# Sort ids numerically so parking order is deterministic.
	var ids: Array = vehicles.keys()
	ids.sort_custom(func(a, b) -> bool:
		var ai := int(str(a)) if str(a).is_valid_int() else 1 << 30
		var bi := int(str(b)) if str(b).is_valid_int() else 1 << 30
		return ai < bi)
	var by_site: Array = []
	for i in SITES.size():
		by_site.append([])
	for id in ids:
		if str(id) == active_id:
			continue
		var record: Variant = vehicles[id]
		if not record is Dictionary:
			continue
		var model := int(record.get("model", -1))
		if model < 0 or model >= TruckController.VEHICLES.size():
			continue
		var site := _site_for(String(record.get("depot", "")))
		by_site[site].append({"id": str(id), "model": model})
	if career.advertised():
		by_site[_site_for(CareerManager.AD_DEPOT)].push_front({"id": "ad", "model": CareerManager.AD_MODEL})

	for i in SITES.size():
		var site: Dictionary = SITES[i]
		var depot: Dictionary = _depots[i]
		var capacity: int = int(site.cols) * int(site.rows)
		var queue: Array = by_site[i]
		var placed := 0
		for entry in queue:
			var model: int = int(entry.model)
			while placed < capacity:
				var slot := _slot_position(site, placed % int(site.cols), placed / int(site.cols))
				placed += 1
				var gap := truck.global_position - slot
				if not _slot_clear(slot) or Vector2(gap.x, gap.z).length() < 8.5:
					continue
				_spawn_parked(depot, entry.id, model, slot, i, placed - 1)
				break
			if not parked.has(entry.id):
				overflow[String(site.poi)] = int(overflow[String(site.poi)]) + 1
		var extra := int(overflow[String(site.poi)])
		if extra > 0:
			(depot.storage_label as Label3D).text = "СКЛАД · %d" % extra
	update_culling()


func _site_for(depot: String) -> int:
	for i in SITES.size():
		if String(SITES[i].poi) == depot:
			return i
	return 0


func _solid(parent: Node3D, bounds: AABB) -> void:
	var body := StaticBody3D.new()
	body.name = "Body"
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var box := BoxShape3D.new()
	box.size = bounds.size
	shape.shape = box
	shape.position = bounds.get_center()
	body.add_child(shape)
	parent.add_child(body)


func _spawn_parked(depot: Dictionary, id: String, model: int, slot: Vector3, site: int, slot_idx: int) -> void:
	var path: String = String(TruckController.VEHICLES[model].path)
	var packed: PackedScene = load(path)
	if packed == null:
		return
	var instance: Node3D = packed.instantiate()
	instance.name = "Parked_" + id
	_solid(instance, preload("res://scripts/tuning_visuals.gd")._bounds(instance))
	var parts := career.parked_parts(id)
	if not parts.is_empty():
		preload("res://scripts/tuning_visuals.gd").apply(instance, model, parts)
	var pad := depot.root.get_node("Pad") as Node3D
	var normal := pad.basis.y
	var y := pad.position.y + (.04 - normal.dot(slot - Vector3(pad.position.x, 0, pad.position.z))) / normal.y
	instance.position = Vector3(slot.x, y, slot.z)
	instance.basis = pad.basis.rotated(normal, PI)
	instance.position += normal * preload("res://scripts/tuning_visuals.gd").stance(instance, model, parts)
	(depot.slots_root as Node3D).add_child(instance)
	parked[id] = {"site": site, "slot": slot_idx, "position": Vector3(slot.x, y, slot.z), "node": instance}


func update_culling() -> void:
	if truck == null:
		return
	var truck_pos := truck.global_position
	for depot in _depots:
		var anchor: Vector3 = depot.anchor
		var dist := Vector2(anchor.x - truck_pos.x, anchor.z - truck_pos.z).length()
		(depot.root as Node3D).visible = dist <= CULL_RADIUS


func _process(_delta: float) -> void:
	update_culling()
