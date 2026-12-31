extends Node3D
## Unmanned stations retain the roadside refuelling point and approach.

const REACH_M := 20.0


func _init(world: WorldBuilder, poi: Dictionary) -> void:
	name = "FuelPost"
	transform = Station.grade(world, Vector3(poi.x, 0, poi.z), poi.yaw)
	var pump := "pump_modern" if poi.id in ["kronstadt_azs", "bronka_azs"] else "pump_soviet"
	add_child(ServiceModel.new(world, "canopy", Transform3D.IDENTITY))
	for side in [-1, 1]:
		add_child(ServiceModel.new(world, pump, Transform3D(Basis(Vector3.UP, -side * PI / 2), Vector3(side * 4, 0, 0))))
	for item in [["kiosk", 0, -9], ["price_stele", -9, 0], ["toilet", 5.6, -10]]:
		var site := transform * Vector3(item[1], 0, item[2])
		var pose := transform.affine_inverse() * Station.grade(world, site, poi.yaw)
		add_child(ServiceModel.new(world, item[0], pose))
	world._winter_lamp(self, Vector3(0, 5.25, 1.8), Color("fff1d2"))
	var sign := Label3D.new()
	sign.text = poi.name.to_upper()
	sign.font_size = 56
	sign.pixel_size = 0.016
	sign.modulate = Color(1.0, 0.84, 0.46)
	sign.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sign.position = Vector3(0, 8.25, 4.9)
	add_child(sign)
