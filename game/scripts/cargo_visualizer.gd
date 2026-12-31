class_name CargoVisualizer
extends Node3D
## Removable truck-bed load. All dimensions and bed offsets are in metres.
## Enclosed vehicles retain the payload, with no external geometry.

const BED_CENTRES: Array[Vector3] = [
	Vector3(0.0, 1.38, 1.15), # ЗИЛ-130
	Vector3(0.0, 0.56, 0.95), # Рейс-Э
	Vector3(0.0, 1.35, 1.25), # ГАЗон NEXT
	Vector3(0.0, 1.52, 1.55), # Урал-4320
]
const BED_SCALES := [1.0, 0.52, 1.0, 1.08]
const STOWED_END_M := 300.0
# The traffic ГАЗон NEXT carries a box body, which hides whatever it holds.
const BOX_BODIES := [2]

var _kind := ""
var _weight_kg := 0.0
var _model: MeshInstance3D
var _box_mesh := BoxMesh.new()
var _batches: Dictionary[StandardMaterial3D, SurfaceTool] = {}


func set_cargo(kind: String, weight_kg: float, truck: TruckController) -> void:
	if kind.is_empty():
		clear_cargo(truck)
		return
	if kind != _kind:
		_discard_model()
	_kind = kind
	_weight_kg = maxf(0.0, weight_kg)
	refresh_for_vehicle(truck)


func clear_cargo(truck: TruckController) -> void:
	_kind = ""
	_weight_kg = 0.0
	visible = false
	_discard_model()
	truck.set_cargo_load_kg(0.0)


func refresh_for_vehicle(truck: TruckController) -> void:
	if not is_loaded():
		return
	# Mount beside the vehicle GLB, which setup_vehicle() replaces on each swap.
	if get_parent() == null:
		truck.add_child(self)
	elif get_parent() != truck:
		var previous := get_parent() as TruckController
		if previous != null:
			previous.set_cargo_load_kg(0.0)
		reparent(truck, false)

	truck.set_cargo_load_kg(_weight_kg)
	_mount(truck.current_vehicle_index)


# Loads a scripted vehicle, which has no physics to weigh the cargo down.
func stow(kind: String, index: int, body: Node3D) -> void:
	if kind != _kind:
		_discard_model()
	_kind = kind
	if get_parent() == null:
		body.add_child(self)
	_mount(index)
	visible = visible and index not in BOX_BODIES
	if _model != null:
		_model.visibility_range_end = STOWED_END_M
		_model.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _mount(index: int) -> void:
	var spec: Dictionary = TruckController.VEHICLES[index]
	visible = index < BED_CENTRES.size() or spec.has("bed")
	if not visible:
		return
	position = spec.bed if spec.has("bed") else BED_CENTRES[index]
	scale = Vector3.ONE if spec.has("bed") else Vector3.ONE * BED_SCALES[index]
	if _model == null:
		_build_model()


func is_loaded() -> bool:
	return not _kind.is_empty()


func current_cargo_kind() -> String:
	return _kind


func _base_mass(truck: TruckController) -> float:
	return float(TruckController.VEHICLES[truck.current_vehicle_index].mass)


func _discard_model() -> void:
	if _model != null:
		_model.free()
		_model = null


func _build_model() -> void:
	match _kind:
		"servers":
			_build_servers()
		"parts":
			_build_parts()
		"trees":
			_build_trees()
		"water":
			_build_water()
		"tires":
			_build_tires()
		"discs":
			_build_discs()
		"fans":
			_build_fans()
		"frames":
			_build_frames()
		"antenna":
			_build_antenna()
		"transformer":
			_build_transformer()
		"festive":
			_build_festive()
		_:
			_build_crates()

	# Bake the load once, one surface per material even for dozens of bulbs.
	var mesh := ArrayMesh.new()
	for material in _batches:
		_batches[material].commit(mesh)
	_batches.clear()
	_model = MeshInstance3D.new()
	_model.name = "Cargo_" + _kind
	_model.mesh = mesh
	if _kind == "festive":
		_model.position.z = -0.60
	add_child(_model)


