class_name DriverSeat
extends RefCounted
## Seats Mikha from the ZIL crew model in any cab: hips on the cushion, boots
## on the floor and both fists closed around the rim or the handlebar grips.

const CREW_PATH := "res://assets/models/drandulet_with_crew.glb"
const CREW_SCALE := 0.84
const CREW_RIM := 0.205
const CREW_GRIP_ANGLE := deg_to_rad(10.0)
const RIM_TUBE := 0.018
const EYE_FROM_HEAD := Vector3(0.0, 0.0705, 0.087)
const DEFAULT := {"hips": Vector3(0.0, -0.325, 0.35), "feet": Vector3(0.13, -0.57, -0.18), "scale": 0.9, "lean": 5.0, "knees": 0.15, "aside": 0.0}
const SEATS := {
	1: {"hips": Vector3(0.0, -0.33, 0.40), "feet": Vector3(0.13, -0.54, 0.19), "scale": 0.88, "lean": 0.0},
	2: {"hips": Vector3(0.0, -0.265, 0.31), "feet": Vector3(0.16, -0.57, -0.14), "scale": 0.88, "lean": 4.0, "knees": 0.45},
	3: {"hips": Vector3(0.0, -0.31, 0.28), "feet": Vector3(0.16, -0.52, -0.17), "scale": 0.88, "lean": 3.0, "knees": 0.45},
	4: {"hips": Vector3(0.0, -0.325, 0.32), "feet": Vector3(0.13, -0.66, -0.12)},
	5: {"hips": Vector3(0.0, -0.25, 0.285), "feet": Vector3(0.10, -0.44, -0.24), "scale": 0.86, "knees": 0.45, "aside": 0.09},
	6: {"hips": Vector3(0.0, -0.255, 0.32), "feet": Vector3(0.16, -0.56, -0.17), "scale": 0.88, "knees": 0.45},
	7: {"feet": Vector3(0.13, -0.575, -0.12), "scale": 0.86},
	9: {"feet": Vector3(0.13, -0.26, -0.35), "knees": 0.64},
	10: {"feet": Vector3(0.13, -0.55, -0.18)},
	11: {"feet": Vector3(0.14, -0.46, -0.23), "knees": 0.3},
	12: {"feet": Vector3(0.14, -0.39, -0.28), "knees": 0.3},
	16: {"feet": Vector3(0.14, -0.42, -0.28), "knees": 0.3},
	20: {"hips": Vector3(0.0, -0.32, 0.24), "feet": Vector3(0.14, -0.57, -0.14), "lean": 4.0, "scale": 0.84},
	21: {"scale": 0.86},
}
const HANDLEBAR_GRIP := Vector3(0.345, 0.114, 0.120)
const HANDLEBAR_AXIS := Vector3(0.126, -0.012, 0.066)
const HANDLEBAR_PALM := Vector3(0.0, 0.5, 1.0)

static var _crew: PackedScene
static var _hands: Dictionary = {}


static func prepare() -> void:
	if _crew != null:
		return
	var truck: Node3D = (load(CREW_PATH) as PackedScene).instantiate()
	var mikha: Node3D = truck.get_node("Michael")
	var wheel: Node3D = truck.get_node("SteeringWheel")
	var sk: Skeleton3D = mikha.find_children("*", "Skeleton3D", true, false)[0]
	var skeleton_to_wheel := wheel.transform.affine_inverse() * mikha.transform * sk.transform
	for side: float in [-1.0, 1.0]:
		var hand := skeleton_to_wheel * sk.get_bone_global_pose(sk.find_bone("Hand" + _suffix(side)))
		_hands[side] = _rim_frame(side, CREW_RIM).affine_inverse() * hand.orthonormalized()
	for part in mikha.find_children("*", "", true, false):
		part.owner = mikha
	_crew = PackedScene.new()
	_crew.pack(mikha)
	truck.free()


