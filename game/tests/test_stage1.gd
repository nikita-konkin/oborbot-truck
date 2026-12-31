extends SceneTree
## Headless Stage 1 test suite. Run with:
##   godot --headless --path game --script res://tests/test_stage1.gd
## Exits 0 on success, 1 on any failure.

# A straight, roughly 11% asphalt descent in the exported sector.
const HILL := Vector2(385.4656, -1106.699)
const DOWNHILL := Vector2(0.7419, 0.6614)

var failures: int = 0


func _init() -> void:
	_run()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok: ", message)
	else:
		print("  FAIL: ", message)
		failures += 1


func _ground_poi(world: WorldBuilder, id: String) -> Vector3:
	var p := world.poi_position(id)
	p.y = world.sample_height(p.x, p.z) + 0.25
	return p


func _run() -> void:
	print("=== EconomyState tariff ===")
	_test_economy()
	print("=== World data loading ===")
	_test_world_data()
	print("=== Oborbot controller ===")
	await _test_oborbot()
	print("=== Vehicle GLB discovery & raycast cleanup ===")
	await _test_vehicles()
	print("=== Rover patrol host movement ===")
	await _test_rover_agent()
	print("=== Procedural audio headless safety ===")
	await _test_audio()
	print("=== Winch attach, pull & detach ===")
	await _test_winch()
	print("=== KAMAZ + Curtain Semi-Trailer coupling & physics ===")
	await _test_trailer()
	print("=== Tactical Full Neva Bay Map overlay ===")
	await _test_map_overlay()
	_test_galina_map_reference(false)
	_test_galina_map_reference(true)
	print("=== Career, 4 ТК, 18:00 City Hall & DispatchUI ===")
	await _test_career_and_dispatch()
	print("=== Living World: Traffic, DPS Patrol & WheelEffects ===")
	await _test_living_world()
	print("=== Variant A (10-Mission Story, 4 ТК Rep/Tow, 3D Cargo) & Variant C (Ring Landmarks) ===")
	await _test_story_cargo_and_landmarks()
	print("=== Physics stability, ride height, jump axle coupling, anti-roll & steering spin ===")
	await _test_physics()
	if failures == 0:
		print("ALL TESTS PASSED")
		quit(0)
	else:
		print("TESTS FAILED: ", failures)
		quit(1)


func _test_economy() -> void:
	var economy := EconomyState.new()
	economy.hour = 1.4
	_check(economy.get_tariff_rate() == 4.92, "01:24 night tariff is 4.92")
	_check(economy.is_night_tariff(), "01:24 is night tariff")
	economy.hour = 6.99
	_check(economy.get_tariff_rate() == 4.92, "06:59 still night tariff")
	economy.hour = 7.0
	_check(economy.get_tariff_rate() == 9.02, "07:00 day tariff is 9.02")
	economy.hour = 12.0
	_check(economy.get_tariff_rate() == 9.02, "noon day tariff is 9.02")
	_check(not economy.is_night_tariff(), "noon is not night")
	economy.rubles = 0.0
	economy.fuel_pct = 50.0
	_check(economy.refuel_and_recharge(false) == 0.0 and economy.fuel_pct == 50.0, "zero rubles cannot buy free refuel")


func _test_world_data() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var expected_heights := world.terrain_grid_size * world.terrain_grid_size
	_check(world.heights.size() == expected_heights and world.terrain_grid_size == 257, "%d heights loaded (%dx%d full Neva Bay)" % [world.heights.size(), world.terrain_grid_size, world.terrain_grid_size])
	_check(is_finite(world.sample_height(0.0, 0.0)), "sample_height finite at origin")
	_check(is_finite(world.sample_height(83.24, 133.58)), "sample_height finite at AZS")
	_check(is_finite(world.sample_height(2047.77, 3206.02)), "sample_height finite at KPP")
	for hub_id in ["zelenogorsk", "kronstadt", "bronka", "peterhof", "kpp_strelna", "crystal_island"]:
		_check(world.pois.has(hub_id), "full-bay POI '%s' loaded" % hub_id)
	_check(world.sample_height(-800.0, 1000.0) <= 0.05, "open ice height is ~0")
	var ice_surface := world.sample_surface(-800.0, 1000.0)
	_check(ice_surface in ["OPEN_ICE", "SNOWDRIFT", "THIN_ICE"], "open ice surface is an ice type")
	_check(world.spawn_pos.y > 10.0, "spawn_pos is above ground")
	_check(FileAccess.file_exists("res://data/sector1_forests.json"), "sector1_forests.json exists")
	world.build_world()
	world.set_zsd_open(true)
	_check(world.is_zsd_open(), "ZSD transit gate opens cleanly")
	world.set_zsd_open(false)
	_check(not world.is_zsd_open(), "ZSD transit gate closes cleanly")
	var anchors := world.get_winch_anchors(world.spawn_pos, 180.0)
	_check(anchors.size() > 0, "world exposes winch anchors near Sestroretsk (%d found)" % anchors.size())
	var poles_node := world.get_node_or_null("StreetlightPoles")
	var pole_count := 0
	if poles_node != null:
		for child in poles_node.get_children():
			if child is MultiMeshInstance3D:
				pole_count += (child as MultiMeshInstance3D).multimesh.instance_count
	_check(poles_node != null and pole_count == world.streetlight_positions.size() and world.streetlight_positions.size() > 10, "streetlights allocated once (%d poles)" % world.streetlight_positions.size())
	if world.streetlight_positions.size() > 1:
		var t0: Vector3 = world.streetlight_positions[0]
		var t1: Vector3 = world.streetlight_positions[1]
		_check(t0.distance_to(t1) > 10.0, "streetlight poles are spatially distributed (d=%.1f m)" % t0.distance_to(t1))
	var ice_relief := world.get_node_or_null("IceRelief")
	var drifts := 0
	var patches := 0
	var ridges := 0
	var tops := 0
	for group: MultiMeshInstance3D in ice_relief.find_children("*", "MultiMeshInstance3D", true, false):
		var copies := group.multimesh
		if copies.mesh is SphereMesh:
			drifts += copies.instance_count
			var buffer := copies.buffer
			for i in copies.instance_count:
				var offset := i * 12
				var center := group.position + Vector3(buffer[offset + 3], buffer[offset + 7], buffer[offset + 11])
				if center.y + buffer[offset + 5] * copies.mesh.height * 0.5 > world.sample_height(center.x, center.z) + 0.3:
					tops += 1
		elif copies.mesh is CylinderMesh:
			patches += copies.instance_count
		else:
			ridges += copies.instance_count
	_check(drifts == world.snowdrift_centers.size() and tops == drifts, "Drifts missing or buried in the terrain")
	_check(patches == world.thin_ice_centers.size(), "Thin ice missing from relief")
	_check(ridges > 0 and ridges == 3 * ice_relief.find_children("*", "CollisionShape3D", true, false).size(), "Hummock visuals disagree with collisions")
	_check(is_equal_approx(world.forest_density_at(Vector3(-800.0, 0.0, 1000.0)), 0.0), "forest density is zero on open ice")
	_check(not world._winch_anchors.is_empty() and world.forest_density_at(world._winch_anchors[0]) > 0.0, "forest density is positive near a placed tree")
	var trees_root := world.get_node_or_null("Trees")
	_check(trees_root != null and trees_root.get_child_count() > 4, "trees spatially chunked into %d MultiMeshes" % (trees_root.get_child_count() if trees_root != null else 0))
	var buildings_on_roads := 0
	for b_rec: Vector4 in world.placed_building_centers:
		if float(world.road_clearance_info(b_rec.x, b_rec.z).edge_dist) < b_rec.w + 1.5:
			buildings_on_roads += 1
	_check(world.placed_building_centers.size() > 100 and buildings_on_roads == 0, "Zero buildings overlap any road across Neva Bay & Sestroretsk (%d placed, %d on roads)" % [world.placed_building_centers.size(), buildings_on_roads])
	var dps_edge := float(world.road_clearance_info(world.dps_post_position.x, world.dps_post_position.z).edge_dist)
	_check(dps_edge >= 4.0, "Dam DPS radar booth sits cleanly off the roadway on shoulder (edge_clear=%.1f m)" % dps_edge)
	var poles_on_roads := 0
	for sp: Vector3 in world.streetlight_positions:
		if float(world.road_clearance_info(sp.x, sp.z).edge_dist) < 1.2:
			poles_on_roads += 1
	_check(poles_on_roads == 0, "Zero streetlight poles stand on road surfaces (%d checked)" % world.streetlight_positions.size())
	_check(world.get_node_or_null("RoadsShoulders") != null, "WorldBuilder builds smooth snow-feathered road shoulder skirts")
	_check(world.get_node_or_null("JunctionsAsphalt") != null and world._junctions.size() > 100, "WorldBuilder builds unified asphalt intersection pads (%d junctions)" % world._junctions.size())
	for surface_name in ["RoadsAsphalt", "RoadsTrail", "JunctionsAsphalt", "RoadsShoulders"]:
		var holder := world.get_node(surface_name)
		var face_count := 0
		var low := INF
		var high := -INF
		for child in holder.get_children():
			if not (child is MeshInstance3D):
				continue
			var faces := (child as MeshInstance3D).mesh.get_faces()
			face_count += faces.size()
			for i in range(0, faces.size(), 3):
				var a := faces[i]
				var b := faces[i + 1]
				var c := faces[i + 2]
				for p: Vector3 in [(a + b + c) / 3.0, (a + b) / 2.0, (b + c) / 2.0, (c + a) / 2.0]:
					var dy := p.y - world.sample_height(p.x, p.z)
					low = minf(low, dy)
					high = maxf(high, dy)
		_check(face_count > 0 and low > 0 and high < 0.045, "%s follows terrain at face centers and edges (%.4f to %.4f m)" % [surface_name, low, high])
	world.free()


func _test_oborbot() -> void:
	var oborbot := OborbotController.new()
	var host := Node.new()
	get_root().add_child(host)
	host.add_child(oborbot)
	await process_frame
	oborbot.set_tokens(65.0)
	await process_frame
	_check(not oborbot.is_q4(), "65%% tokens is not Q4")
	_check(oborbot.get_screen_uv_offset().is_equal_approx(Vector3(0.0, 0.0, 0.0)), "online UV offset is (0, 0)")
	oborbot.set_happy_burst(5.0)
	_check(oborbot.current_mood == OborbotController.MOOD_HAPPY, "happy burst switches mood to happy")
	_check(oborbot.get_screen_uv_offset().is_equal_approx(Vector3(0.5, 0.0, 0.0)), "happy UV offset is (0.5, 0)")
	oborbot.set_tokens(25.0)
	await process_frame
	_check(oborbot.current_mood == OborbotController.MOOD_OVERHEAT, "25%% tokens switches mood to overheat")
	_check(oborbot.get_screen_uv_offset().is_equal_approx(Vector3(0.0, 0.5, 0.0)), "overheat UV offset is (0, 0.5)")
	oborbot.set_tokens(10.0)
	await process_frame
	_check(oborbot.is_q4(), "10%% tokens is Q4")
	_check(oborbot.status_text() == "Q4 ГЛЮК", "Q4 status label")
	_check(oborbot.get_screen_uv_offset().is_equal_approx(Vector3(0.5, 0.5, 0.0)), "Q4 UV offset is (0.5, 0.5)")
	var captured: Array = []
	oborbot.quote_spoken.connect(func(_speaker: String, text: String) -> void: captured.append(text))
	oborbot.set_tokens(65.0)
	oborbot.set_stream_mode(false)
	oborbot.say("watchdog_reboot")
	var authentic := String(captured[-1]) if captured.size() > 0 else ""
	captured.clear()
	oborbot.set_stream_mode(true)
	oborbot.say("watchdog_reboot")
	var stream := String(captured[-1]) if captured.size() > 0 else ""
	_check(not authentic.is_empty() and not stream.is_empty() and authentic != stream, "18+ vs stream text differ")
	oborbot.watchdog_min = 0.05
	oborbot.watchdog_max = 0.05
	oborbot.set_tokens(10.0)
	oborbot.toggle_power()
	_check(not oborbot.is_powered, "toggle powers Oborbot off")
	_check(oborbot.status_text() == "ВЫКЛ", "powered-off status label")
	await create_timer(0.3).timeout
	_check(oborbot.is_powered, "watchdog auto-reboots Oborbot on")
	_check(oborbot.current_mood == OborbotController.MOOD_Q4, "watchdog reboot restores true low-token Q4 mood immediately")
	host.queue_free()


