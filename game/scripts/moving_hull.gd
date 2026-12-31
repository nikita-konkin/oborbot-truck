class_name MovingHull
extends AnimatableBody3D
## Solid shell of a scripted vehicle, sized by its visible body.

const LAYER := 4
const CLEARANCE := 0.35


func _init(visual: Node3D) -> void:
	name = "Hull"
	sync_to_physics = false
	collision_layer = LAYER
	collision_mask = 0
	var bounds: AABB = preload("res://scripts/tuning_visuals.gd")._bounds(visual)
	var box := BoxShape3D.new()
	box.size = Vector3(minf(bounds.size.x, 2.6), maxf(bounds.size.y - CLEARANCE, 0.5), bounds.size.z)
	var shape := CollisionShape3D.new()
	shape.shape = box
	shape.position = bounds.get_center() + Vector3.UP * CLEARANCE * 0.5
	add_child(shape)
