class_name ServiceBay
extends Node3D
## Furnishes the open depot bays and the wall space around Mikha's old bench.

func garage(world: WorldBuilder) -> void:
	position.y = 0.3825
	_panel(Vector3(0, 4.12, 0), Vector3(9.2, 0.08, 6.1))
	_fit(world, "workbench_a", -4, -0.65, PI / 2)
	_fit(world, "shelving_a", -4.1, 1.4, PI / 2)
	_fit(world, "tool_cabinet_a", -2.05, -2.49)
	_fit(world, "shelving_b", 4.1, -0.45, -PI / 2)
	_fit(world, "workbench_b", 3.93, 1.65, -PI / 2)
	_fit(world, "tool_cabinet_b", 2.34, 2.45, PI)
	_fit(world, "tyre_machine", 2, -1.32)
	_fit(world, "welder", 3.05, -0.52)
	_fit(world, "jack", 3.12, 0.92)


func depot(world: WorldBuilder, pose: Transform3D, lamps: Lanterns) -> void:
	transform = pose.translated_local(Vector3.UP * 0.31)
	_panel(Vector3(0, 1.65, -2.25), Vector3(6.6, 3.3, 0.14))
	world._place_collider_box(self, Vector3(0, 1.65, -2.25), Vector3(6.6, 3.3, 0.14))
	_fit(world, "beam_crane", 0, 2.6)
	_fit(world, "workbench_a", -1.9, -1.6)
	_fit(world, "shelving_b", 0.2, -1.6)
	_fit(world, "tyre_machine", 2, -1.2)
	for z in [-1, 3]:
		lamps.heads.append(pose * Vector3(0, 6.78, z))


func _fit(world: WorldBuilder, model: String, x: float, z: float, yaw := 0.0) -> void:
	add_child(ServiceModel.new(world, model, Transform3D(Basis(Vector3.UP, yaw), Vector3(x, 0, z)), true))


func _panel(at: Vector3, size: Vector3) -> void:
	var panel := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = size
	panel.mesh = sheet
	panel.material_override = Surfaces.named("steel")
	panel.position = at
	panel.visibility_range_end = 115
	add_child(panel)