func _test_lamps(truck: TruckController) -> void:
	var aligned := truck._headlights.size() == 2 and truck._tail_lights.size() == 2
	for light in truck._headlights + truck._tail_lights:
		var front := light.position.z < 0.0
		var pass_mat := truck._lamps._head_glow if front else truck._lamps._tail_glow
		var touches := false
		for mesh in truck._visual.get_children():
			if not mesh is MeshInstance3D:
				continue
			for s in mesh.mesh.get_surface_count():
				var mat: Material = mesh.get_surface_override_material(s)
				if mat != null and mat.next_pass == pass_mat:
					var arrays: Array = mesh.mesh.surface_get_arrays(s)
					var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
					var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
					var start: Vector3 = mesh.transform.affine_inverse() * light.position
					var end := start + Vector3.BACK * (0.06 if front else -0.06)
					for i in range(0, indices.size(), 3):
						if Geometry3D.segment_intersects_triangle(start, end, vertices[indices[i]], vertices[indices[i+1]], vertices[indices[i+2]]) != null:
							touches = true
							break
		aligned = aligned and touches and light.basis.z.y > 0.0 and (light.basis.z.z > 0.0) == front
	var cab := truck._visual.get_node("CabLamp") as OmniLight3D
	_check(aligned and (cab.light_cull_mask & 1) == 0, "%s beams start at GLB optics and cabin light excludes ground" % truck.vehicle_name)
	truck.headlights_on = false
	truck._update_lights()
	var dark := truck._headlights.all(func(l: SpotLight3D) -> bool: return not l.visible and l.light_energy == 0)
	_check(dark and truck._lamps._head_glow.get_shader_parameter("energy") == 0.0, "F turns off both beams and lenses")
	truck.is_handbraking = true
	truck._update_lights()
	_check(truck._tail_lights[0].light_energy > 0 and truck._lamps._tail_glow.get_shader_parameter("energy") > 0, "Brake lamps work with headlights off")
	truck.is_handbraking = false
	truck.headlights_on = true
	truck._update_lights()


func _test_vehicles() -> void:
	var expected_wheels := [4, 3, 4, 6, 4, 4, 4, 4, 4, 4, 4, 4, 4, 6, 6, 6, 6, 6, 4, 4, 4, 4]
	_check(TruckController.VEHICLES.size() == expected_wheels.size(), "Incomplete fleet")
	var truck := TruckController.new()
	get_root().add_child(truck)
	for i in expected_wheels.size():
		truck.setup_vehicle(i)
		await process_frame
		_check(truck.wheel_count() == expected_wheels[i], "vehicle %d (%s) discovers %d wheels" % [i + 1, truck.vehicle_name, expected_wheels[i]])
		_check(truck.raycast_count() == expected_wheels[i], "vehicle %d has exact %d RayCast3Ds (no leak)" % [i + 1, expected_wheels[i]])
		_check(truck.has_oborbot_pad(), "vehicle %d has OborbotPad" % (i + 1))
		_check(truck.has_oborbot(), "vehicle %d has Oborbot" % (i + 1))
		_test_lamps(truck)
		_check(truck.has_fifth_wheel() == (i in [4, 16, 18, 19]), "Incorrect coupling on %s" % truck.vehicle_name)
		_check(truck._wheels.filter(func(w) -> bool: return w.driven).size() == int(truck.drive_label.right(1)), "Wrong number of driven hubs on %s" % truck.vehicle_name)
	# Verify Oborbot powered-off state persists across vehicle swap.
	truck.setup_vehicle(0)
	await process_frame
	truck.oborbot.toggle_power()
	_check(not truck.oborbot.is_powered, "Oborbot powered off before swap")
	truck.setup_vehicle(3)
	await process_frame
	_check(not truck.oborbot.is_powered, "Oborbot stays powered off across vehicle swap")
	truck.queue_free()


func _test_rover_agent() -> void:
	var host := Node3D.new()
	host.position = Vector3(0.0, 0.0, 0.0)
	get_root().add_child(host)
	var agent := RoverAgent.new()
	agent.patrol_points = PackedVector3Array([Vector3(0.0, 0.0, 0.0), Vector3(10.0, 0.0, 0.0)])
	agent.speed = 10.0
	agent.beacon_blink = false
	host.add_child(agent)
	for i in 12:
		await process_frame
	_check(host.global_position.x > 0.2, "RoverAgent advances parent host along patrol")
	host.queue_free()


