extends RefCounted
## The straight section of the south dam carries the road under the frozen channel.

const CENTER := Vector3(-4622.95, 0, 4285.57)
const AXIS := Vector3(-0.194, 0, 0.981)
const HALF := 90.0
const WIDTH := 7.5
const CUT := 285.0
const CHANNEL := 63.0
const FLOOR := -8.5

var frame := Transform3D(Basis.looking_at(-AXIS), CENTER)
var _inverse := frame.affine_inverse()


func grade(world: WorldBuilder) -> void:
	var size := world.terrain_grid_size
	var cell := Vector2(world.terrain_x_max - world.terrain_x_min, world.terrain_z_max - world.terrain_z_min) / (size - 1)
	for row in size:
		var z := world.terrain_z_min + row * cell.y
		if absf(z - CENTER.z) > 350:
			continue
		for col in size:
			var point := _inverse * Vector3(world.terrain_x_min + col * cell.x, 0, z)
			if absf(point.x) > cell.length() + WIDTH or absf(point.z) > CUT:
				continue
			var ramp := maxf(0.0, absf(point.z) - HALF - 5.0)
			var rise := ramp * ramp / 200.0 if ramp < 100.0 else ramp - 50.0
			world.heights[row * size + col] = FLOOR + rise * 0.074


func below(x: float, z: float) -> bool:
	if absf(x - CENTER.x) > 70 or absf(z - CENTER.z) > CUT:
		return false
	var local := _inverse * Vector3(x, 0, z)
	return absf(local.x) < WIDTH + 2.0 and absf(local.z) < CUT


func ice(world: WorldBuilder, material: ShaderMaterial) -> void:
	var body := StaticBody3D.new()
	body.name = "IceExtensionCollider"
	body.transform = frame
	world.add_child(body)
	var span := world.interior.grow(2400.0)
	var bounds := Rect2()
	for i in 4:
		var corner := span.get_support(Vector2(1 if i & 1 else -1, 1 if i & 2 else -1))
		var local := _inverse * Vector3(corner.x, 0, corner.y)
		bounds = bounds.expand(Vector2(local.x, local.z))
	_slab(body, material, Rect2(-WIDTH, -CHANNEL, WIDTH * 2, CHANNEL * 2), "FrozenBayIce")
	_slab(body, material, Rect2(bounds.position.x, bounds.position.y, -WIDTH - bounds.position.x, bounds.size.y), "WestIce")
	_slab(body, material, Rect2(WIDTH, bounds.position.y, bounds.end.x - WIDTH, bounds.size.y), "EastIce")
	_slab(body, material, Rect2(-WIDTH, bounds.position.y, WIDTH * 2, -CUT - bounds.position.y), "NorthIce")
	_slab(body, material, Rect2(-WIDTH, CUT, WIDTH * 2, bounds.end.y - CUT), "SouthIce")


func _slab(body: StaticBody3D, material: ShaderMaterial, area: Rect2, title: String) -> void:
	var center := Vector3(area.get_center().x, WorldBuilder.ICE_LEVEL, area.get_center().y)
	var plane := PlaneMesh.new()
	plane.size = area.size
	plane.material = material
	var surface := MeshInstance3D.new()
	surface.name = title
	surface.mesh = plane
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	surface.transform = frame.translated_local(center)
	body.get_parent().add_child(surface)
	var shape := BoxShape3D.new()
	shape.size = Vector3(area.size.x, 1, area.size.y)
	var collider := CollisionShape3D.new()
	collider.shape = shape
	collider.position = center - Vector3.UP * 0.5
	body.add_child(collider)
