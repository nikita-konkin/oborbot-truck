class_name ServiceModel
extends Node3D
## Pairs a service fixture with its distant silhouette and local collision.

func _init(world: WorldBuilder, model: String, pose: Transform3D, indoor := false) -> void:
	name = model
	transform = pose
	if model == "price_stele":
		_tariffs()
	var folder := "workshop" if indoor else "station"
	var near := MeshInstance3D.new()
	near.name = model + "_detail"
	near.mesh = PropBatch.shape(folder, model)
	near.visibility_range_end = 65 if indoor else 145
	add_child(near)
	var bounds := near.mesh.get_aabb()
	var far := MeshInstance3D.new()
	far.name = model + "_distant"
	far.mesh = PropBatch.shape(folder, model + "_far")
	far.custom_aabb = bounds
	far.visibility_range_begin = near.visibility_range_end
	far.visibility_range_end = 115 if indoor else (1600 if bounds.size.y > 4 else 380)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(far)
	if model == "canopy":
		for x in [-4.7, 4.7]:
			for z in [-2.3, 2.3]:
				world._place_collider_box(self, Vector3(x, 2.7, z), Vector3(0.96, 5.4, 0.96))
		world._place_collider_box(self, Vector3(0, 6, 0), Vector3(15, 1.2, 9.6))
	elif model == "beam_crane":
		for x in [-4, 4]:
			for z in [-1.45, 1.45]:
				world._place_collider_box(self, Vector3(x, 2, z), Vector3(0.44, 4, 0.44))
		world._place_collider_box(self, Vector3(0, 4.4, 0), Vector3(8, 0.9, 0.6))
		world._place_collider_box(self, Vector3(-0.85, 3, 0), Vector3(0.54, 2.1, 0.4))
	else:
		world._place_collider_box(self, bounds.get_center(), bounds.size)


func _tariffs() -> void:
	var rates := ["%.2f" % EconomyState.NIGHT_RATE, "%.2f" % EconomyState.DAY_RATE]
	for side in [-1, 1]:
		for i in 4:
			var price := Label3D.new()
			price.text = ["00", "07", "12", "18"][i] + "   " + rates[0 if i == 0 else 1]
			price.font_size = 48
			price.pixel_size = 0.0058
			price.position = Vector3(0, 1.18 + i * 0.72, side * 0.245)
			price.rotation.y = PI if side < 0 else 0
			price.modulate = Color("ffa954") if i else Color("85e6ed")
			price.visibility_range_end = 65
			add_child(price)
			price.double_sided = false
			preload("res://scripts/sign_label_fit.gd").fit(price, Vector2(1.38, 0.56), Vector2(0.09, 0.05), price.pixel_size)