func _test_audio() -> void:
	var audio := AudioController.new()
	get_root().add_child(audio)
	await process_frame
	_check(audio.is_headless_safe() and audio.active_player_count() == 0, "AudioController spawns zero AudioStreamPlayers in headless mode")
	for i in 7:
		for layer in ["idle", "low", "mid", "high", "startup"]:
			_check(audio.get_vehicle_stream(i, layer) is AudioStream, "Vehicle %d %s OGG loads" % [i, layer])
	for key in ["horn_heavy_air", "horn_medium", "horn_trike", "air_brake", "turbo_loop", "tire_snow_loop", "arctic_wind_loop", "ice_crack", "winch_click", "hitch_clunk", "tire_asphalt_loop", "tire_ice_loop", "drift_skid_loop", "blizzard_cab_loop", "winch_reel_loop", "cab_seat_squeak", "cab_seat_leather", "suspension_thump", "cab_door_close", "wiper_swipe", "handbrake_pull", "cab_toggle_switch", "refuel_glug", "cash_payout", "lte_call_chime", "traffic_passby", "dps_siren_chirp", "rf_jammer_loop", "vehicle_crash_bump", "cargo_rattle", "reverse_beeper_loop", "cab_heater_loop", "dash_warning_beep", "radio_track_1", "radio_track_2", "nature_pine_forest_loop", "nature_bay_ice_groan_loop", "nature_wood_creak", "nature_winter_crow", "nature_winter_birds", "nature_night_owl", "nature_gulls_distant"]:
		_check(audio.get_vehicle_sfx_stream(key) is AudioStream, "Vehicle SFX %s OGG loads" % key)
	var highway_mix := audio.compute_surface_mix("HIGHWAY", 60.0, 0.0, false, false)
	var snow_mix := audio.compute_surface_mix("SNOW", 45.0, 0.0, false, false)
	var drift_snow_mix := audio.compute_surface_mix("SNOWDRIFT", 45.0, 0.0, false, false)
	var ice_mix := audio.compute_surface_mix("OPEN_ICE", 55.0, 0.0, false, false)
	var thin_ice_mix := audio.compute_surface_mix("THIN_ICE", 55.0, 0.0, false, false)
	var drift_mix := audio.compute_surface_mix("SNOW", 50.0, 0.7, false, false)
	var blizzard_mix := audio.compute_surface_mix("SNOW", 30.0, 0.0, true, true)
	_check(highway_mix.w_asphalt > highway_mix.w_snow and highway_mix.w_asphalt > highway_mix.w_ice, "Highway surface mix favors asphalt")
	_check(snow_mix.w_snow > snow_mix.w_asphalt and snow_mix.w_snow > snow_mix.w_ice and drift_snow_mix.w_snow > snow_mix.w_snow, "Snow surfaces favor snow and snowdrift boosts it")
	_check(ice_mix.w_ice > ice_mix.w_snow and ice_mix.w_ice > ice_mix.w_asphalt and thin_ice_mix.w_ice > thin_ice_mix.w_snow, "Ice surfaces favor ice")
	_check(drift_mix.w_drift > 0.3 and blizzard_mix.w_blizzard > 0.8, "Drift and in-cab blizzard weights are audible")
	var side_slip := audio.compute_surface_mix("OPEN_ICE", 55.0, 0.7, false, false)
	var stopped := audio.compute_surface_mix("THIN_ICE", 0.0, 1.0, true, false)
	_check(ice_mix.w_drift == 0.0 and ice_mix.w_snow == 0.0 and side_slip.w_drift > drift_mix.w_drift,
		"Rolling on ice is distinct from lateral sliding")
	_check(stopped.w_ice + stopped.w_snow + stopped.w_asphalt + stopped.w_drift == 0.0,
		"Residual slip cannot make tire noise while stopped")
	_check(not audio.compute_nature_mix("OPEN_ICE", 0.0, false, false, false, 60.0).wildlife_allowed,
		"No wildlife calls at cruising speed")
	var forest_nature := audio.compute_nature_mix("FOREST_TRAIL", 0.0, false, false, false, 0.0)
	var ice_nature := audio.compute_nature_mix("OPEN_ICE", 0.0, false, false, false, 0.0)
	var tunnel_nature := audio.compute_nature_mix("FOREST_TRAIL", 1.0, false, false, true, 0.0)
	var blizzard_nature := audio.compute_nature_mix("FOREST_TRAIL", 1.0, true, false, false, 0.0)
	_check(float(forest_nature.w_pine) > 0.8 and is_equal_approx(float(forest_nature.w_bay_ice), 0.0) and bool(forest_nature.wildlife_allowed), "Forest nature mix favors pine and allows wildlife")
	_check(float(ice_nature.w_bay_ice) > 0.8 and is_equal_approx(float(ice_nature.w_pine), 0.0), "Open ice nature mix favors bay ice")
	_check(is_equal_approx(float(tunnel_nature.w_pine), 0.0) and is_equal_approx(float(tunnel_nature.w_bay_ice), 0.0) and not bool(tunnel_nature.wildlife_allowed), "Tunnel mutes nature and wildlife")
	_check(not bool(blizzard_nature.wildlife_allowed), "Blizzard suppresses wildlife calls")
	# 18 trailing defaults before hour and forest_proximity preserve all legacy parameters.
	var tail := [0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, false, false, false, false, false]
	audio._nature_call_cooldown = 0.0
	audio.update_state(0.0, 0.0, false, "FOREST_TRAIL", false, tail[0], tail[1], tail[2], tail[3], tail[4], tail[5], tail[6], tail[7], tail[8], tail[9], tail[10], tail[11], tail[12], tail[13], tail[14], tail[15], tail[16], tail[17], 12.0, 0.0)
	_check(audio.last_sfx_key in ["nature_winter_birds", "nature_wood_creak", "nature_winter_crow"], "Daytime forest schedules a wildlife call")
	audio._nature_call_cooldown = 0.0
	audio.update_state(0.0, 0.0, false, "FOREST_TRAIL", false, tail[0], tail[1], tail[2], tail[3], tail[4], tail[5], tail[6], tail[7], tail[8], tail[9], tail[10], tail[11], tail[12], tail[13], tail[14], tail[15], tail[16], tail[17], 2.0, 0.0)
	_check(audio.last_sfx_key in ["nature_night_owl", "nature_wood_creak"], "Nighttime forest schedules a wildlife call")
	audio._nature_call_cooldown = 0.0
	audio.update_state(0.0, 0.0, false, "OPEN_ICE", false, tail[0], tail[1], tail[2], tail[3], tail[4], tail[5], tail[6], tail[7], tail[8], tail[9], tail[10], tail[11], tail[12], tail[13], tail[14], tail[15], tail[16], tail[17], 12.0, 0.0)
	_check(audio.last_sfx_key == "nature_gulls_distant", "Daytime open ice schedules distant gulls")
	_check(audio.active_player_count() == 0, "Nature calls remain headless-safe")
	audio.set_vehicle(4, false)
	_check(audio._vehicle_index == 4 and audio.active_player_count() == 0 and audio.is_headless_safe(), "Vehicle audio hot-swap stays headless-safe")
	audio.update_state(35, 0.5, false, "SNOW", false)
	audio.update_state(8, 0, false, "SNOW", false, 0, 0, false, true)
	_check(audio._air_brake_cooldown > 0, "Air brake fires after slowing from cruising speed")
	audio.update_state(35, 0.5, false, "SNOW", false)
	audio.set_vehicle(0)
	_check(not audio._was_fast and audio._air_brake_cooldown == 0 and audio._start_mute_ttl == 0.0, "Vehicle change clears air brake history and startup mute")
	for non_air_idx in [1, 5, 6]:
		audio.set_vehicle(non_air_idx, false)
		audio.update_state(35, 0.5, non_air_idx != 5, "SNOW", false)
		audio.update_state(6, 0.0, non_air_idx != 5, "SNOW", false, 0, 0.2, false, true)
		_check(audio._air_brake_cooldown == 0.0, "Vehicle %d without air brakes does not trigger air brake hiss" % non_air_idx)
	var fresh_galina := audio.get_voice_stream("galina", "m08_strelna_iron_intro", false)
	_check(fresh_galina is AudioStreamOggVorbis and fresh_galina.get_length() > 7.5, "Galina Strelna intro loads fresh disk OGG (>7.5s)")
	for rival_pair in [["galina", "m08_strelna_iron_intro"], ["galina", "sos"], ["karpyza", "m04_zelenogorsk_dorama_intro"], ["sharynin", "m05_kronstadt_fans_intro"], ["konkin", "m07_bronka_servers_intro"]]:
		_check(audio.get_voice_stream(rival_pair[0], rival_pair[1], false) is AudioStream, "Rival LTE voice %s/%s loads" % [rival_pair[0], rival_pair[1]])
	var rpm_truck := TruckController.new()
	get_root().add_child(rpm_truck)
	rpm_truck.current_gear_idx = 1
	rpm_truck.rpm_norm = 0.96
	var first_gear_speed := rpm_truck._gear_limit_kmh(1) / 3.6
	rpm_truck.linear_velocity = -rpm_truck.global_transform.basis.z * first_gear_speed
	rpm_truck._update_driveline(0.016)
	_check(rpm_truck.current_gear_idx == 2 and rpm_truck.rpm_norm < 0.96, "Driveline RPM drops on 1-to-2 upshift")
	rpm_truck.queue_free()
	var idle_mix := audio.compute_engine_mix(0.2, 0.0, 0.0, 1, false, false, 0.0, false)
	var first_mix := audio.compute_engine_mix(0.72, 0.16, 0.8, 1, false, false, 0.0, false)
	var third_mix := audio.compute_engine_mix(0.72, 0.52, 0.8, 3, false, false, 0.0, false)
	var fifth_mix := audio.compute_engine_mix(0.92, 0.92, 0.9, 5, false, false, 0.0, false)
	_check(idle_mix.w_idle > idle_mix.w_low and first_mix.w_low > first_mix.w_mid and third_mix.w_mid > third_mix.w_low and fifth_mix.w_high > fifth_mix.w_mid, "Engine mixer selects idle, low, mid and high bands across gears")
	var dipped_mix := audio.compute_engine_mix(0.72, 0.52, 0.8, 3, false, false, 1.0, false)
	_check(dipped_mix.p_mid < third_mix.p_mid and dipped_mix.load_db < third_mix.load_db, "Engine shift dip lowers pitch and load")
	var coast_mix := audio.compute_engine_mix(0.72, 0.52, 0.0, 3, false, false, 0.0, false)
	var reverse_mix := audio.compute_engine_mix(0.72, 0.16, 0.8, 1, false, true, 0.0, false)
	_check(coast_mix.load_db < third_mix.load_db and reverse_mix.p_low > first_mix.p_low, "Coasting reduces load and reverse lifts pitch")
	_check(audio.compute_duck_target(true) < audio.compute_duck_target(false), "Voice duck target lowers gain while speaking")
	_check(not audio.play_oborbot_voice("nonexistent_key", false), "Missing Oborbot voice returns false cleanly")
	_check(audio.get_voice_stream("oborbot", "startup", false, "_low") is AudioStream, "Oborbot low-token startup robotic variant loads")
	_check(audio.play_oborbot_voice("startup", false, 12.0, true), "Headless Oborbot low-token voice validates and records playback")
	_check(audio.play_dialogue("startup", false, 0.0) and audio.last_voice_key == "startup" and audio.active_player_count() == 0, "Headless dialogue validates and records without spawning players")
	_check(audio.get_voice_stream("mikha", "startup", false) is AudioStream, "Mikha authentic startup voice loads")
	_check(audio.get_voice_stream("mikha", "startup", true) is AudioStream, "Mikha stream startup voice loads")
	var missing_mikha := 0
	for mk in MikhaDialogue.EXCHANGES.keys():
		if audio.get_voice_stream("mikha", String(mk), false) == null or audio.get_voice_stream("mikha", String(mk), true) == null:
			missing_mikha += 1
	_check(missing_mikha == 0, "All %d MikhaDialogue events have both authentic and stream OGG voices (%d missing)" % [MikhaDialogue.EXCHANGES.size(), missing_mikha])
	var voice_played := audio.play_mikha_voice("startup", false)
	_check(voice_played and audio.last_voice_key == "startup", "Headless Mikha voice validates and records playback")
	_check(not audio.play_mikha_voice("startup", false), "Mikha voice respects immediate event cooldown")
	for key in ["switch_click", "ice_crack", "winch_click", "hitch_clunk"]:
		var wav := audio.get_sfx_stream(key)
		var valid := wav != null and wav.data.size() > 200
		if valid:
			var last_sample := absf(float(wav.data.decode_s16(wav.data.size() - 2)) / 32767.0)
			valid = last_sample < 0.08
		_check(valid, "Precomputed SFX '%s' has valid PCM and clean decay" % key)
	audio.update_state(45.0, 0.7, false, "OPEN_ICE", false)
	audio.play_switch_click()
	audio.play_ice_crack()
	_check(audio.last_sfx_key == "ice_crack", "Breaking through ice has its own sound")
	audio.play_ice_crack(false)
	_check(audio.last_sfx_key == "ice_stress" and audio.get_vehicle_sfx_stream("ice_stress") != null,
		"First contact with thin ice uses a separate warning")
	audio.play_winch_click()
	audio.play_hitch_clunk()
	audio.update_state(28.0, 0.5, true, "HIGHWAY", true)
	audio.set_vehicle(0)
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0)
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 3.0)
	_check(audio.last_sfx_key in ["cab_seat_squeak", "cab_seat_leather"] and audio._seat_squeak_cooldown > 0.0, "Sharp roll triggers cabin seat squeak and cooldown")
	audio.last_sfx_key = ""
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0)
	audio._update_chassis(0.016, 3.8, 0.0, false)
	_check(audio.last_sfx_key == "", "Seat squeak cooldown prevents immediate repeat")
	for _tick in 1100:
		audio._update_chassis(1.0 / 60.0, 3.8, 0.0, false)
	_check(audio._seat_squeak_cooldown == 0.0 and audio.last_sfx_key == "", "Held lean stays quiet after the cooldown expires")
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 2.0, 0.0)
	_check(audio.last_sfx_key == "suspension_thump" and audio._suspension_cooldown > 0.0, "Hard jolt triggers suspension thump and cooldown")
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, true)
	_check(audio.last_sfx_key == "handbrake_pull", "Handbrake rising edge triggers pull ratchet")
	audio.update_state(20.0, 0.2, false, "SNOW", true, 0.0, -1.0, false, false, 1, false, false, 0.0, 90.0, 0.0, 0.0, false, false, true)
	_check(audio.last_sfx_key == "handbrake_pull" and audio.active_player_count() == 0, "Held handbrake does not retrigger and audio remains headless-safe")
	await process_frame
	_check(audio.active_player_count() == 0, "All SFX calls remain headless-safe")
	audio.play_dps_siren()
	_check(audio.last_sfx_key == "dps_siren_chirp", "DPS siren records its SFX key")
	audio.play_crash_bump(5.0)
	_check(audio.last_sfx_key == "vehicle_crash_bump", "Crash bump records its SFX key")
	audio.play_traffic_passby(95.0)
	_check(audio.last_sfx_key == "traffic_passby", "Traffic passby records its SFX key")
	audio.update_state(20.0, 0.0, false, "SNOW", false, 0, -1, false, false, 1, false, false, 0, 90, 1.5, 0, false, false, false, false, false, true, false)
	_check(audio.last_sfx_key == "cargo_rattle", "Loaded cargo rattles after a hard jolt")
	audio.update_state(20.0, 0.0, false, "SNOW", false, 0, -1, false, false, 1, false, false, 0, 90, 0, 0, false, false, false, false, false, false, true)
	_check(audio.last_sfx_key == "dash_warning_beep", "Dash warning records its SFX key")
	audio.last_sfx_key = ""
	audio._update_dashboard(12.0, true, false)
	_check(audio.last_sfx_key == "", "A sustained low-fuel condition does not beep on a timer")
	audio._update_dashboard(0.016, true, true)
	_check(audio.last_sfx_key == "dash_warning_beep", "A new overheating condition can alert while fuel is low")
	audio.last_sfx_key = ""
	audio.update_state(20, 0, false, "OPEN_ICE", false)
	audio._update_chassis(0.016, 5.0, 1.05, false)
	audio.update_state(0, 0, false, "OPEN_ICE", true)
	audio._update_chassis(0.016, 5.0, 2.0, true)
	_check(audio.last_sfx_key == "", "Parked truck and outside camera do not trigger cabin squeaks")
	audio.update_state(30, 0, false, "OPEN_ICE", true, 1.0, 0.5, false, false, 2, false, false,
		0, 90, 0, 0, false, false, false, false, false, false, false, 12, 0, false)
	audio._update_chassis(0.016, 5.0, 2.5, true)
	_check(not audio._wheel_contact and audio.last_sfx_key == "", "Airborne wheels cannot trigger chassis noises")
	for name in ["Зимняя волна 2033", "Ночной эфир", "Подвал FM", "Последняя кассета", "Дальнобой", "Неон 2033"]:
		audio.cycle_radio_station()
		_check(audio.radio_station_label().contains(name), "Radio skipped %s" % name)
		var broadcast := audio.get_vehicle_sfx_stream("radio_track_%d" % audio.radio_station)
		_check(broadcast is AudioStreamOggVorbis and broadcast.loop and broadcast.get_length() > 300.0, "Radio loop missing for %s" % name)
	_check(audio.cycle_radio_station() == 0 and audio.radio_station_label() == "ВЫКЛ", "Radio cannot switch off after last station")
	audio.set_channel_volume("world", 0.35)
	audio.set_radio_station(6)
	var audio_save := audio.to_save_dict()
	audio.set_channel_volume("world", 1.0)
	audio.set_radio_station(0)
	audio.from_save_dict(audio_save)
	_check(is_equal_approx(audio.get_channel_volume("world"), 0.35) and audio.radio_station == 6, "Mixer volume and radio station round-trip")
	audio.update_state(0, 0, false, "SNOW", false, 0, -1, false, false, 1, false, false, 0, 90, 0, 0, false, false, false, true)
	for _i in 20: await process_frame
	var tunnel_wet := audio.tunnel_reverb_wet
	audio.update_state(0, 0, false, "SNOW", false)
	for _i in 20: await process_frame
	_check(tunnel_wet > 0.0 and audio.tunnel_reverb_wet < tunnel_wet, "Tunnel reverb wet rises inside and decays outside tunnel")
	_check(audio.active_player_count() == 0, "Expanded audio remains headless-safe")
	audio.queue_free()


