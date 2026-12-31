extends SceneTree
## Checks that a distant card follows the cutoff and lean of its stand.


func _init() -> void:
	var forest := Forest.new()
	forest.plant(Vector3(61.5, 13.2, 28.7), 1.08)
	forest.lay()
	var stand := forest.find_child("Stand_*", false, false) as MultiMeshInstance3D
	var cards := forest.find_child("Backdrop_*", false, false) as MultiMeshInstance3D
	var sheet := cards.multimesh.mesh as QuadMesh
	var cutoff: float = sheet.material.get_shader_parameter("near")
	var model := stand.multimesh.buffer
	var card := cards.multimesh.buffer
	var trunk := cards.position + Vector3(card[3], card[7], card[11])
	var pivot := trunk + Vector3(card[13], card[14], card[15])
	var matched := (
		cutoff == stand.visibility_range_end
		and Vector3(card[1], card[5], card[9]).is_equal_approx(Vector3(model[1], model[5], model[9]))
		and pivot.is_equal_approx(stand.position + stand.multimesh.get_aabb().get_center())
	)
	forest.free()
	if not matched:
		printerr("A tree card does not match the stand cutoff and trunk direction")
	quit(0 if matched else 1)
