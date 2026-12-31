extends SceneTree
## Проверяет соответствие каждого двигателя имеющимся звуковым дорожкам.

func _init() -> void:
	var audio := AudioController.new()
	var profiles := TruckController.VEHICLES
	var seen := {}
	var failures := 0
	for index in TruckController.VEHICLES.size():
		audio.set_vehicle(index, true)
		if audio._vehicle_index != index:
			printerr("Incorrect sound profile for ", index)
			failures += 1
		if audio._is_electric != profiles[index].electric:
			printerr("Incorrect drive type on ", index)
			failures += 1
		if index >= 7 and audio._vehicle_ids[index] != profiles[index].path.get_file().get_basename():
			printerr("Mismatched vehicle bank on ", index)
			failures += 1
		if profiles[index].electric:
			audio.update_state(30, 0.8, true, "SNOW", true, 0, 0.6, true)
			if audio._turbo() or audio._drive_gain() <= 0.0:
				printerr("Incorrect electric traction layer on ", index)
				failures += 1
			audio.suspend_motion()
			if audio._drive_gain() != 0.0:
				printerr("Traction tone persisted at rest on ", index)
				failures += 1
		for layer in ["startup", "idle", "low", "mid", "high"]:
			var stream := audio.get_vehicle_stream(index, layer)
			if not stream or seen.has(stream):
				printerr("Missing or shared engine layer ", layer, " on ", index)
				failures += 1
			seen[stream] = true
	for index in [-1, profiles.size()]:
		if audio.get_vehicle_stream(index, "idle"):
			printerr("Unexpected sound for missing vehicle ", index)
			failures += 1
	audio.free()
	print("Audio failures ", failures)
	quit(1 if failures else 0)