func _test_winch() -> void:
	var world := WorldBuilder.new()
	get_root().add_child(world)
	var truck := TruckController.new()
	truck.world = world
	get_root().add_child(truck)
	truck.teleport(world.spawn_pos, 0.0)
	var winch := WinchController.new()
	get_root().add_child(winch)
	await process_frame
	var attached := winch.attach(truck, world)
	_check(attached and winch.is_attached and truck.winch_active, "Winch attaches and flags truck telemetry")
	var fwd := -truck.global_transform.basis.z
	var to_anchor := winch.anchor_pos - truck.get_front_bumper_global_position()
	_check(Vector2(to_anchor.x, to_anchor.z).normalized().dot(Vector2(fwd.x, fwd.z).normalized()) > 0.15, "Winch anchor is strictly in forward hemisphere")
	var start_dist := winch.current_dist
	for i in 25:
		winch.step(truck, true, 1.0 / 60.0)
		await physics_frame
	_check(winch.current_dist < start_dist, "Winch reeling pulls truck closer to anchor (%.2f -> %.2f)" % [start_dist, winch.current_dist])
	_check(truck.angular_velocity.length() < 3.0, "Winch pull keeps truck yaw rate bounded (%.2f rad/s)" % truck.angular_velocity.length())
	winch.detach(truck)
	_check(not winch.is_attached and not truck.winch_active, "Winch detaches cleanly")
	winch.queue_free()
	truck.queue_free()
	world.queue_free()


func _test_trailer() -> void:
	var world := WorldBuilder.new()
	get_root().add_child(world)
	var truck := TruckController.new()
	truck.world = world
	get_root().add_child(truck)
	truck.setup_vehicle(4)
	await process_frame
	_check(truck.has_fifth_wheel(), "KAMAZ-54901 discovers FifthWheel node")
	truck.teleport(world.spawn_pos, 0.0)
	var trailer := TrailerController.new()
	get_root().add_child(trailer)
	await process_frame
	_check(trailer.wheel_count() == 6, "TrailerController discovers 6 wheels")
	_check(trailer.has_kingpin(), "TrailerController discovers Kingpin node")
	var coupled := trailer.couple_to(truck)
	_check(coupled and trailer.is_coupled and trailer.has_active_joint() and truck.trailer_coupled, "Trailer couples cleanly with active joint")
	var stable := true
	for i in 60:
		await physics_frame
		var tp := trailer.global_position
		if not is_finite(tp.x) or not is_finite(tp.y) or not is_finite(tp.z) or tp.y < -5.0:
			stable = false
			break
	_check(stable, "Coupled KAMAZ + curtain semi-trailer stays finite and grounded over 60 ticks")
	var t_gap := trailer.measure_wheel_ground_gap()
	_check(t_gap >= 0.0 and t_gap < 0.06, "Trailer wheel bottom sits flush on ground (gap=%.3f m)" % t_gap)
	truck.set_test_controls(0.0, 0.0, true)
	trailer.uncouple()
	_park_on_hill(truck, world)
	trailer.couple_to(truck)
	for i in 150:
		await physics_frame
	var parked := trailer.global_position
	for i in 120:
		await physics_frame
	var all_grounded := trailer._wheels.all(func(w: TrailerController.Wheel) -> bool: return w.ray.is_colliding())
	var gap := trailer.measure_wheel_ground_gap()
	_check(all_grounded and gap >= 0 and gap < 0.015 and parked.distance_to(trailer.global_position) < 0.01,
		"After hillside teleport all six trailer tires stay planted on the brake (gap=%.4f m)" % gap)
	trailer.set_active(false)
	_check(not trailer.has_active_joint() and trailer.freeze and not trailer.visible, "Hidden trailer freezes, disables physics and removes joint")
	trailer.queue_free()
	truck.queue_free()
	world.queue_free()


func _test_galina_map_reference(stream: bool) -> void:
	var story := StoryDirector.new()
	story.stream_mode = stream
	story._chatter_index = 3
	var transmissions: Array[String] = []
	story.transmission.connect(func(_speaker: String, _clip: String, _label: String, caption: String): transmissions.append(caption))
	story.step(100.0, Vector3.ZERO, 0.0, null, null)
	story.free()
	_check(transmissions.size() == 1 and transmissions[0].contains("Кронштадт — гараж .122"), "Galina's radio message omits the map reference (stream=%s)" % stream)


func _test_map_overlay() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	_check(world.pois["kronstadt"].name == WorldBuilder.KRONSTADT_GARAGE_NAME, "The Kronstadt POI name differs from the sign")
	_check(MapOverlay.POI_LABELS["kronstadt"][0] == WorldBuilder.KRONSTADT_GARAGE_NAME, "The Kronstadt map label differs from the sign")
	_check(DispatchUI.POI_NAMES["kronstadt"] == WorldBuilder.KRONSTADT_GARAGE_NAME, "The Kronstadt dispatch label differs from the sign")
	var map := MapOverlay.new()
	map.world = world
	get_root().add_child(map)
	await process_frame
	_check(not map.is_open(), "MapOverlay starts closed")
	_check(map.has_baked_texture(), "MapOverlay pre-bakes 1024x1024 static map texture")
	map.toggle()
	_check(map.is_open(), "MapOverlay toggles open")
	map.set_waypoint(Vector3(100.0, 0.0, 200.0))
	_check(map.has_waypoint and map.waypoint_pos.is_equal_approx(Vector3(100.0, 0.0, 200.0)), "MapOverlay sets custom waypoint")
	map.clear_waypoint()
	_check(not map.has_waypoint, "MapOverlay clears custom waypoint")
	map.toggle_travel()
	_check(not map.travelling, "Map enabled fast travel without a purchased autopilot")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = map._view._world_to_screen(100, 200, map._view._map_rect())
	map._view._gui_input(click)
	_check(map.has_waypoint, "A normal click failed to place a waypoint")
	map.toggle()
	_check(not map.is_open(), "MapOverlay toggles closed")
	map.queue_free()
	world.free()


func _test_career_and_dispatch() -> void:
	var world := WorldBuilder.new()
	world.load_data()
	var economy := EconomyState.new()
	var career := CareerManager.new()
	get_root().add_child(career)
	_check(career.available_contracts().size() == 12, "CareerManager lacks one of the twelve regular contracts")
	_check(career.get_standings().size() == 5, "CareerManager tracks 4 rival ТК + player")
	_check(career.accept_contract("c_azs_night"), "accepts starter AZS contract")
	_check(career.contract_stage == "PICKUP", "new contract starts in PICKUP stage")
	var start_rubles := economy.rubles
	# Verify instant-complete at destination without pickup is blocked.
	var skipped := career.check_delivery(_ground_poi(world, "sestroretsk_azs"), world, economy, 0.0, "ROAD")
	_check(not skipped and career.contract_stage == "PICKUP", "destination cannot complete before pickup")
	# Airborne height (> 4 m above ground) cannot trigger pickup.
	var high_pickup := career.check_progress(_ground_poi(world, "sestroretsk_garage") + Vector3.UP * 10.0, 2.0, "ROAD", world, economy)
	_check(high_pickup == "", "airborne truck cannot trigger ground pickup")
	# Stop at pickup (< 15 km/h, grounded) -> transitions to DELIVERY.
	var load_stage := career.check_progress(_ground_poi(world, "sestroretsk_garage"), 4.0, "ROAD", world, economy)
	_check(load_stage == "LOADED" and career.contract_stage == "DELIVERY", "pickup loads cargo and enters DELIVERY stage")
	# High speed pass at destination cannot unload.
	var fast_pass := career.check_delivery(_ground_poi(world, "sestroretsk_azs"), world, economy, 42.0, "ROAD")
	_check(not fast_pass, "high-speed pass cannot complete delivery")
	# Slow stop at destination delivers and pays out with night bonus.
	var delivered := career.check_delivery(_ground_poi(world, "sestroretsk_azs"), world, economy, 2.0, "ROAD")
	_check(delivered and economy.rubles > start_rubles and career.player_deliveries == 1, "delivery pays out rubles and advances player rating")
	# Real ZSD toll gate verification: CLOSED -> PAID_500 -> FREE.
	var closed_gate := career.try_pass_zsd_gate(economy)
	_check(not bool(closed_gate.allowed), "CLOSED ZSD tier blocks toll gate")
	career.player_rating = 0.910
	career.run_daily_tally()
	economy.rubles = 2000.0
	var paid_gate := career.try_pass_zsd_gate(economy, 0)
	_check(bool(paid_gate.allowed) and int(paid_gate.fee) == 500 and is_equal_approx(economy.rubles, 1500.0), "Top-3 ZSD toll charges 500 rubles on entry gate")
	# Simulate 250 s crossing (> old 180 s cooldown): exit gate 1 must NOT charge again!
	career.update_clock(economy.hour, 250.0)
	var exit_gate := career.try_pass_zsd_gate(economy, 1)
	_check(bool(exit_gate.allowed) and int(exit_gate.fee) == 0, "ZSD crossing permit allows free exit at opposite gate even after 250s")
	career.finish_zsd_crossing()
	career.player_rating = 0.995
	career.run_daily_tally()
	_check(career.get_player_rank() == 1 and career.zsd_pass_tier == "FREE" and career.can_use_zsd(), "Top-1 at 18:00 unlocks FREE ZSD pass")
	var free_gate := career.try_pass_zsd_gate(economy)
	_check(bool(free_gate.allowed) and int(free_gate.fee) == 0, "Top-1 ZSD toll gate passes for free")
	economy.rubles = 10000.0
	_check(career.buy_vehicle(5, economy) and career.is_vehicle_unlocked(5), "Garage buys UAZ-452 Bukhanka (index 5)")
	career.apply_wear_and_impact(1.0, 60.0, "FOREST_TRAIL", 15.0)
	_check(career.repair_cost() > 0 and career.repair_vehicle(economy) and career.hull_health_pct == 100.0, "Garage repairs hull and tire wear")

	# SaveManager round-trip using isolated test file.
	var saver := SaveManager.new()
	var test_save_path := "user://test_oborbot_stage1_save.json"
	saver.delete_save(test_save_path)
	var story_a := StoryDirector.new()
	story_a.current_mission_idx = 3
	story_a.add_reputation("sharynin", 25)
	var saved_ok := saver.save_game({
		"economy": economy.to_save_dict(),
		"career": career.to_save_dict(),
		"story": story_a.to_save_dict(),
		"vehicle_index": 5,
	}, test_save_path)
	var loaded := saver.load_game(test_save_path)
	var eco_b := EconomyState.new()
	var car_b := CareerManager.new()
	var st_b := StoryDirector.new()
	eco_b.from_save_dict(loaded.get("economy", {}))
	car_b.from_save_dict(loaded.get("career", {}))
	st_b.from_save_dict(loaded.get("story", {}))
	_check(saved_ok and is_equal_approx(eco_b.rubles, economy.rubles) and car_b.is_vehicle_unlocked(5) and car_b.zsd_pass_tier == "FREE" and st_b.current_mission_idx == 3 and st_b.get_reputation("sharynin") == 25, "SaveManager round-trips economy, career, garage & story cleanly")
	# Verify backup recovery if primary save is corrupted.
	saver.save_game({"economy": economy.to_save_dict(), "career": career.to_save_dict(), "story": story_a.to_save_dict()}, test_save_path)
	var corrupt := FileAccess.open(test_save_path, FileAccess.WRITE)
	corrupt.store_string("{corrupted-json")
	corrupt.close()
	var recovered := saver.load_game(test_save_path)
	_check(not recovered.is_empty() and recovered.has("economy"), "SaveManager recovers cleanly from .bak when primary save is corrupted")
	saver.delete_save(test_save_path)
	story_a.free()
	car_b.free()
	st_b.free()
	var ui := DispatchUI.new()
	ui.career = career
	ui.economy = economy
	get_root().add_child(ui)
	await process_frame
	ui.toggle()
	_check(ui.is_open(), "DispatchUI opens cleanly in headless mode")
	ui.set_open(false)
	ui.queue_free()
	career.queue_free()
	world.free()


