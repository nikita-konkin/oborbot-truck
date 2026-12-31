class_name BaySites
extends RefCounted
## Pairs landmark silhouettes with detailed meshes and reserves their footprints for scenery.

var _meshes := {}
var _shapes := {}
var _plots: Array[Vector3] = []


func waterfront(world: WorldBuilder) -> void:
	var shore := Node3D.new()
	shore.name = "Waterfront"
	world.add_child(shore)
	place(shore, "lock_gate", Transform3D(Basis(Vector3.UP, -1.96), Vector3(-4237, 0, 4217)), 420)
	place(shore, "container_ship", Transform3D(Basis.IDENTITY, Port.KOTLIN + Vector3.RIGHT * 43), 520)
	var breaker := place(shore, "icebreaker", Transform3D(Basis(Vector3.UP, -1.82), Vector3(-4900, 0, 4960)), 520)
	_channel(breaker)
	_viaduct(shore, world.capital)


func _viaduct(shore: Node3D, capital: Megalopolis) -> void:
	var bridge := Node3D.new()
	bridge.name = "StrelnaViaduct"
	bridge.transform = Transform3D(Basis(Vector3.UP, -0.05858), Vector3(1320, 0, 7300))
	shore.add_child(bridge)
	for i in range(-4, 5):
		place(bridge, "bridge_pier", Transform3D(Basis.IDENTITY, Vector3(0, 0, i * 40)))
	for i in range(-4, 4):
		place(bridge, "bridge_span", Transform3D(Basis.IDENTITY, Vector3(0, 12, i * 40 + 20)))
	var points: Array[Transform3D] = []
	for z in range(-150, 151, 20):
		for x in [-5.4, 5.4]:
			points.append(Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 4.5), Vector3(x, 21.51, z)))
	capital.lamps(bridge, points, 4500)
	for side in [-1, 1]:
		for x in [-7, 7]:
			var beacon := MeshInstance3D.new()
			beacon.mesh = SphereMesh.new()
			beacon.material_override = Surfaces.named("warning")
			beacon.position = Vector3(x, 15.3, side * 159.5)
			bridge.add_child(beacon)


func _channel(ship: Node3D) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1909
	var lead := SurfaceTool.new()
	lead.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var crust := Surfaces.skin("ice").duplicate() as StandardMaterial3D
	crust.albedo_color = Color("305469")
	crust.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	lead.set_material(crust)
	var rubble: Array[Transform3D] = []
	var floes: Array[Transform3D] = []
	for z in range(-54, 117, 2):
		var width := rng.randf_range(11.5, 14.5) * smoothstep(-56, -38, z)
		for side in [-1, 1]:
			var at := Vector3(side * width, 0, z)
			lead.set_normal(Vector3.UP)
			lead.set_uv(Vector2(at.x, at.z) * 0.13)
			lead.add_vertex(at + Vector3.UP * 0.027)
			var turn := Basis(Vector3.UP, rng.randf_range(0.65, 2.45))
			rubble.append(Transform3D(turn.scaled_local(Vector3(rng.randf_range(0.45, 1.5), rng.randf_range(0.25, 1.25), 2.3)), at))
		if z < 46:
			continue
		for i in 6:
			var size := Vector3(rng.randf_range(0.4, 2.4), rng.randf_range(0.09, 0.3), rng.randf_range(0.6, 2.1))
			var piece := Basis(Vector3.UP, rng.randf_range(-PI, PI)).rotated(Vector3.RIGHT, rng.randf_range(-0.15, 0.15))
			floes.append(Transform3D(piece.scaled_local(size), Vector3(rng.randf_range(-width, width), 0.03, z)))
	var channel := MeshInstance3D.new()
	channel.name = "BrokenIce"
	channel.mesh = lead.commit()
	channel.visibility_range_end = 700
	ship.add_child(channel)
	var ice := CylinderMesh.new()
	ice.radial_segments = 5
	ice.rings = 0
	ice.top_radius = 0.96
	ice.bottom_radius = 1
	ice.height = 1
	ice.material = Surfaces.pack()
	ship.add_child(PropBatch.batch(ice, floes, Vector3.ZERO, 600))
	ship.add_child(PropBatch.batch(PropBatch.shape("props", "ice_hummock"), rubble, Vector3.ZERO, 600))
	occupy(ship.transform, AABB(Vector3(-16, 0, -55), Vector3(32, 1, 172)))


func reserve(plot: Plot) -> void:
	for spot in _plots:
		plot.take(spot.x, spot.z, spot.y)


func place(parent: Node3D, model: String, pose: Transform3D, change := 240.0) -> Node3D:
	var site := Node3D.new()
	site.name = model
	site.transform = pose
	parent.add_child(site, true)
	var detail := _mesh(model)
	for far in [false, true]:
		var copy := MeshInstance3D.new()
		copy.name = model + ("_far" if far else "_near")
		copy.mesh = _mesh(model + "_far") if far else detail
		copy.custom_aabb = detail.get_aabb()
		copy.visibility_range_begin = change if far else 0.0
		copy.visibility_range_end = 4500.0 if far else change
		if far:
			copy.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		site.add_child(copy)
	occupy(parent.transform * pose, detail.get_aabb())
	if model == "scrap_gate":
		occupy(parent.transform * pose, AABB(Vector3(-3, 0, -16), Vector3(6, 5, 32)))
	if not _shapes.has(model):
		_shapes[model] = detail.create_trimesh_shape()
	var body := StaticBody3D.new()
	body.name = "Shell"
	body.shape_owner_add_shape(body.create_shape_owner(body), _shapes[model])
	site.add_child(body)
	return site


func occupy(pose: Transform3D, bounds: AABB) -> void:
	var steps := ceili(bounds.size.z / bounds.size.x)
	var depth := bounds.size.z / steps
	var radius := Vector2(bounds.size.x * pose.basis.x.length(), depth * pose.basis.z.length()).length() * 0.5
	for i in steps:
		var point := pose * Vector3(bounds.get_center().x, 0, bounds.position.z + (i + 0.5) * depth)
		_plots.append(Vector3(point.x, radius, point.z))


func _mesh(model: String) -> Mesh:
	if not _meshes.has(model):
		var mesh := PropBatch.shape("landmarks", model)
		if model.begins_with("icebreaker") or model.begins_with("container_ship"):
			var lights := {Surfaces.named("headlight"): Surfaces.named("furnace"), Surfaces.named("taillight"): Surfaces.named("warning")}
			for i in mesh.get_surface_count():
				var finish := mesh.surface_get_material(i)
				if lights.has(finish):
					mesh.surface_set_material(i, lights[finish])
		_meshes[model] = mesh
	return _meshes[model]
