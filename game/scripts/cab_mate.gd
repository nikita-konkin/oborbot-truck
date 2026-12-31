class_name CabMate
extends RefCounted
## Stands Oborbot on his pad at cab size and turns his screen to the driver.

const MODEL := preload("res://assets/models/oborbot.glb")
const SIZE := 0.8
const TURN := 0.75
const TURN_LIMIT := deg_to_rad(48.0)
const TIGHT := {
	6: {"shift": Vector3(0.0, 0.0, 0.055)},
	16: {"shift": Vector3(0.0, 0.0, 0.055), "size": 0.72},
	21: {"shift": Vector3(-0.10, 0.0, 0.055), "size": 0.66},
}


static func place(bot: Node3D, pad: Node3D, eye: Vector3, index: int) -> void:
	var fit: Dictionary = TIGHT.get(index, {})
	var gaze := eye - pad.position
	var yaw := clampf(atan2(gaze.x, gaze.z) * TURN, -TURN_LIMIT, TURN_LIMIT)
	bot.basis = Basis(Vector3.UP, yaw).scaled(Vector3.ONE * fit.get("size", SIZE))
	bot.position = fit.get("shift", Vector3.ZERO)
	if bot.get_parent() == pad.get_parent():
		bot.position += pad.position


static func bearing(pad: Node3D, eye: Vector3) -> float:
	var way := pad.position - eye
	return atan2(way.x, -way.z)