func _test_living_world() -> void:
	var world := WorldBuilder.new()
	get_root().add_child(world)
	var economy := EconomyState.new()
	var truck := TruckController.new()
	truck.world = world
	truck.economy = economy
	get_root().add_child(truck)
	var traffic := TrafficManager.new()
	traffic.world = world
	traffic.player = truck
	get_root().add_child(traffic)
	await process_frame
	_check(traffic.active_vehicle_count() == 30, "TrafficManager spawns 30 AI vehicles across Neva Bay (%d)" % traffic.active_vehicle_count())
	_check(traffic.uses_real_glb_models(), "TrafficManager uses our real 3D GLB fleet with spinning wheels")
	var pos0 := traffic.get_vehicle_positions()[0]
	for i in 12:
		await physics_frame
	_check(pos0.distance_to(traffic.get_vehicle_positions()[0]) > 0.5, "AI traffic advances along real road curves")
	var dps := DpsPatrol.new()
	dps.world = world
	dps.player = truck
	dps.economy = economy
	get_root().add_child(dps)
	var dam_pos := world.poi_position("dam_dps_post")
	truck.teleport(Vector3(dam_pos.x, world.sample_height(dam_pos.x, dam_pos.z) + 0.5, dam_pos.z), 0.0)
	truck.speed_kmh = 88.0
	var rubles_before := economy.rubles
	var fined := dps.check_speed(0.016)
	_check(fined and dps.ticket_count == 1 and economy.rubles < rubles_before, "DpsPatrol issues speeding fine near Dam radar")
	var fx := WheelEffects.new()
	fx.truck = truck
	fx.world = world
	get_root().add_child(fx)
	await process_frame
	fx.clear_tracks()
	_check(fx.stamped_track_count() == 0, "WheelEffects initializes and clears tire tracks cleanly")
	fx.queue_free()
	dps.queue_free()
	traffic.queue_free()
	truck.queue_free()
	world.queue_free()


