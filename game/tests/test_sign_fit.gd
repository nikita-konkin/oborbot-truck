extends SceneTree
## Regression for in-world sign lettering overflowing its backing.
##
## Exercises the reusable SignLabelFit against the real tunnel and fascia
## captions, then rebuilds RoadInfrastructure on a lightweight world and checks
## every generated sign face stays inside its board and reads one-sided.

const SignLabelFit := preload("res://scripts/sign_label_fit.gd")

const TUNNEL := "ТОННЕЛЬ С-1 · ГАБАРИТ 5.4 М\nВКЛЮЧИ БЛИЖНИЙ СВЕТ"
const TUNNEL_BOARD := Vector2(4.4, 1.45)
const TUNNEL_PAD := Vector2(0.3, 0.18)
const FASCIA := "ЗЕЛЕНОГОРСК · БАЗА МАКСИМА"
const FASCIA_BOARD := Vector2(11.0, 1.05)
const FASCIA_PAD := Vector2(0.35, 0.16)

var _failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _helper()
	_other_boards()
	var world := WorldBuilder.new()
	world._rng.seed = 2033
	world.load_data()
	var infra := RoadInfrastructure.new()
	root.add_child(infra)
	infra.build_all(world)
	await process_frame
	_infra(infra)
	world.free()
	print("SignFit failures ", _failures)
	quit(1 if _failures else 0)


func _other_boards() -> void:
	var checkpoint := CityPerimeter.new()
	root.add_child(checkpoint)
	var holder := Node3D.new()
	checkpoint.add_child(holder)
	checkpoint._plate(holder, CityPerimeter.SIGN, Vector3(0, 7.08, 0.8), 0.0088, Vector2(7.0, 2.0))
	_check(SignLabelFit.measure(holder.get_child(0)).x <= 6.7, "Checkpoint caption exceeds the portal")
	checkpoint.queue_free()


func _helper() -> void:
	var holder := Node3D.new()
	root.add_child(holder)
	var front := SignLabelFit.mount(holder, Vector3.ZERO, TUNNEL, TUNNEL_BOARD, TUNNEL_PAD, 44, 0.0085, 5, Color("f6fbff"), Color("071524"), false, false, 0.0)
	var back := SignLabelFit.mount(holder, Vector3.ZERO, TUNNEL, TUNNEL_BOARD, TUNNEL_PAD, 44, 0.0085, 5, Color("f6fbff"), Color("071524"), true, false, 0.0)
	var span := SignLabelFit.measure(front)
	_check(span.x > 0.0 and span.y > 0.0, "sign text did not measure")
	_check(span.x <= TUNNEL_BOARD.x - TUNNEL_PAD.x * 2.0 + 0.002, "tunnel sign overflows its width")
	_check(span.y <= TUNNEL_BOARD.y - TUNNEL_PAD.y * 2.0 + 0.002, "tunnel sign overflows its height")
	_check(not front.double_sided and not back.double_sided, "sign faces bleed through each other")
	_check(is_equal_approx(back.rotation.y, PI) and is_equal_approx(front.rotation.y, 0.0), "back face is not mirrored")
	_check(front.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "road sign face drifts with the camera")
	var fascia := SignLabelFit.mount(holder, Vector3.ZERO, FASCIA, FASCIA_BOARD, FASCIA_PAD, 54, 0.0095, 5, Color("fff2cc"), Color("0a1420"), false, true, 0.0)
	var fascia_span := SignLabelFit.measure(fascia)
	_check(fascia_span.x <= FASCIA_BOARD.x - FASCIA_PAD.x * 2.0 + 0.002, "fascia sign overflows its width")
	_check(fascia_span.y <= FASCIA_BOARD.y - FASCIA_PAD.y * 2.0 + 0.002, "fascia sign overflows its height")
	await process_frame
	var rendered: Vector2 = SignLabelFit.rendered(front)
	_check(rendered.x <= TUNNEL_BOARD.x - TUNNEL_PAD.x * 2.0 + 0.002, "rendered tunnel sign overflows its width")
	_check(rendered.y <= TUNNEL_BOARD.y - TUNNEL_PAD.y * 2.0 + 0.002, "rendered tunnel sign overflows its height")


func _infra(infra: RoadInfrastructure) -> void:
	var tunnel := infra.get_node_or_null("RoadSignposts/Sign_tunnel_s1")
	_check(tunnel != null, "tunnel signpost was not built")
	if tunnel == null:
		return
	var boards := infra.get_node("RoadSignposts")
	var faces := boards.find_children("*", "Label3D", true, false)
	_check(faces.size() == boards.get_child_count() * 2, "tunnel signpost lost a face")
	for face: Label3D in faces:
		_check(not face.double_sided, "generated face bleeds through")
		var rendered: Vector2 = SignLabelFit.measure(face)
		_check(rendered.x <= TUNNEL_BOARD.x - TUNNEL_PAD.x * 2.0 + 0.002, "generated face overflows width")
		_check(rendered.y <= TUNNEL_BOARD.y - TUNNEL_PAD.y * 2.0 + 0.002, "generated face overflows height")
	var shed_labels := infra.find_children("*", "Label3D", true, false)
	_check(shed_labels.size() > faces.size(), "loading-bay fascia labels missing")
	for label: Label3D in shed_labels:
		if not boards.is_ancestor_of(label):
			var size := SignLabelFit.measure(label)
			_check(size.x <= 10.302 and size.y <= 0.732 and label.billboard == BaseMaterial3D.BILLBOARD_DISABLED, "A loading label leaves the board")


func _check(good: bool, complaint: String) -> void:
	if not good:
		printerr(complaint)
		_failures += 1