static func seat(visual: Node3D, index: int, wheel: Node3D) -> Node3D:
	prepare()
	var place: Dictionary = DEFAULT.merged(SEATS.get(index, {}), true)
	var mikha: Node3D = _crew.instantiate()
	mikha.name = "Michael"
	visual.add_child(mikha)
	var sk: Skeleton3D = mikha.find_children("*", "Skeleton3D", true, false)[0]
	var hips := sk.find_bone("Hips")
	var size: float = place.scale
	mikha.basis = Basis(Vector3.UP, PI).scaled(Vector3.ONE * size)
	mikha.position = wheel.position + place.hips - mikha.basis * sk.get_bone_global_pose(hips).origin
	_turn(sk, hips, Basis(Vector3.RIGHT, -deg_to_rad(place.lean)) * sk.get_bone_global_pose(hips).basis)
	var to_skeleton := mikha.transform.affine_inverse()
	for side: float in [-1.0, 1.0]:
		var ext := _suffix(side)
		var foot := sk.find_bone("Foot" + ext)
		var sole := sk.get_bone_global_rest(foot).basis
		var ankle: Vector3 = wheel.position + Vector3(side * place.feet.x + place.aside, place.feet.y, place.feet.z)
		reach(sk, sk.find_bone("Thigh" + ext), sk.find_bone("Shin" + ext), foot, to_skeleton * ankle, Vector3(-place.knees * side, 1.0, 0.3))
		_turn(sk, foot, sole)
		var frame := _bar_frame(side) if wheel.name == "Handlebar" else _rim_frame(side, _rim_radius(wheel))
		var grip: Transform3D = _hands[side]
		grip.origin *= size / CREW_SCALE
		grip = to_skeleton * wheel.transform * frame * grip
		var hand := sk.find_bone("Hand" + ext)
		reach(sk, sk.find_bone("UpperArm" + ext), sk.find_bone("Forearm" + ext), hand, grip.origin, elbow_pole(side))
		_turn(sk, hand, grip.basis)
	return mikha


static func eye(sk: Skeleton3D, to_visual: Transform3D) -> Vector3:
	return to_visual * (sk.get_bone_global_pose(sk.find_bone("Head")).origin + EYE_FROM_HEAD)


static func elbow_pole(side: float) -> Vector3:
	return Vector3(-0.82 * side, -0.58, -0.25)


static func reach(sk: Skeleton3D, upper: int, lower: int, tip: int, target: Vector3, pole: Vector3) -> void:
	var root := sk.get_bone_global_pose(upper).origin
	var joint := sk.get_bone_global_pose(lower).origin
	var long := root.distance_to(joint)
	var short := joint.distance_to(sk.get_bone_global_pose(tip).origin)
	var ray := target - root
	if ray.length() < 0.001:
		return
	var dir := ray.normalized()
	var span := clampf(ray.length(), absf(long - short) + 0.02, (long + short) * 0.985)
	var along := clampf((long * long + span * span - short * short) / (2.0 * long * span), -1.0, 1.0)
	var bend := pole - dir * pole.dot(dir)
	if bend.length_squared() < 0.001:
		bend = Vector3.DOWN - dir * Vector3.DOWN.dot(dir)
	var knee := root + long * (dir * along + bend.normalized() * sqrt(1.0 - along * along))
	_aim(sk, upper, lower, knee)
	_aim(sk, lower, tip, root + dir * span)


static func grasp(sk: Skeleton3D, hand: int, frame: Basis, firmness: float) -> void:
	var loose := sk.get_bone_pose_rotation(hand)
	_turn(sk, hand, frame)
	sk.set_bone_pose_rotation(hand, loose.slerp(sk.get_bone_pose_rotation(hand), firmness))


static func _aim(sk: Skeleton3D, bone: int, child: int, point: Vector3) -> void:
	var pose := sk.get_bone_global_pose(bone)
	var from := (sk.get_bone_global_pose(child).origin - pose.origin).normalized()
	_turn(sk, bone, Basis(Quaternion(from, (point - pose.origin).normalized())) * pose.basis)


static func _turn(sk: Skeleton3D, bone: int, basis: Basis) -> void:
	var parent := sk.get_bone_parent(bone)
	var above := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(bone, (above.inverse() * basis.orthonormalized()).get_rotation_quaternion())


static func _suffix(side: float) -> String:
	return ".L" if side < 0.0 else ".R"


static func _rim_radius(wheel: Node3D) -> float:
	return (wheel as MeshInstance3D).mesh.get_aabb().size.x * 0.5 - RIM_TUBE


static func _rim_frame(side: float, radius: float) -> Transform3D:
	var out := Vector3(side * cos(CREW_GRIP_ANGLE), 0.0, -sin(CREW_GRIP_ANGLE))
	var up := Vector3(-side * sin(CREW_GRIP_ANGLE), 0.0, -cos(CREW_GRIP_ANGLE))
	return Transform3D(Basis(out, up, side * out.cross(up)), out * radius)


static func _bar_frame(side: float) -> Transform3D:
	var mirror := Vector3(side, 1.0, 1.0)
	var inward := -(HANDLEBAR_AXIS * mirror).normalized()
	var palm := (HANDLEBAR_PALM - inward * HANDLEBAR_PALM.dot(inward)).normalized()
	return Transform3D(Basis(palm, inward, side * palm.cross(inward)), HANDLEBAR_GRIP * mirror)