func _test_story_cargo_and_landmarks() -> void:
	var world := WorldBuilder.new()
	get_root().add_child(world)
	var landmarks := LandmarkBuilder.new()
	get_root().add_child(landmarks)
	landmarks.build_all(world)
	var built := landmarks.built_landmark_names()
	_check(built.size() == 5, "LandmarkBuilder builds all 5 ring set-pieces (%d)" % built.size())
	_check(landmarks.get_tunnel_clearance_m() >= 5.4, "Tunnel S-1 clearance fits 3.95m semi-trailer (%.1f m)" % landmarks.get_tunnel_clearance_m())
	_check(landmarks.is_inside_tunnel(landmarks.get_tunnel_center()) and not landmarks.is_inside_tunnel(world.spawn_pos), "Tunnel containment identifies tunnel center and excludes spawn")
	_check(landmarks.get_zsd_viaduct_deck_y() >= 12.0, "ZSD elevated viaduct deck clears ice (%.1f m)" % landmarks.get_zsd_viaduct_deck_y())
	_check(landmarks.get_zsd_gate_positions().size() == 2, "ZSD viaduct builds north & south toll gate portals (2)")
	landmarks.set_zsd_gates_open(true)
	landmarks.set_zsd_gates_open(false)
	var infra := RoadInfrastructure.new()
	get_root().add_child(infra)
	infra.build_all(world)
	_check(infra.signpost_count() >= 10, "RoadInfrastructure builds GOST highway signposts (%d)" % infra.signpost_count())
	_check(infra.ice_marker_count() >= 20, "RoadInfrastructure batches reflective ice crossing poles (%d)" % infra.ice_marker_count())
	var ice_grp := infra.get_node_or_null("IceCrossingMarkers")
	_check(ice_grp != null and ice_grp.get_child_count() > 6, "RoadInfrastructure spatially chunks ice markers (%d MultiMeshes)" % (ice_grp.get_child_count() if ice_grp != null else 0))
	_check(infra.loading_bay_count() == 5, "RoadInfrastructure builds 5 decoupled hub loading bays (%d)" % infra.loading_bay_count())

	# Weather, Thin Ice Breakthrough, Tuning, 4 ТК Rival SOS, Hell Shortcut, Mikha Lines & 6 Avatars.
	var hs := HellShortcut.new()
	get_root().add_child(hs)
	hs.build_all(world)
	_check(hs.anchor_count() >= 3 and hs.check_entry(hs.get_center_position()), "HellShortcut builds timber bridges, winch logs (%d) and detects entry" % hs.anchor_count())

	var rv := RivalEvents.new()
	get_root().add_child(rv)
	rv.build_rivals(world)
	_check(rv.rival_count() == 4, "RivalEvents spawns all 4 named ТК trucks with VR AR badges")
	_check(rv.trigger_sos(3) and not rv.get_active_sos_info().is_empty(), "RivalEvents triggers roadside SOS event")
	var sos_pos: Vector3 = rv.get_active_sos_info().pos
	var help_eco := EconomyState.new()
	var help_story := StoryDirector.new()
	var helped := rv.try_help_nearest(sos_pos, help_eco, help_story)
	_check(not helped.is_empty() and int(helped.reward) == 850 and help_story.get_reputation("galina") == 10, "Helping stranded ТК rival pays 850 rubles and raises reputation")
	help_story.free()

	var wx := WeatherSystem.new()
	get_root().add_child(wx)
	wx.set_blizzard(true)
	var wx_truck := TruckController.new()
	wx_truck.world = world
	wx_truck.economy = help_eco
	get_root().add_child(wx_truck)
	wx_truck.surface = "THIN_ICE"
	wx_truck.speed_kmh = 5.0
	var ice_events: Array[String] = []
	wx.thin_ice_entered.connect(func(): ice_events.append("entry"))
	wx.thin_ice_breakthrough.connect(func(_depth: float): ice_events.append("break"))
	for _t in 10:
		wx.step(0.2, world, wx_truck, help_eco, false, false)
	var sunk_before := wx.thin_ice_sink_depth
	for _t in 6:
		wx.step(0.2, world, wx_truck, help_eco, false, true)
	_check(wx.is_blizzard() and wx.grip_multiplier() < 1.0 and sunk_before > 0.5 and wx.thin_ice_sink_depth < sunk_before, "WeatherSystem sinks heavy trucks on thin ice and recovers when winch actively pulls")
	wx_truck.speed_kmh = 0.0
	for _t in 120:
		wx._apply_thin_ice_breakthrough(0.2, wx_truck, false)
	_check(ice_events == ["entry", "break"], "Staying stuck for 24 seconds never repeats the ice warning or breakthrough")
	wx_truck.surface = "OPEN_ICE"
	for _t in 10:
		wx._apply_thin_ice_breakthrough(0.2, wx_truck, false)
	wx_truck.surface = "THIN_ICE"
	wx_truck.speed_kmh = 50.0
	wx._apply_thin_ice_breakthrough(0.2, wx_truck, false)
	wx_truck.surface = "OPEN_ICE"
	wx._apply_thin_ice_breakthrough(0.1, wx_truck, false)
	wx_truck.surface = "THIN_ICE"
	wx._apply_thin_ice_breakthrough(0.2, wx_truck, false)
	_check(ice_events == ["entry", "break", "entry"], "Fresh patch rearms ice stress while a brief boundary crossing does not")
	wx_truck.set_roof_lightbar(true)
	wx_truck.setup_vehicle(1)
	var rutrike_lb_y := wx_truck._lightbar_spot.position.y if wx_truck._lightbar_spot != null else 0.0
	wx_truck.setup_vehicle(4)
	var kamaz_lb_y := wx_truck._lightbar_spot.position.y if wx_truck._lightbar_spot != null else 0.0
	_check(kamaz_lb_y > rutrike_lb_y + 1.5, "RoofLightbarSpot adapts height per vehicle (Rutrike=%.2f m, KAMAZ=%.2f m)" % [rutrike_lb_y, kamaz_lb_y])
	wx_truck.queue_free()
	wx.queue_free()
	rv.queue_free()
	hs.queue_free()

	var upg_car := CareerManager.new()
	help_eco.rubles = 15000.0
	for uid in ["studded_tires", "heavy_winch", "aux_tank", "roof_lightbar"]:
		_check(upg_car.buy_upgrade(uid, help_eco) and upg_car.has_upgrade(uid), "GSK tuning workshop installs '%s'" % uid)
	var upg_snap := upg_car.to_save_dict()
	var upg_car2 := CareerManager.new()
	upg_car2.from_save_dict(upg_snap)
	_check(upg_car2.owned_upgrades.size() == 4, "Tuning upgrades survive save/load serialization")
	upg_car.free()
	upg_car2.free()

	var md := MikhaDialogue.new()
	var auth_ex := md.pick_exchange("blizzard_start", true, false, 0.0)
	var stream_ex := md.pick_exchange("blizzard_start", true, true, 0.0)
	var solo_ex := md.pick_exchange("blizzard_start", false, false, 0.0)
	_check(md.all_event_keys().size() >= 24 and auth_ex.size() == 2 and auth_ex[0].speaker == "Миха" and auth_ex[1].speaker == "Оборбот" and auth_ex[0].text != stream_ex[0].text, "MikhaDialogue provides %d paired Mikha<->Oborbot exchanges with 18+/stream variants" % md.all_event_keys().size())
	_check(solo_ex.size() == 1 and solo_ex[0].speaker == "Миха", "Mikha speaks solo only when Oborbot is powered off")

	# Road-graph GPS RoutePlanner verification (dual routes + ZSD open/closed).
	var rp := RoutePlanner.new()
	rp.build_graph(world)
	_check(rp.node_count() > 200, "RoutePlanner builds connected road graph (%d nodes)" % rp.node_count())
	var r_kron := rp.compute_route(world.poi_position("sestroretsk_garage"), world.poi_position("kronstadt"), false)
	var straight_kron := Vector2(world.poi_position("sestroretsk_garage").x - world.poi_position("kronstadt").x, world.poi_position("sestroretsk_garage").z - world.poi_position("kronstadt").z).length()
	_check(r_kron.size() >= 6 and RoutePlanner.route_length_m(r_kron) > straight_kron, "RoutePlanner follows real roads Garage->Kronstadt (%d pts, %.0f m)" % [r_kron.size(), RoutePlanner.route_length_m(r_kron)])
	var r_zsd_open := rp.compute_route(world.poi_position("kpp_lakhta"), world.poi_position("kpp_strelna"), true)
	var r_zsd_closed := rp.compute_route(world.poi_position("kpp_lakhta"), world.poi_position("kpp_strelna"), false)
	_check(RoutePlanner.route_length_m(r_zsd_open) < RoutePlanner.route_length_m(r_zsd_closed) * 0.5, "RoutePlanner routes across ZSD when open (%.0f m vs %.0f m closed)" % [RoutePlanner.route_length_m(r_zsd_open), RoutePlanner.route_length_m(r_zsd_closed)])

	# Endless Freight Exchange + DPS Contraband Scanner + Interactive Rovers.
	var ex_car := CareerManager.new()
	ex_car.refresh_exchange(6)
	_check(ex_car.available_contracts().size() >= 12, "Endless exchange adds procedural contracts (%d total)" % ex_car.available_contracts().size())
	ex_car.free()

	var c_dps := DpsPatrol.new()
	c_dps.world = world
	c_dps.economy = help_eco
	var c_truck := TruckController.new()
	c_truck.world = world
	c_truck.economy = help_eco
	get_root().add_child(c_truck)
	c_dps.player = c_truck
	get_root().add_child(c_dps)
	var dam_p := _ground_poi(world, "dam_dps_post")
	c_truck.teleport(dam_p, 0.0)
	var pass_res := c_dps.check_contraband(0.016, true, true)
	_check(bool(pass_res.get("passed_corridor", false)) and int(pass_res.get("fine", -1)) == 0 and c_dps._flash_left == 0.0, "Top-1 corridor lets contraband pass DPS scanner without fine or strobe")
	c_dps._scan_cooldown = 0.0
	help_eco.rubles = 2000.0
	var caught_res := c_dps.check_contraband(0.016, true, false)
	_check(bool(caught_res.get("caught", false)) and int(caught_res.get("fine", 0)) == 900 and c_dps._flash_left > 0.0, "Non-Top-1 contraband carrier is fined 900 rubles and triggers DPS strobe")
	c_dps.queue_free()
	c_truck.queue_free()

	var rovers := world.get_rover_agents()
	_check(rovers.size() >= 3, "WorldBuilder exposes all 3 interactive 2033 rovers (%d)" % rovers.size())
	if not rovers.is_empty():
		var r0 := rovers[0]
		var r_host := r0.get_parent() as Node3D
		var r_out := r0.try_interact(r_host.global_position, help_eco, null)
		_check(not r_out.is_empty() and int(r_out.get("rubles", 0)) > 0, "Interacting with 2033 rover grants reward (%s)" % String(r_out.get("title", "")))

	var av_hud := HudController.new()
	get_root().add_child(av_hud)
	var av_ok := 0
	for speaker in ["Миха", "Оборбот", "Дмитрий Шарынин", "Максим Карпыза", "Никита Конкин", "Прекрасная Галина"]:
		if av_hud.get_speaker_avatar(speaker) != null:
			av_ok += 1
	_check(av_ok == 6, "HudController loads all 6 character avatar portraits (%d/6)" % av_ok)
	_check(av_hud.sino_font != null, "HudController loads custom Sino-Tech Cyrillic font orbita_vr_sino.ttf")
	av_hud.trigger_visor_boot()
	_check(av_hud.visor_boot_timer > 0.5, "HudController triggers VR visor OLED boot sequence")
	av_hud.queue_free()

	# Verify honest garage ownership gating on truck vehicle hotkeys.
	var guard_truck := TruckController.new()
	guard_truck.world = world
	guard_truck.economy = EconomyState.new()
	get_root().add_child(guard_truck)
	var lock_career := CareerManager.new()
	guard_truck.vehicle_select_guard = func(idx: int) -> bool: return lock_career.is_vehicle_unlocked(idx)
	_check(not guard_truck.request_vehicle_switch(4) and guard_truck.current_vehicle_index == 0, "Honest garage guard blocks switching to unowned KAMAZ")
	lock_career.unlocked_vehicles.append(4)
	_check(guard_truck.request_vehicle_switch(4) and guard_truck.current_vehicle_index == 4, "Honest garage guard allows switching to owned KAMAZ")
	guard_truck.queue_free()
	lock_career.free()
	infra.queue_free()
	var lh := landmarks.get_lighthouse_node()
	var rot0 := lh.rotation.y if lh != null else 0.0
	for i in 6:
		await process_frame
	_check(lh != null and not is_equal_approx(lh.rotation.y, rot0), "Cape Rif lighthouse rotates smoothly")

	var economy := EconomyState.new()
	var career := CareerManager.new()
	get_root().add_child(career)
	var story := StoryDirector.new()
	get_root().add_child(story)
	var truck := TruckController.new()
	truck.world = world
	truck.economy = economy
	get_root().add_child(truck)
	var cargo := CargoVisualizer.new()

	# Verify UAZ-452 Bukhanka gets true AWD traction flag.
	truck.setup_vehicle(5)
	await process_frame
	_check(truck.is_all_wheel, "UAZ-452 Bukhanka 4x4 has true AWD flag")
	truck.setup_vehicle(0)
	await process_frame
	var base_mass := truck.mass
	for kind in ["crates", "servers", "parts", "trees"]:
		cargo.set_cargo(kind, 2000.0, truck)
		_check(cargo.is_loaded() and cargo.current_cargo_kind() == kind and truck.mass > base_mass, "CargoVisualizer loads '%s' and adds physical mass" % kind)
	cargo.clear_cargo(truck)
	_check(not cargo.is_loaded() and is_equal_approx(truck.mass, base_mass), "CargoVisualizer clears load and restores base mass")

	# Verify full 10-mission StoryDirector arc + friendly tow & fuel rescue!
	var rescue_paid := story.request_tow_rescue(world.spawn_pos, world, economy)
	_check(int(rescue_paid.cost) == 450, "Unfriendly tow rescue charges 450 rubles")
	economy.fuel_pct = 0.0
	var fuel_paid := story.request_fuel_rescue(economy, career, false)
	_check(int(fuel_paid.cost) == 380 and economy.fuel_pct >= 40.0, "Low-rating fuel rescue charges 380 rubles and refills tank")
	var finished_flag := [false]
	var voice_events: Array = []
	story.voice_clip_requested.connect(func(speaker_id: String, clip_id: String) -> void: voice_events.append([speaker_id, clip_id]))
	story.campaign_finished.connect(func(_total: int) -> void: finished_flag[0] = true)
	for m_idx in StoryDirector.MISSIONS.size():
		var m := StoryDirector.MISSIONS[m_idx]
		var started := story.start_next_mission(_ground_poi(world, String(m.from_poi)), world)
		if not started:
			break
		if m_idx == 0:
			_check(not voice_events.is_empty() and voice_events[0] == ["oborbot", "m01_azs_test_intro"], "StoryDirector emits Oborbot intro voice clip request")
		if m.get("crossing", false):
			story.step(0.016, _ground_poi(world, String(m.from_poi)), 0.0, world, economy, career)
			var via := _ground_poi(world, story.active_target_poi())
			if story.active_target_poi() == "zsd_span":
				via.y = world.viaduct.deck()
			story.step(0.016, via, 50.0, world, economy, career)
		story.step(0.016, _ground_poi(world, String(m.to_poi)), 0.0, world, economy, career)
		for stop in m.get("checks", []):
			story.step(0.016, _ground_poi(world, stop), 50.0, world, economy, career)
	_check(not finished_flag[0] and story.active_target_poi() == "kpp_lakhta", "City Hall did not summon Mikha to Lakhta")
	story.step(0.016, _ground_poi(world, "kpp_lakhta"), 0.0, world, economy, career)
	_check(finished_flag[0] and story.mission_stage == "COMPLETE", "Full 12-mission «Заказ ЕЛ-000007» story arc completes cleanly")
	_check(story.has_friendly_tk(), "Completing 4 ТК missions builds friendly reputation")
	var rescue_free := story.request_tow_rescue(world.spawn_pos, world, economy)
	_check(int(rescue_free.cost) == 0, "Friendly ТК provides free CB radio tow rescue")
	economy.fuel_pct = 0.0
	var fuel_free := story.request_fuel_rescue(economy, career, false)
	_check(int(fuel_free.cost) == 0 and economy.fuel_pct >= 40.0, "High-rating/friendly drivers deliver fuel for free")

	# Verify modal control lockout stops driving inputs cleanly.
	truck.controls_enabled = false
	truck.clear_inputs()
	_check(truck.forward_throttle() == 0.0, "Modal control lockout clears throttle")

	# Verify 50-bone Michael driver skeleton animations (steer + gear shift + horn).
	truck.controls_enabled = true
	truck.setup_vehicle(0)
	await process_frame
	_check(truck.has_driver_skeleton(), "ZIL-130 exposes Michael's 50-bone driver Skeleton3D")
	var sk: Skeleton3D = truck._driver_skeleton
	var b_uarm_r: int = sk.find_bone("UpperArm.R")
	var b_hand_l: int = sk.find_bone("Hand.L")
	var rest_uarm_r := sk.get_bone_pose_rotation(b_uarm_r)
	var rest_hand_l := sk.get_bone_pose_rotation(b_hand_l)
	truck.set_test_controls(0.0, 0.55)
	for _f in 14:
		await physics_frame
		await process_frame
	var steer_hand_l := sk.get_bone_pose_rotation(b_hand_l)
	var steer_uarm_l := sk.get_bone_pose_rotation(sk.find_bone("UpperArm.L"))
	var st_ik := truck.get_driver_anim_state()
	_check(bool(st_ik.get("ik_ready", false)) and (absf(rest_hand_l.angle_to(steer_hand_l)) > 0.08 or absf(steer_uarm_l.angle_to(truck._bone_rest_rots[sk.find_bone("UpperArm.L")])) > 0.08), "Michael 2-bone IK tracks rotating ZIL steering wheel rim")
	truck.trigger_horn()
	await process_frame
	var horn_uarm_r := sk.get_bone_pose_rotation(b_uarm_r)
	var horn_state := truck.get_driver_anim_state()
	_check(float(horn_state.get("horn_t", 0.0)) > 0.0 and absf(rest_uarm_r.angle_to(horn_uarm_r)) > 0.04, "Michael animates right arm when honking Soviet air horn")
	truck.clear_test_controls()

	# Verify realistic per-vehicle top speeds (1.0x, no test speed boost).
	_check(is_equal_approx(TruckController.TEST_SPEED_MULT, 1.0) and is_equal_approx(truck.max_speed_kmh, 90.0), "ZIL-130 runs at realistic 90 km/h top speed (mult=%.1f)" % TruckController.TEST_SPEED_MULT)
	truck.setup_vehicle(1)
	_check(is_equal_approx(truck.max_speed_kmh, 45.0), "Rutrike Reys runs at realistic 45 km/h top speed")
	truck.setup_vehicle(6)
	_check(is_equal_approx(truck.max_speed_kmh, 120.0), "E-Transit EV runs at realistic 120 km/h top speed")
	truck.setup_vehicle(0)
	await process_frame

	# Verify procedural air_horn PCM SFX stream (gear-shift sound disabled).
	var sfx_audio := AudioController.new()
	get_root().add_child(sfx_audio)
	var horn_wav: AudioStreamWAV = sfx_audio._sfx_streams.get("air_horn", null) as AudioStreamWAV
	_check(horn_wav != null and horn_wav.data.size() > 8000, "AudioController precomputes valid PCM stream for air_horn")
	sfx_audio.queue_free()

	# Verify smart road-biased winch pulls an off-road truck toward the nearest road.
	var road_anchor := world.nearest_road_point(world.spawn_pos)
	var offroad_pos := road_anchor + Vector3(26.0, 0.0, 0.0)
	offroad_pos.y = world.sample_height(offroad_pos.x, offroad_pos.z) + 0.35
	var yaw_to_road := atan2(-(road_anchor.x - offroad_pos.x), -(road_anchor.z - offroad_pos.z))
	truck.teleport(offroad_pos, yaw_to_road + 0.35)
	var smart_winch := WinchController.new()
	get_root().add_child(smart_winch)
	var attached_ok := smart_winch.attach(truck, world)
	var truck_road_d := world.distance_to_nearest_road(offroad_pos)
	var anchor_road_d := world.distance_to_nearest_road(smart_winch.anchor_pos)
	_check(attached_ok and anchor_road_d < truck_road_d, "Smart road-biased winch latches closer to nearest road (%.1f m -> %.1f m)" % [truck_road_d, anchor_road_d])
	smart_winch.detach(truck)
	smart_winch.queue_free()

	# Verify Oborbot Gold Medals + save/load round-trip.
	var ach := Achievements.new()
	_check(ach.total_count() == Achievements.MEDALS.size() and ach.unlock("air_horn") and not ach.unlock("air_horn") and ach.unlock("kaspersky_2033") and ach.unlock("drift_king"), "Achievements unlocks canonical gold medals without duplicates (%d total)" % ach.total_count())
	var ach2 := Achievements.new()
	ach2.from_save_dict(ach.to_save_dict())
	_check(ach2.unlocked_count() == 3 and ach2.is_unlocked("air_horn") and ach2.is_unlocked("kaspersky_2033") and ach2.is_unlocked("drift_king"), "Achievements survive save/load round-trip")

	# Verify 8-platform Multistream Hype (drift, high-speed, near-miss, token recharge, stream bonus & offline).
	var ds := DriftScorer.new()
	var banked_info := [0, 0, 0.0, false, 0]
	var busted_pts := [0]
	ds.stream_banked.connect(func(pts: int, rub: int, tok: float, _combo: float, is_rec: bool, vw: int) -> void:
		banked_info[0] = pts
		banked_info[1] = rub
		banked_info[2] = tok
		banked_info[3] = is_rec
		banked_info[4] = vw
	)
	ds.drift_busted.connect(func(lost: int) -> void: busted_pts[0] = lost)
	_check(ds.platform_count() == 8 and ds.active_platforms == 8, "Oborbot multistreams across all 8 platforms (%d)" % ds.platform_count())
	for _s in 12:
		ds.step(0.1, true, 28.0, 56.0, "OPEN_ICE", 0.0, true, false)
	ds.step(0.1, true, -30.0, 56.0, "OPEN_ICE", 0.0, true, false)
	_check(ds.live_points > 200.0 and ds.combo_mult >= 1.5, "DriftScorer accumulates live drift hype (%.0f) and escalates combo on S-turn (x%.1f)" % [ds.live_points, ds.combo_mult])
	var near_ok := ds.check_near_miss(Vector3.ZERO, 88.0, [Vector3(4.0, 0.0, 0.0)])
	_check(near_ok and ds.near_miss_count == 1 and ds.combo_mult >= 2.0, "Close traffic overtake boosts 8-platform hype and combo (x%.1f)" % ds.combo_mult)
	for _w in 26:
		ds.step(0.1, false, 0.0, 40.0, "OPEN_ICE", 0.0, true, false)
	_check(int(banked_info[0]) > 400 and int(banked_info[1]) >= 30 and is_equal_approx(float(banked_info[2]), int(banked_info[0]) * 0.002) and bool(banked_info[3]) and int(banked_info[4]) > 60, "8-platform stream banks hype into rubles and Oborbot tokens (+%d hype, +%d rub, +%.1f%% tok, %d viewers)" % [int(banked_info[0]), int(banked_info[1]), float(banked_info[2]), int(banked_info[4])])
	# Verify high-speed hype (>= 90 km/h) and +15% stream-mode bonus.
	var ds_norm := DriftScorer.new()
	var ds_strm := DriftScorer.new()
	for _hs in 15:
		ds_norm.step(0.1, false, 0.0, 108.0, "HIGHWAY", 0.0, true, false)
		ds_strm.step(0.1, false, 0.0, 108.0, "HIGHWAY", 0.0, true, true)
	_check(ds_norm.live_points > 60.0 and ds_strm.live_points > ds_norm.live_points * 1.12, "High-speed >= 90 km/h builds hype and Stream-Mode M adds +15%% (%.0f vs %.0f)" % [ds_strm.live_points, ds_norm.live_points])
	# Verify crash bust and Oborbot-off stream pause.
	for _s2 in 8:
		ds.step(0.1, true, 26.0, 52.0, "SNOW", 0.0, true, false)
	ds.step(0.1, true, 26.0, 52.0, "SNOW", 14.0, true, false)
	_check(int(busted_pts[0]) > 100 and ds.live_points == 0.0, "DriftScorer busts live stream chain on hard impact (-%d hype)" % int(busted_pts[0]))
	ds.step(0.5, false, 0.0, 110.0, "HIGHWAY", 0.0, false, false)
	_check(ds.active_platforms == 0 and ds.live_points == 0.0, "Powering Oborbot off pauses all 8 streaming platforms")
	var ds2 := DriftScorer.new()
	ds2.from_save_dict(ds.to_save_dict())
	_check(ds2.total_points == ds.total_points and ds2.best_drift == ds.best_drift and ds2.near_miss_count == 1, "DriftScorer hype, record and overtakes survive save/load")

	# Verify .122 upgrades + 4 TK perks + RAM Q4 threshold lowering + HUD wipers/jammer/scammer.
	var perk_eco := EconomyState.new()
	perk_eco.rubles = 20000.0
	var perk_car := CareerManager.new()
	for uid in ["dflash_turbo", "ram_8gb", "kaspersky_2033"]:
		_check(perk_car.buy_upgrade(uid, perk_eco) and perk_car.has_upgrade(uid), "Garage .122 installs '%s'" % uid)
	perk_car.hull_health_pct = 50.0
	_check(perk_car.repair_cost(25) < perk_car.repair_cost(0), "Прекрасная Галина perk discounts repairs (%d vs %d)" % [perk_car.repair_cost(25), perk_car.repair_cost(0)])
	_check(is_equal_approx(perk_car.fuel_discount_mult(25), 0.85) and is_equal_approx(perk_car.race_bonus_mult(25), 0.15), "Sharynin (-15%% fuel) and Karpyza (+15%% race) perks activate at rep >= 20")
	_check(not perk_car.has_rf_antijammer() and perk_car.buy_upgrade("gnss_filter", perk_eco, "bronka") and perk_car.has_rf_antijammer(), "Nikita Konkin GPS/ГЛОНАСС filter is bought at Bronka, not granted by rep or mission")
	if truck.oborbot != null:
		truck.oborbot.ram_upgrade_installed = true
		truck.oborbot.set_tokens(10.0)
		await process_frame
		_check(not truck.oborbot.is_q4() and truck.oborbot.current_mood != OborbotController.MOOD_Q4, "RAM +8 GB upgrade keeps Oborbot out of Q4 glitch at 10%% tokens")
		truck.oborbot.set_tokens(3.0)
		await process_frame
		_check(truck.oborbot.is_q4() and truck.oborbot.current_mood == OborbotController.MOOD_Q4, "RAM +8 GB upgrade still enters Q4 glitch below 5%% tokens")
	var w_hud := HudController.new()
	w_hud.add_rose_postcard()
	w_hud.add_rose_postcard()
	w_hud.frost_level = 0.8
	var wiped_cnt := w_hud.trigger_wipers()
	_check(wiped_cnt == 2 and w_hud.rose_postcards.is_empty() and w_hud.frost_level == 0.0 and w_hud.wiper_timer > 0.0, "Windshield wipers clear rose postcards and frost (%d wiped)" % wiped_cnt)
	w_hud.scam = ScamRadio.new()
	w_hud.scam.ring()
	w_hud.show_quote("Миха", "Проверка микрофона")
	w_hud.show_quote("Никита Конкин", "Связь на 15 канале чистая")
	w_hud.show_quote("ОБОРБОТ", "Все восемь площадок в эфире")
	_check(w_hud.scam.duel != null and DispatchUI.TABS.size() == 5 and w_hud.chat_message_count() == 2, "Scammer banner, 5-tab DispatchUI and bottom-right radio chat feed ready (%d msgs)" % w_hud.chat_message_count())
	w_hud.free()
	perk_car.free()

	cargo.queue_free()
	truck.queue_free()
	story.queue_free()
	career.queue_free()
	landmarks.queue_free()
	world.queue_free()


