extends RefCounted
## Small hard-surface parts batched by finish. Coordinates in millimetres,
## XY in the fascia plane. Z points out of the panel towards the driver.
const FINISH := preload("res://scripts/cab_finish.gdshader")
const PAINT := 0
const METAL := 1
const FACE := 2
const POINTER := 3
const RIM := 4
const NAMES := ["Enamel", "Hardware", "Speedometer", "Pointer", "Rubber"]

var frame := Transform3D.IDENTITY
var _tools := {}


func _surface(slot: int, tint: Color) -> SurfaceTool:
	if not _tools.has(slot):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		st.set_smooth_group(-1)
		_tools[slot] = st
	var tool: SurfaceTool = _tools[slot]
	tool.set_color(tint)
	return tool


func finish() -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for slot in [RIM, PAINT, METAL, FACE, POINTER]:
		if not _tools.has(slot):
			continue
		var tool: SurfaceTool = _tools[slot]
		var mat := StandardMaterial3D.new()
		mat.resource_name = NAMES[slot]
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.metallic = 0.65 if slot == METAL else 0.04
		mat.roughness = 0.32 if slot == METAL else 0.57
		tool.set_material(mat)
		tool.generate_normals()
		tool.index()
		tool.commit(mesh)
	return mesh


static func finish_panel(panel: MeshInstance3D, enamel: bool) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FINISH
	mat.set_shader_parameter("enamel", enamel)
	panel.set_surface_override_material(0, mat)


func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	for point in [a, b, c, a, c, d]:
		st.add_vertex(point)


func _join(st: SurfaceTool, back: PackedVector3Array, front: PackedVector3Array) -> void:
	for i in front.size():
		var j := (i + 1) % front.size()
		_quad(st, back[i], back[j], front[j], front[i])


func _cap(st: SurfaceTool, ring: PackedVector3Array) -> void:
	for i in range(1, ring.size() - 1):
		st.add_vertex(ring[0])
		st.add_vertex(ring[i])
		st.add_vertex(ring[i + 1])


# The specified position is the center of the visible front, not the solid.
func block(x: float, y: float, z: float, w: float, h: float, depth: float, color: Color,
		corner := 2.0, slot := PAINT, angle := 0.0) -> void:
	var st := _surface(slot, color)
	var r := minf(corner, minf(w, h) * 0.45)
	var a := w * 0.5
	var b := h * 0.5
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	var lip := PackedVector3Array()
	var bevel := minf(r * 0.45, minf(depth * 0.5, 3.0))
	var center := frame * (Vector3(x,y,z) * 0.001)
	for p: Vector2 in [Vector2(-a+r,b),Vector2(a-r,b),Vector2(a,b-r),Vector2(a,-b+r),
			Vector2(a-r,-b),Vector2(-a+r,-b),Vector2(-a,-b+r),Vector2(-a,b-r)]:
		var q := p.rotated(angle)
		var inset := (p - p.sign() * bevel).rotated(angle)
		front.append(center + frame.basis * Vector3(inset.x, inset.y, 0) * 0.001)
		lip.append(center + frame.basis * Vector3(q.x, q.y, -bevel) * 0.001)
		back.append(center + frame.basis * Vector3(q.x, q.y, -depth) * 0.001)
	_join(st, back, lip)
	st.set_color(Color(color, 0.0))
	_join(st, lip, front)
	st.set_color(color)
	_cap(st, front)
	back.reverse()
	_cap(st, back)


func disc(x: float, y: float, z: float, radius: float, depth: float, color: Color, slot := PAINT, steps := 24) -> void:
	var st := _surface(slot, color)
	var front := PackedVector3Array()
	var back := PackedVector3Array()
	for i in steps:
		var p := Vector3(x + radius * cos(TAU*i/steps), y - radius * sin(TAU*i/steps), z)
		front.append(frame * (p * 0.001))
		back.append(frame * ((p - Vector3.BACK * depth) * 0.001))
	_join(st, back, front)
	_cap(st, front)
	back.reverse()
	_cap(st, back)


func dial(x: float, y: float, r: float, bezel: Color) -> void:
	disc(x, y, -2, r + 6, 24, bezel, METAL, 32)
	disc(x, y, -1, r + 2, 2, Color("151617"), PAINT, 32)
	var st := _surface(FACE, Color.WHITE)
	_quad(st, frame * (Vector3(x-r,y+r,0)*0.001), frame * (Vector3(x+r,y+r,0)*0.001),
			frame * (Vector3(x+r,y-r,0)*0.001), frame * (Vector3(x-r,y-r,0)*0.001))
	var needle := _surface(POINTER, Color.WHITE)
	_quad(needle, frame * (Vector3(x-1.3,y+r*0.87,2)*0.001), frame * (Vector3(x+1.3,y+r*0.87,2)*0.001),
			frame * (Vector3(x+2.3,y-7,2)*0.001), frame * (Vector3(x-2.3,y-7,2)*0.001))
	disc(x, y, 4, 5, 3, bezel, METAL, 12)


func hoop(radius: float, tube: float, color: Color, slot := RIM) -> void:
	var st := _surface(slot, color)
	var prev := PackedVector3Array()
	for i in 49:
		var a := TAU * i / 48.0
		var ring := PackedVector3Array()
		for j in 10:
			var b := TAU * j / 10.0
			var r := radius + tube * cos(b)
			ring.append(frame * (Vector3(r*cos(a),r*sin(a),tube*sin(b)) * 0.001))
		if i > 0:
			_join(st, prev, ring)
		prev = ring