func _material(color: Color, metallic := 0.0, glow := 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = 0.85 if metallic == 0.0 else 0.42
	if glow > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = glow
	return mat


func _place(mesh: PrimitiveMesh, pos: Vector3, mat: StandardMaterial3D, axes := Basis.IDENTITY) -> void:
	if not _batches.has(mat):
		var batch := SurfaceTool.new()
		batch.begin(Mesh.PRIMITIVE_TRIANGLES)
		batch.set_material(mat)
		_batches[mat] = batch
	_batches[mat].append_from(mesh, 0, Transform3D(axes, pos))


func _box(pos: Vector3, size: Vector3, mat: StandardMaterial3D, tilt := 0.0) -> void:
	_place(_box_mesh, pos, mat, Basis(Vector3.BACK, tilt) * Basis.from_scale(size))


func _cylinder(bottom: float, top: float, height: float, sides := 12) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = sides
	mesh.rings = 0
	mesh.bottom_radius = bottom
	mesh.top_radius = top
	mesh.height = height
	return mesh


func _build_crates() -> void:
	var oak := _material(Color("986a46"))
	var worn := _material(Color("ba9064"))
	var batten := _material(Color("d4ad77"))
	var webbing := _material(Color("29292a"))
	var buckle := _material(Color("bcc1b6"), 0.75)
	for row in 3:
		var z := (row - 1) * 0.92
		var height := 1.04 - row * 0.10
		for side in [-1, 1]:
			var x: float = side * 0.47
			for plank in 5:
				var wood := oak if (row + plank + side) % 3 == 0 else worn
				_box(Vector3(x, (plank + 0.5) * height / 5.0, z), Vector3(0.86, height / 5.0 - 0.006, 0.82), wood)
			for edge in [-1, 1]:
				_box(Vector3(x + edge * 0.36, height / 2.0, z), Vector3(0.085, height, 0.86), batten)
			_box(Vector3(x, height / 2.0, z + 0.422), Vector3(0.92, 0.075, 0.025), batten, side * 0.8)
			_box(Vector3(side * 0.914, height / 2.0, z), Vector3(0.024, height, 0.075), webbing)
		_box(Vector3(0, height + 0.012, z), Vector3(1.85, 0.024, 0.075), webbing)
		_box(Vector3(0.55, height + 0.035, z), Vector3(0.15, 0.035, 0.10), buckle)


func _build_servers() -> void:
	var steel := _material(Color("82939d"), 0.65)
	var graphite := _material(Color("29343d"), 0.5)
	var grille := _material(Color("101923"))
	var green := _material(Color("50ff97"), 0.0, 3.2)
	var amber := _material(Color("ff9f35"), 0.0, 3.5)
	var fan := _cylinder(0.19, 0.19, 0.024, 16)
	for side in [-1, 1]:
		var x: float = side * 0.46
		_box(Vector3(x, 0.90, 0), Vector3(0.84, 1.80, 1.18), steel)
		_box(Vector3(x, 0.90, 0.59), Vector3(0.76, 1.70, 0.04), grille)
		for bay in 9:
			var y := 0.17 + bay * 0.18
			_box(Vector3(x, y, 0.62), Vector3(0.70, 0.15, 0.04), graphite)
			for slot in 3:
				_box(Vector3(x - 0.10, y + (slot - 1) * 0.035, 0.645), Vector3(0.40, 0.014, 0.012), grille)
			var led := amber if (bay + side) % 4 == 0 else green
			_box(Vector3(x + 0.24, y, 0.65), Vector3(0.13, 0.032, 0.024), led)
		for z in [-0.26, 0.26]:
			_place(fan, Vector3(x, 1.81, z), grille)
			for blade in 5:
				_box(Vector3(x + (blade - 2) * 0.055, 1.83, z), Vector3(0.018, 0.012, 0.30), steel)


func _build_parts() -> void:
	var steel := _material(Color("98a7ae"), 0.78)
	var rubber := _material(Color("202328"))
	var tread := _material(Color("383d41"))
	var tarp := _material(Color("466f6b"))
	var tie := _material(Color("cb783c"))
	var pipe := _cylinder(0.145, 0.145, 2.56)
	var bore := _cylinder(0.115, 0.115, 0.01)
	var along_bed := Basis(Vector3.RIGHT, PI / 2.0)
	for layer in 3:
		for column in (3 - layer):
			var x := 0.17 + layer * 0.15 + column * 0.30
			var y := 0.145 + layer * 0.255
			_place(pipe, Vector3(x, y, 0), steel, along_bed)
			_place(bore, Vector3(x, y, 1.28), rubber, along_bed)

	var tire := TorusMesh.new()
	tire.inner_radius = 0.19
	tire.outer_radius = 0.43
	tire.rings = 16
	tire.ring_segments = 8
	for z in [-0.56, 0.56]:
		var centre := Vector3(-0.49, 0.0, z)
		for layer in 4:
			var hub := centre + Vector3.UP * (0.12 + layer * 0.24)
			_place(tire, hub, rubber)
			for block in 16:
				var axes := Basis(Vector3.UP, block * TAU / 16.0)
				_place(_box_mesh, hub + axes.z * 0.416, tread, axes * Basis.from_scale(Vector3(0.12, 0.14, 0.038)))
		_box(centre + Vector3.UP * 0.97, Vector3(0.90, 0.024, 0.055), tie)
		for side in [-1, 1]:
			_box(centre + Vector3(side * 0.44, 0.48, 0), Vector3(0.02, 0.96, 0.055), tie)
	# A folded canvas over the forward half leaves the pipe mouths exposed.
	_box(Vector3(-0.48, 1.0, -0.62), Vector3(0.96, 0.045, 1.05), tarp)
	_box(Vector3(0.46, 0.84, -0.62), Vector3(0.99, 0.045, 1.05), tarp, -0.32)
	_box(Vector3(0.93, 0.49, -0.62), Vector3(0.045, 0.42, 1.05), tarp)


func _bough(batch: SurfaceTool, start: Vector3, tip: Vector3, width: Vector3, v: float) -> void:
	var normal := width.cross(tip - start).normalized()
	if normal.y < 0:
		normal = -normal
	batch.set_normal(normal)
	for corner: int in [0,1,2,2,1,3]:
		var end := corner >= 2
		var side := corner % 2
		batch.set_uv(Vector2(1.0 if end else 0.0, v + side * 0.5))
		batch.add_vertex((tip if end else start) + width * (side * 2 - 1))


func _build_trees() -> void:
	var bark := _material(Color("724d39"))
	var needles := _material(Color.WHITE)
	needles.albedo_texture = preload("res://assets/textures/nature/needles_spruce.png")
	needles.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	needles.alpha_scissor_threshold = 0.42
	needles.cull_mode = BaseMaterial3D.CULL_DISABLED
	needles.vertex_color_use_as_albedo = true
	var leaves := SurfaceTool.new()
	leaves.begin(Mesh.PRIMITIVE_TRIANGLES)
	leaves.set_material(needles)
	_batches[needles] = leaves
	var wire := _material(Color("1d382c"))
	var amber := _material(Color("ffb747"), 0.0, 5.0)
	var cyan := _material(Color("6eeaff"), 0.0, 4.0)
	var red := _material(Color("ff3825"), 0.0, 4.0)
	var bulb := SphereMesh.new()
	bulb.radius = 0.026
	bulb.height = 0.052
	bulb.radial_segments = 10
	bulb.rings = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 20331231
	var bases := [Vector3(-0.48,0,-0.44), Vector3(0.48,0,-0.44), Vector3(0,0,0.52)]
	for tree in bases.size():
		var foot: Vector3 = bases[tree]
		var height := 2.5 - tree * 0.22
		_place(_cylinder(0.068,0.009,height,16), foot + Vector3.UP*height*0.5, bark)
		for tier in 19:
			var u := tier / 18.0
			var radius: float = 0.49 * pow(1.0-u,0.77) + 0.045
			var count := 14 - tier / 3
			for i in count:
				var angle := TAU*i/count + tier*2.4 + rng.randf_range(-0.13,0.13)
				var radial := Vector3(cos(angle),0,sin(angle))
				var side := radial.cross(Vector3.UP)
				var start := foot + Vector3.UP*(lerpf(0.44,height-0.09,u) + rng.randf_range(-0.035,0.035))
				var tip := start + radial*radius*rng.randf_range(0.86,1.08) + Vector3.UP*lerpf(-0.19,0.13,u)
				var width := 0.32*radius + 0.028
				var shade := rng.randf_range(0.67,1.0)
				leaves.set_color(Color(shade,shade,shade))
				var v := 0.0 if rng.randf() < 0.30 else 0.5
				_bough(leaves,start,tip,side*width,v)
				_bough(leaves,start,tip,(side*0.28+Vector3.UP)*width*0.85,0.5)
				for signum: int in [-1,1]:
					var twig := tip.lerp(start,0.17) + side*width*signum*0.66 + Vector3.UP*0.047
					_bough(leaves,start.lerp(tip,0.37),twig,(side+Vector3.UP*signum*0.58)*width*0.48,v)
		var last := Vector3.ZERO
		for i in 121:
			var u := i/120.0
			var angle := u*TAU*4.5 + tree
			var radius: float = 0.48*pow(1.0-u,0.77)+0.085
			var pos := foot + Vector3(cos(angle)*radius,lerpf(0.38,height-0.19,u)+0.035*sin(angle*3),sin(angle)*radius)
			if i > 0:
				var axis := pos-last
				_place(_box_mesh,(last+pos)*0.5,wire,Basis.looking_at(axis)*Basis.from_scale(Vector3(0.008,0.008,axis.length()+0.002)))
			if i%3 == 0:
				_place(bulb,pos,[amber,cyan,amber,red][(i/3+tree)%4])
			last = pos
	leaves.index()


func _build_water() -> void:
	var plastic := _material(Color("4fa3d8"), 0.15)
	var cap := _material(Color("2b6a96"))
	var pallet := _material(Color("8a6a45"))
	var bottle := _cylinder(0.085, 0.068, 0.40, 10)
	for pal in 2:
		var z := (pal - 0.5) * 0.95
		_box(Vector3(0, 0.025, z), Vector3(1.72, 0.05, 0.82), pallet)
		for row in 5:
			var x := (row - 2) * 0.34
			for col in 4:
				var bottle_z := z + (col - 1.5) * 0.19
				_place(bottle, Vector3(x, 0.25, bottle_z), plastic)
				_box(Vector3(x, 0.47, bottle_z), Vector3(0.052, 0.045, 0.052), cap)


func _build_tires() -> void:
	var rubber := _material(Color("1c1e23"))
	var tread := _material(Color("3a3e46"))
	var strap := _material(Color("8a929c"), 0.3)
	var tire := TorusMesh.new()
	tire.inner_radius = 0.14
	tire.outer_radius = 0.30
	tire.rings = 14
	tire.ring_segments = 8
	for column in 3:
		var x := (column - 1) * 0.62
		for layer in 4:
			var y := 0.10 + layer * 0.22
			_place(tire, Vector3(x, y, 0), rubber)
			for block in 8:
				var axes := Basis(Vector3.UP, block * TAU / 8.0)
				_place(_box_mesh, Vector3(x, y, 0) + axes.z * 0.28, tread, axes * Basis.from_scale(Vector3(0.10, 0.12, 0.030)))
		_box(Vector3(x, 0.10 + 4 * 0.22 + 0.02, 0), Vector3(0.60, 0.03, 0.60), strap)


func _build_discs() -> void:
	var carton := _material(Color("9c7447"))
	var flap := _material(Color("6e5432"))
	var label := _material(Color("c74f4f"))
	var label_alt := _material(Color("4f7ec7"))
	var silver := _material(Color("c2c7ce"), 0.9)
	var disc := _cylinder(0.13, 0.13, 0.012, 18)
	for row in 2:
		var z := (row - 0.5) * 0.92
		for col in 3:
			var x := (col - 1) * 0.62
			_box(Vector3(x, 0.36, z), Vector3(0.56, 0.72, 0.42), carton)
			_box(Vector3(x, 0.36 + 0.14, z), Vector3(0.56, 0.18, 0.43), label if (row + col) % 2 == 0 else label_alt)
			_box(Vector3(x, 0.36 + 0.30, z), Vector3(0.56, 0.04, 0.43), flap)
	_box(Vector3(0, 0.10, 0.60), Vector3(0.50, 0.10, 0.34), carton)
	for d in 10:
		_place(disc, Vector3(0, 0.16 + d * 0.013, 0.60), silver)


func _build_fans() -> void:
	var cabinet := _material(Color("2b353e"))
	var grille := _material(Color("10161c"))
	var blade := _material(Color("97a5b1"), 0.4)
	var hub := _material(Color("1c232a"))
	var ring := _material(Color("687681"), 0.5)
	for side in [-1, 1]:
		var x: float = side * 0.46
		_box(Vector3(x, 0.60, 0), Vector3(0.82, 1.20, 1.10), cabinet)
		_box(Vector3(x, 0.60, 0), Vector3(0.70, 1.08, 0.96), grille)
		for slot in 3:
			var z := (slot - 1) * 0.32
			var centre := Vector3(x, 1.24, z)
			_place(_cylinder(0.26, 0.26, 0.05, 18), centre, ring)
			for blade_i in 5:
				var axes := Basis(Vector3.UP, blade_i * TAU / 5.0)
				_place(_box_mesh, centre + axes.x * 0.12, blade, axes * Basis.from_scale(Vector3(0.12, 0.016, 0.20)))
			_place(_cylinder(0.045, 0.045, 0.06, 10), centre, hub)


func _build_frames() -> void:
	var steel := _material(Color("7e8b94"), 0.7)
	var brace := _material(Color("5a6770"), 0.65)
	var t := 0.085
	for frame in 3:
		var z := (frame - 1) * 0.60
		var width := 1.62 - frame * 0.12
		var height := 1.26 - frame * 0.10
		_box(Vector3(-width / 2.0 + t / 2.0, height / 2.0, z), Vector3(t, height, t), steel)
		_box(Vector3(width / 2.0 - t / 2.0, height / 2.0, z), Vector3(t, height, t), steel)
		_box(Vector3(0, height / 2.0 + t / 2.0, z), Vector3(width, t, t), steel)
		_box(Vector3(0, height / 2.0 - t / 2.0, z), Vector3(width, t, t), steel)
		_box(Vector3(0, height / 2.0, z), Vector3(t, height * 0.8, t), brace, 0.55)


func _build_antenna() -> void:
	var dish := _material(Color("c3c8cc"), 0.8)
	var strut := _material(Color("8d959c"), 0.7)
	var feed := _material(Color("3a4148"))
	var mount := _material(Color("565f66"))
	_place(_cylinder(0.34, 0.54, 0.14, 26), Vector3(-0.40, 0.09, 0.05), dish)
	_place(_cylinder(0.055, 0.015, 0.26, 10), Vector3(-0.40, 0.27, 0.05), feed)
	for arm in 3:
		var angle := TAU * arm / 3.0
		var radial := Vector3(cos(angle), 0.0, sin(angle))
		var axes := Basis(Vector3.UP, angle)
		_place(_box_mesh, Vector3(-0.40, 0.22, 0.05) + radial * 0.18, strut, axes * Basis.from_scale(Vector3(0.18, 0.018, 0.018)))
	_box(Vector3(0.38, 0.10, -0.20), Vector3(1.30, 0.07, 0.07), strut)
	_box(Vector3(0.38, 0.10, 0.0), Vector3(1.20, 0.06, 0.06), strut)
	_box(Vector3(0.38, 0.10, 0.20), Vector3(1.10, 0.06, 0.06), strut)
	_box(Vector3(-0.40, 0.03, 0.05), Vector3(0.14, 0.06, 0.14), mount)


func _build_transformer() -> void:
	_transformer(Vector3.ZERO, false)


func _transformer(center: Vector3, with_straps: bool) -> void:
	var tank := _material(Color("5d7a55"))
	var fin := _material(Color("486245"))
	var bushing := _material(Color("d8d3c5"))
	var terminal := _material(Color("6b6f74"), 0.5)
	var base := _material(Color("3d4038"))
	_box(center + Vector3(0, 0.06, 0), Vector3(1.24, 0.12, 0.86), base)
	_box(center + Vector3(0, 0.62, 0), Vector3(1.16, 1.00, 0.80), tank)
	for side in [-1, 1]:
		for rib in 7:
			var z := (rib - 3) * 0.10
			_box(center + Vector3(side * 0.60, 0.62, z), Vector3(0.045, 0.92, 0.06), fin)
	for x in [-0.34, 0.0, 0.34]:
		_place(_cylinder(0.055, 0.075, 0.24, 12), center + Vector3(x, 1.20, -0.10), bushing)
		_place(_cylinder(0.03, 0.03, 0.06, 8), center + Vector3(x, 1.33, -0.10), terminal)
	if with_straps:
		var strap := _material(Color("d98a2b"))
		var buckle := _material(Color("9aa0a6"), 0.7)
		for sx in [-0.42, 0.42]:
			_box(center + Vector3(sx, 1.13, 0.0), Vector3(0.07, 0.035, 0.82), strap)
			_box(center + Vector3(sx, 0.56, 0.41), Vector3(0.07, 1.12, 0.035), strap)
			_box(center + Vector3(sx, 0.56, -0.41), Vector3(0.07, 1.12, 0.035), strap)
			_box(center + Vector3(sx, 1.15, 0.26), Vector3(0.09, 0.06, 0.12), buckle)


func _build_festive() -> void:
	_build_trees()
	_build_festive_arches()
	_transformer(Vector3(0, 0, 2.15), true)
	_build_festive_star()


func _build_festive_arches() -> void:
	var white := _material(Color("f4efe6"))
	var red := _material(Color("c9353b"))
	for side in [-1, 1]:
		_candy_arch(Vector3(side * 0.69, 0, 1.35), 0.37, 1.25, 0.060, white, red)


func _candy_arch(base: Vector3, half_width: float, leg_height: float, tube: float, white: StandardMaterial3D, red: StandardMaterial3D) -> void:
	var leg := _cylinder(tube, tube, leg_height, 12)
	var ring := _cylinder(tube * 1.18, tube * 1.18, 0.07, 12)
	var segment := _cylinder(tube, tube, 0.10, 12)
	for sx in [-1, 1]:
		var x: float = base.x + sx * half_width
		_place(leg, Vector3(x, leg_height / 2.0, base.z), white)
		for stripe in 5:
			_place(ring, Vector3(x, 0.15 + stripe * 0.245, base.z), red)
	var segments := 16
	for i in segments:
		var mid := PI * (i + 0.5) / segments
		var dir := Vector3(cos(mid), sin(mid), 0)
		var pos := Vector3(base.x, leg_height, base.z) + dir * half_width
		_place(segment, pos, red if i % 2 == 0 else white, Basis(Vector3.BACK, mid))


func _build_festive_star() -> void:
	var star_gold := _material(Color("ffd24a"), 0.3, 3.0)
	var star := SurfaceTool.new()
	star.begin(Mesh.PRIMITIVE_TRIANGLES)
	star.set_material(star_gold)
	_batches[star_gold] = star
	var center := Vector3(-0.48, 2.60, -0.44)
	for i in 10:
		var angle := i * PI / 5.0
		var next := (i + 1) * PI / 5.0
		var a := center + Vector3(sin(angle), cos(angle), 0) * (0.145 if i % 2 == 0 else 0.065)
		var b := center + Vector3(sin(next), cos(next), 0) * (0.065 if i % 2 == 0 else 0.145)
		for point: Vector3 in [center + Vector3.BACK * 0.05, a, b, center + Vector3.FORWARD * 0.05, b, a]:
			star.add_vertex(point)
	star.generate_normals()