func _park_on_hill(truck: TruckController, world: WorldBuilder) -> void:
	var start := Vector3(HILL.x, world.sample_height(HILL.x, HILL.y) + 0.40, HILL.y)
	truck.teleport(start, atan2(-DOWNHILL.x, -DOWNHILL.y))


func _test_hill_hold(truck: TruckController, world: WorldBuilder) -> void:
	truck.set_test_controls(0.0, 0.0, true)
	_park_on_hill(truck, world)
	for i in 130:
		await physics_frame
	var parked := truck.global_position
	var gap := truck.measure_wheel_ground_gap()
	var all_on_road := truck._wheels.all(func(w: TruckController.Wheel) -> bool:
		return w.ray.is_colliding() and w.ray.get_collider() == world.get_node("AsphaltCollider"))
	_check(all_on_road and gap >= 0.0 and gap < 0.01, "Suspension contacts visible asphalt (gap=%.4f m)" % gap)
	for i in 300:
		await physics_frame
	var moved := parked.distance_to(truck.global_position)
	_check(absf(truck.body_pitch_deg) > 5.0 and moved < 0.01, "Handbrake holds for five seconds on a hill (drift=%.5f m)" % moved)
	truck.set_test_controls(0.85, 0.0, false)
	for i in 45:
		await physics_frame
	_check(truck.global_position.distance_to(parked) > 0.5, "Releasing the handbrake restores motion")
	truck.clear_test_controls()


func _test_physics() -> void:
	var world := WorldBuilder.new()
	get_root().add_child(world)
	var truck := TruckController.new()
	truck.world = world
	get_root().add_child(truck)
	truck.teleport(world.spawn_pos, 0.0)
	await create_timer(0.15).timeout
	var stable := true
	for i in 60:
		await physics_frame
		var position := truck.global_position
		if not is_finite(position.x) or not is_finite(position.y) or not is_finite(position.z):
			stable = false
			break
	_check(stable, "ZIL position stays finite over 60 physics ticks")
	var final_position := truck.global_position
	_check(final_position.y > -5.0, "ZIL does not fall through terrain")
	_check(absf(final_position.y - world.spawn_pos.y) < 15.0, "ZIL settles near spawn height")
	var z_gap := truck.measure_wheel_ground_gap()
	_check(z_gap >= 0.0 and z_gap < 0.06, "ZIL settled wheel bottom sits flush on terrain (gap=%.3f m)" % z_gap)
	var ride_err := truck.measure_chassis_ride_error()
	_check(ride_err < 0.09, "ZIL chassis sits at true ride height with no levitation (err=%.3f m)" % ride_err)

	_check(truck._wheels.all(func(w: TruckController.Wheel) -> bool:
		return w.ray.is_colliding() and w.ray.get_collider() == world.get_node("GarageApronCollider")),
		"Spawn tires sit on the garage apron")
	await _test_hill_hold(truck, world)
	truck.teleport(world.spawn_pos, 0.0)
	# Steering wheel spin axis test: shaft (local Y) stays fixed while spoke (local X) rotates.
	var sw: Node3D = truck._steering_node
	var rest_y: Vector3 = sw.basis.y.normalized()
	var rest_x: Vector3 = sw.basis.x.normalized()
	truck.set_test_controls(0.0, -1.0)
	for i in 25:
		await physics_frame
	var turned_y: Vector3 = sw.basis.y.normalized()
	var turned_x: Vector3 = sw.basis.x.normalized()
	_check(rest_y.dot(turned_y) > 0.995 and rest_x.dot(turned_x) < 0.85, "SteeringWheel spins around its tilted column shaft (shaft_dot=%.4f, spoke_dot=%.3f)" % [rest_y.dot(turned_y), rest_x.dot(turned_x)])

	# Airborne jump droop check: rear wheels stay tied to axle (droop <= 0.06 m).
	truck.teleport(world.spawn_pos + Vector3(0.0, 5.0, 0.0), 0.0)
	truck.set_test_controls(0.0, 0.0, true)
	truck.linear_velocity = Vector3(0.3, 0.0, 0.0)
	for i in 18:
		await physics_frame
	_check(not truck.axis_lock_linear_x and truck.linear_velocity.x > 0.20, "Handbrake leaves an airborne truck free to move")
	var max_air_droop := 0.0
	for wheel in truck._wheels:
		max_air_droop = maxf(max_air_droop, absf(wheel.node.position.y - wheel.rest_pos.y))
	_check(max_air_droop <= 0.062, "Airborne jump wheels stay attached to solid axle (max_droop=%.3f m)" % max_air_droop)

	# Gentle/moderate turn check: normal driving must stay planted without accidental drift or excessive roll!
	truck.teleport(Vector3(-800.0, 0.3, 1000.0), 0.0)
	truck.set_test_controls(0.75, 0.0, false)
	for i in 65:
		await physics_frame
	truck.set_test_controls(0.55, 0.35, false)
	var max_gentle_roll := 0.0
	var max_gentle_drift := 0.0
	for i in 35:
		await physics_frame
		max_gentle_roll = maxf(max_gentle_roll, absf(truck.body_roll_deg))
		max_gentle_drift = maxf(max_gentle_drift, absf(truck.drift_angle_deg))
	_check(max_gentle_roll <= 2.8 and max_gentle_drift < 11.0, "Normal cornering stays planted without accidental drift or excessive roll (roll=%.1f deg, slip=%.1f deg)" % [max_gentle_roll, max_gentle_drift])

	# High-speed sharp-turn anti-roll + visible body roll + winter drift & counter-steer test on flat ice!
	truck.teleport(Vector3(-800.0, 0.3, 1000.0), 0.0)
	truck.set_test_controls(1.0, 0.0, false)
	for i in 85:
		await physics_frame
	# Tap handbrake while turning right to kick the tail out into a drift, then hold on throttle.
	truck.set_test_controls(0.0, 1.0, true)
	var min_up_y := 1.0
	var max_drift_deg := 0.0
	var max_roll_deg := 0.0
	var drifted := false
	for i in 22:
		await physics_frame
		min_up_y = minf(min_up_y, truck.global_transform.basis.y.y)
		max_drift_deg = maxf(max_drift_deg, absf(truck.drift_angle_deg))
		max_roll_deg = maxf(max_roll_deg, absf(truck.body_roll_deg))
		drifted = drifted or truck.is_drifting
	truck.set_test_controls(1.0, 1.0, false)
	for i in 68:
		await physics_frame
		min_up_y = minf(min_up_y, truck.global_transform.basis.y.y)
		max_drift_deg = maxf(max_drift_deg, absf(truck.drift_angle_deg))
		max_roll_deg = maxf(max_roll_deg, absf(truck.body_roll_deg))
		drifted = drifted or truck.is_drifting
	_check(min_up_y > 0.85, "ZIL stays upright during hard high-speed drifting (min_up_y=%.3f)" % min_up_y)
	_check(max_roll_deg >= 2.2 and max_roll_deg <= 11.0, "ZIL leans realistically in hard corners without flipping (peak_roll=%.1f deg)" % max_roll_deg)
	_check(drifted and max_drift_deg >= 14.0 and max_drift_deg <= 68.0, "ZIL enters a controllable winter handbrake/throttle drift (peak=%.1f deg)" % max_drift_deg)
	var before_catch := absf(truck.drift_angle_deg)
	var catch_steer := 1.0 if truck.drift_angle_deg > 0.0 else -1.0
	truck.set_test_controls(0.5, catch_steer, false)
	for i in 45:
		await physics_frame
		min_up_y = minf(min_up_y, truck.global_transform.basis.y.y)
	var after_catch := absf(truck.drift_angle_deg)
	_check(after_catch < before_catch or after_catch < 16.0, "Counter-steering smoothly catches and recovers ZIL drift (%.1f -> %.1f deg)" % [before_catch, after_catch])

	# Heavy cargo suspension sag test (non-critical visible rear/chassis sag under 4200 kg load).
	truck.clear_test_controls()
	truck.teleport(Vector3(-800.0, 0.25, 1000.0), 0.0)
	for i in 50:
		await physics_frame
	var empty_y := truck.global_position.y
	truck.set_cargo_load_kg(4200.0)
	for i in 55:
		await physics_frame
	var loaded_y := truck.global_position.y
	var cargo_sag := empty_y - loaded_y
	var loaded_gap := truck.measure_wheel_ground_gap()
	_check(cargo_sag >= 0.035 and cargo_sag <= 0.115, "Heavy 4200 kg cargo visibly sags ZIL suspension without bottoming out (sag=%.3f m)" % cargo_sag)
	_check(loaded_gap >= 0.0 and loaded_gap < 0.05, "Loaded ZIL tires remain flush on ground during cargo sag (gap=%.3f m)" % loaded_gap)
	truck.set_cargo_load_kg(0.0)
	# Verify 3-wheel Rutrike Reys sits level, holds straight course, and leans LESS than heavy ZIL!
	truck.setup_vehicle(1)
	truck.teleport(Vector3(-800.0, 0.2, 1000.0), 0.0)
	for i in 55:
		await physics_frame
	var r_gap := truck.measure_wheel_ground_gap()
	var r_pitch := absf(truck.global_rotation_degrees.x)
	var r_axle_sep := 0.0
	for wheel in truck._wheels:
		r_axle_sep = maxf(r_axle_sep, absf(wheel.node.position.y - wheel.rest_pos.y))
	_check(r_gap >= 0.0 and r_gap < 0.04, "Rutrike 3x2 all wheels sit flush on surface (gap=%.3f m)" % r_gap)
	_check(r_pitch < 2.5, "Rutrike 3x2 sits level with balanced COM (pitch=%.2f deg)" % r_pitch)
	_check(r_axle_sep <= 0.03, "Rutrike wheels stay locked to rear differential axle (sep=%.3f m)" % r_axle_sep)
	# Straight-line tracking + full-lock cornering stability test on Rutrike 750 kg!
	truck.set_test_controls(0.85, 0.0, false)
	for i in 60:
		await physics_frame
	var r_straight_yaw := absf(rad_to_deg(truck.global_rotation.y))
	_check(r_straight_yaw < 3.5, "Rutrike 3x2 holds straight course under acceleration (yaw_err=%.2f deg)" % r_straight_yaw)
	truck.set_test_controls(0.75, 1.0, false)
	var r_max_roll := 0.0
	var r_max_yaw_rate := 0.0
	var r_min_up := 1.0
	for i in 55:
		await physics_frame
		r_max_roll = maxf(r_max_roll, absf(truck.body_roll_deg))
		r_max_yaw_rate = maxf(r_max_yaw_rate, absf(truck.angular_velocity.y))
		r_min_up = minf(r_min_up, truck.global_transform.basis.y.y)
	_check(r_min_up > 0.98 and r_max_roll <= 4.0 and r_max_yaw_rate < 2.2, "Rutrike 3x2 turns smoothly without spinning or over-rolling (roll=%.1f deg, yaw_rate=%.2f rad/s)" % [r_max_roll, r_max_yaw_rate])
	_check(r_max_roll < max_roll_deg, "Heavier ZIL-130 rolls more than lighter Rutrike (ZIL=%.1f deg > Rutrike=%.1f deg)" % [max_roll_deg, r_max_roll])
	truck.set_test_controls(0.6, 0.0, false)
	for i in 35:
		await physics_frame
	_check(absf(truck.angular_velocity.y) < 0.15, "Releasing steering stabilizes Rutrike onto a straight course (yaw_rate=%.3f rad/s)" % absf(truck.angular_velocity.y))

	truck.clear_test_controls()
	truck.queue_free()
	world.queue_free()
