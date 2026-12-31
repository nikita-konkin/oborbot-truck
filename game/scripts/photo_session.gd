extends Node
## Takes the developer screenshots of the game and quits.
##
## A session is chosen by a command line flag. The flag also keeps the player's
## save untouched, see main.gd.

const MainGame := preload("res://scripts/main.gd")
const SESSIONS := {
	"--capture-north-showcase": "_shoot_north",
	"--capture-vr-showcase": "_shoot_visor",
	"--capture-landmarks-showcase": "_shoot_landmarks",
	"--capture-roads-gallery": "_shoot_roads",
	"--capture-screenshots": "_shoot_tour",
}

var _game: MainGame


func _init(game: MainGame) -> void:
	_game = game


func shoot(flags: PackedStringArray) -> void:
	if DisplayServer.get_name() == "headless":
		push_warning("Capture skipped under headless renderer")
		get_tree().quit(0)
		return
	for flag: String in SESSIONS:
		if flag in flags:
			call(SESSIONS[flag])
			return


func _shoot_north() -> void:
	const FOLDER := "res://screenshots/north/"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FOLDER))
	await get_tree().process_frame
	_game.weather.set_blizzard(false)
	_game.economy.hour = 9.0
	_game.truck.setup_vehicle(5)
	_game.cargo.clear_cargo(_game.truck)
	_game.hud.visible = false
	_game.story.from_save_dict({"campaign_version": 2, "current_mission_idx": 10, "mission_stage": "IDLE"})
	_game.story.start_next_mission(_game.truck.global_position, _game.world)
	var world := _game.world
	var last := world.poi_position("pesochny_azs")
	for id: String in Settlement.NORTH:
		var goal := world.poi_position(id)
		var route := _game.route_planner.compute_route(last, goal)
		var index := route.size() - 1
		var distance := 95 if id == "sertolovo" else 52
		while index > 0 and route[index].distance_to(route[-1]) < distance:
			index -= 1
		var road := Vector3(route[index].x, 0, route[index].y)
		var yaw := _game._yaw_toward(goal - road)
		_game.relocate_truck(world.above_ground(road, 0.4), yaw)
		await _settle()
		await _capture(FOLDER + id + ".png")
		_game.relocate_truck(world.above_ground(goal, 0.4), yaw)
		await _settle()
		last = goal
	get_tree().quit(0)


func _shoot_tour() -> void:
	await get_tree().create_timer(0.6).timeout
	var screenshots_dir := ProjectSettings.globalize_path("res://screenshots")
	DirAccess.make_dir_recursive_absolute(screenshots_dir)

	# Shot 1 — ZIL-130 loaded with glowing New Year Spruce Trees (ЕЛ-000007) at Sestroretsk AZS №14.
	_game.truck.setup_vehicle(0)
	_game.cargo.set_cargo("trees", 2800.0, _game.truck)
	var azs_pos := Vector3(71.0, _game.world.sample_height(71.0, 118.0) + 0.25, 118.0)
	_game.truck.set_chase_view(0.58, 0.22, 10.5)
	_game.relocate_truck(azs_pos, _game._yaw_toward(Vector3(83.24, 0.0, 133.58) - azs_pos))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_01_zil_cargo_trees_sestroretsk.png")

	# Shot 2 — Drive-Through Underwater Tunnel S-1 with sodium ceiling lights & clearance portal!
	var t_dir: Vector3 = _game.world.passage.frame.basis.z
	var t_entry := _game.world.above_ground(_game.landmarks.get_tunnel_center() - t_dir * (_game.world.passage.HALF + 40), 0.35)
	_game.truck.set_chase_view(0.18, 0.16, 11.5)
	_game.relocate_truck(t_entry, _game._yaw_toward(t_dir))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_02_tunnel_s1_drive_through.png")

	# Shot 3 — Northern Dam Flood-Gate Sluice Gantry with KAMAZ-54901 + 3-axle Curtain Trailer!
	_game.truck.setup_vehicle(4)
	_game.cargo.clear_cargo(_game.truck)
	var dps_pos := _game.world.poi_position("dam_dps_post")
	var dps_app := Vector3(dps_pos.x + 28.0, _game.world.sample_height(dps_pos.x + 28.0, dps_pos.z + 6.0) + 0.3, dps_pos.z + 6.0)
	_game.truck.set_chase_view(0.45, 0.22, 17.0)
	_game.relocate_truck(dps_app, _game._yaw_toward(dps_pos - dps_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_03_dam_sluice_gantry.png")

	# Shot 4 — Bronka «Кладбище старого железа» with Ural-4320 carrying glowing relic server racks!
	_game.truck.setup_vehicle(3)
	_game.cargo.set_cargo("servers", 3200.0, _game.truck)
	var br_pos := _game.world.poi_position("bronka")
	var br_app := Vector3(br_pos.x + 12.0, _game.world.sample_height(br_pos.x + 12.0, br_pos.z + 14.0) + 0.3, br_pos.z + 14.0)
	_game.truck.set_chase_view(0.55, 0.24, 13.5)
	_game.relocate_truck(br_app, _game._yaw_toward(br_pos - br_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_04_bronka_metal_graveyard.png")

	# Shot 5 — Мыс Риф / Кристальный остров Finale (Fort Rif, Lighthouse, 14m New Year Crystal Spruce)!
	_game.truck.setup_vehicle(0)
	_game.cargo.set_cargo("trees", 4200.0, _game.truck)
	var rif_pos := _game.world.poi_position("crystal_island")
	var rif_app := Vector3(rif_pos.x + 12.0, _game.world.sample_height(rif_pos.x + 12.0, rif_pos.z + 12.0) + 0.3, rif_pos.z + 12.0)
	_game.truck.set_chase_view(0.48, 0.20, 14.5)
	_game.relocate_truck(rif_app, _game._yaw_toward(rif_pos - rif_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_05_crystal_island_finale.png")

	# Shot 6 — Pre-baked 1024x1024 Full Neva Bay Tactical Map (Tab) showing DUAL GPS Routes!
	_game.relocate_truck(_game.world.spawn_pos, 0.0)
	var kron_pos := _game.world.poi_position("kronstadt")
	var zel_pos := _game.world.poi_position("zelenogorsk")
	_game.map_overlay.set_waypoint(zel_pos)
	_game.map_overlay.set_selected_route(_game.route_planner.compute_route(_game.world.spawn_pos, zel_pos, false))
	var target_r := _game.route_planner.compute_route(_game.world.spawn_pos, kron_pos, false)
	_game.map_overlay.set_target_route(true, kron_pos, target_r, "ЦЕЛЬ · " + WorldBuilder.KRONSTADT_GARAGE_NAME)
	_game.map_overlay.set_open(true)
	await _settle()
	await _capture("res://screenshots/shot_06_full_neva_bay_map.png")
	_game.map_overlay.set_open(false)

	# Shot 7 — Live 30-vehicle real 3D GLB traffic encounter on Neva Bay highway.
	if _game.traffic != null and not _game.traffic.get_vehicle_positions().is_empty():
		var tv_pos := _game.traffic.get_vehicle_positions()[0]
		var cam_from := Vector3(tv_pos.x + 12.0, _game.world.sample_height(tv_pos.x + 12.0, tv_pos.z + 10.0) + 0.3, tv_pos.z + 10.0)
		_game.truck.setup_vehicle(0)
		_game.cargo.clear_cargo(_game.truck)
		_game.truck.set_chase_view(0.32, 0.22, 13.0)
		_game.relocate_truck(cam_from, _game._yaw_toward(tv_pos - cam_from))
		_game.truck.camera_mode = 0
		await _settle()
		await _capture("res://screenshots/shot_07_real_3d_traffic.png")

	# Shot 8 — Elevated ZSD Over-Water Viaduct & Illuminated Toll Gate 6A Portal.
	if _game.landmarks != null and not _game.landmarks.get_zsd_gate_positions().is_empty():
		_game.landmarks.set_zsd_gates_open(true)
		var ramp_pt := _game.landmarks.get_zsd_north_ramp_point()
		var gate_pt := _game.landmarks.get_zsd_gate_positions()[0]
		var zsd_from := ramp_pt + Vector3(0.0, 0.35, 0.0)
		_game.truck.setup_vehicle(4)
		_game.cargo.clear_cargo(_game.truck)
		_game.truck.set_chase_view(0.24, 0.16, 15.5)
		_game.relocate_truck(zsd_from, _game._yaw_toward(gate_pt - zsd_from))
		_game.truck.camera_mode = 0
		await _settle()
		await _capture("res://screenshots/shot_08_zsd_viaduct_and_signposts.png")

	# Shot 9 — VR Visor HUD + Live GPS Minimap + Mikha Avatar + 4 ТК Rival SOS + Blizzard & Roof Lightbar!
	if _game.rivals != null and _game.weather != null:
		_game.weather.set_blizzard(true)
		_game.weather.blizzard_intensity = 0.85
		_game.truck.setup_vehicle(0)
		_game.truck.set_roof_lightbar(true)
		_game.rivals.trigger_sos(3)
		var sos_info := _game.rivals.get_active_sos_info()
		if not sos_info.is_empty():
			var sp: Vector3 = sos_info.pos
			var approach := Vector3(sp.x + 11.0, _game.world.sample_height(sp.x + 11.0, sp.z + 11.0) + 0.3, sp.z + 11.0)
			_game.truck.set_chase_view(0.35, 0.18, 12.5)
			_game.relocate_truck(approach, _game._yaw_toward(sp - approach))
			_game.truck.camera_mode = 0
			_game.hud.show_quote("Миха", _game.mikha.pick_line("startup", false, 0.0))
			await _settle()
			await _capture("res://screenshots/shot_09_vr_visor_minimap_blizzard.png")
		_game.weather.set_blizzard(false)

	# Shot 10 — 1st-person ZIL-130 cab: 2-bone IK hands on turned steering wheel, bottom-right radio chat, wipers & S-1 RF jammer!
	_game.truck.setup_vehicle(0)
	_game.cargo.clear_cargo(_game.truck)
	_game.truck.has_dflash_turbo = true
	_game.truck.turbo_heat_pct = 54.0
	var s1_pos := _game.world.poi_position("tunnel_s1")
	var s1_app := Vector3(s1_pos.x + 15.0, _game.world.sample_height(s1_pos.x + 15.0, s1_pos.z + 15.0) + 0.3, s1_pos.z + 15.0)
	_game.relocate_truck(s1_app, _game._yaw_toward(s1_pos - s1_app))
	_game.truck.camera_mode = 1
	_game.truck.set_test_controls(0.25, 0.52)
	_game.hud.rf_jammed = true
	_game.hud.frost_level = 0.55
	_game.hud.add_rose_postcard()
	_game.hud.wiper_timer = 0.42
	_game.hud.show_medal("«Мясо с багами — сигнал на всю губу»", "Посигналить советским клаксоном (Q / K)")
	_game.hud.show_quote("Миха", _game.mikha.pick_line("horn", false, 0.0))
	_game.hud.show_quote("Никита Конкин", "Миха, у С-1 снова глушилка — держись правой полосы, в Бронке есть фильтр для Оборбота.")
	_game.hud.show_quote("ОБОРБОТ", "Все 8 площадок в эфире! Руль крутится чётко, донаты на токены уже летят.")
	await _settle()
	_game.hud.wiper_timer = 0.42
	await _capture("res://screenshots/shot_10_cab_driver_wipers_jammer.png")
	_game.truck.clear_test_controls()
	_game.hud.rf_jammed = false
	_game.hud.frost_level = 0.0
	_game.hud.wiper_timer = 0.0
	_game.hud.rose_postcards.clear()

	# Shot 11 — Sestroretsk main highway + perpendicular forest_trail junction (verifies clean cross-type join, zero stubs/gaps).
	var j_best := Vector3(-57.1, _game.world.sample_height(-57.1, 522.8), 522.8)
	_game.truck.setup_vehicle(0)
	_game.cargo.clear_cargo(_game.truck)
	var j_app := Vector3(j_best.x + 22.0, _game.world.sample_height(j_best.x + 22.0, j_best.z + 18.0) + 0.3, j_best.z + 18.0)
	_game.truck.set_chase_view(0.10, 0.44, 17.5)
	_game.relocate_truck(j_app, _game._yaw_toward(j_best - j_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_11_sestroretsk_intersection.png")

	# Shot 12 — Sestroretsk downtown asphalt crossroad (verifies zero black discs and clean asphalt-to-asphalt merge).
	var a_best := Vector3(247.0, 0.0, 158.0)
	var a_best_d := INF
	for junc: Dictionary in _game.world._junctions:
		if String(junc.get("kind", "")) == "forest_trail":
			continue
		var jp := Vector3(float(junc.get("x", 0.0)), float(junc.get("y", 0.0)), float(junc.get("z", 0.0)))
		var d := Vector2(jp.x - 40.0, jp.z - 160.0).length()
		if d < a_best_d:
			a_best_d = d
			a_best = jp
	var a_app := Vector3(a_best.x, _game.world.sample_height(a_best.x, a_best.z + 24.0) + 0.3, a_best.z + 24.0)
	_game.truck.set_chase_view(0.10, 0.42, 16.5)
	_game.relocate_truck(a_app, _game._yaw_toward(a_best - a_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/shot_12_sestroretsk_asphalt_crossroad.png")

	print("Screenshots captured to ", screenshots_dir)
	get_tree().quit(0)


func _shoot_roads() -> void:
	var gallery_dir := ProjectSettings.globalize_path("res://screenshots/roads_gallery")
	DirAccess.make_dir_recursive_absolute(gallery_dir)
	await get_tree().process_frame
	await get_tree().process_frame
	_game.truck.setup_vehicle(0)
	_game.cargo.clear_cargo(_game.truck)
	_game.weather.set_blizzard(false)
	_game.world.update_time_of_day(1.4)
	var spots := [
		{"file": "road_01_sestroretsk_highway_trail.png", "x": -57.1, "z": 522.8, "ox": 22.0, "oz": 18.0, "label": "Сестрорецк · Трасса + грунтовка 90°"},
		{"file": "road_02_sestroretsk_town_t.png", "x": -84.5, "z": 173.7, "ox": 0.0, "oz": 25.0, "label": "Сестрорецк (город) · Т-перекрёсток + съезд"},
		{"file": "road_03_zelenogorsk_north.png", "x": -4338.1, "z": -3152.6, "ox": 18.0, "oz": 22.0, "label": "Зеленогорск (север) · Перекрёсток шоссе"},
		{"file": "road_04_gorskaya_dam_entry.png", "x": 141.4, "z": 1981.8, "ox": 12.0, "oz": -26.0, "label": "Горская · Въезд и развязка Дамбы КАД"},
		{"file": "road_05_kronstadt_island.png", "x": -3235.3, "z": 3314.4, "ox": 20.0, "oz": 18.0, "label": "Кронштадт (о. Котлин) · Городской перекрёсток"},
		{"file": "road_06_bronka_dam_south.png", "x": -4944.4, "z": 5910.6, "ox": 22.0, "oz": -18.0, "label": "Бронка · Южный переезд и съезд с Дамбы"},
		{"file": "road_07_peterhof_crossing.png", "x": -1198.6, "z": 7191.6, "ox": -18.0, "oz": 24.0, "label": "Петергоф · Южный перекрёсток шоссе"},
		{"file": "road_08_kpp_strelna.png", "x": 1249.2, "z": 8192.4, "ox": 22.0, "oz": 18.0, "label": "КПП «Стрельна» · Перекрёсток у шлюза ЗСД"},
	]
	for spot: Dictionary in spots:
		var tx := float(spot.x)
		var tz := float(spot.z)
		var ax := tx + float(spot.ox)
		var az := tz + float(spot.oz)
		var target := Vector3(tx, _game.world.sample_height(tx, tz), tz)
		var app := Vector3(ax, _game.world.sample_height(ax, az) + 0.35, az)
		_game.truck.set_chase_view(0.08, 0.48, 21.0)
		_game.relocate_truck(app, _game._yaw_toward(target - app))
		_game.truck.camera_mode = 0
		if _game.hud != null:
			_game.hud.show_notice(String(spot.label), "", 5.0)
		await _settle()
		await _capture("res://screenshots/roads_gallery/" + String(spot.file))
	print("Roads gallery captured to ", gallery_dir)
	get_tree().quit(0)


func _shoot_landmarks() -> void:
	var out_dir := ProjectSettings.globalize_path("res://screenshots/landmarks_showcase")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	await get_tree().process_frame
	_game.truck.setup_vehicle(0)
	_game.cargo.clear_cargo(_game.truck)
	_game.weather.set_blizzard(false)
	_game.world.update_time_of_day(1.4)

	# 1. Sestroretsk Garage (1:1 Blender brick garage with open gates & warm interior)
	var gar := _game.world.poi_position("sestroretsk_garage")
	var gar_app := Vector3(gar.x + 4.0, _game.world.sample_height(gar.x + 4.0, gar.z + 15.0) + 0.3, gar.z + 15.0)
	_game.truck.set_chase_view(0.22, 0.24, 13.5)
	_game.relocate_truck(gar_app, _game._yaw_toward(gar - gar_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/landmarks_showcase/01_garage_3d.png")

	# 2. AZS №14 (1:1 Blender canopy 4.5m clear, price totem 4.92, EV charger, warm kiosk + upgraded city behind)
	var azs := _game.world.poi_position("sestroretsk_azs")
	var azs_app := Vector3(azs.x - 10.0, _game.world.sample_height(azs.x - 10.0, azs.z + 14.0) + 0.3, azs.z + 14.0)
	_game.truck.set_chase_view(0.18, 0.22, 15.5)
	_game.relocate_truck(azs_app, _game._yaw_toward(azs - azs_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/landmarks_showcase/02_azs14_3d.png")

	# 3. Dam DPS Post (1:1 Blender octagonal radar booth + spinning dish + strobe + KAMAZ on Dam)
	var dps_pos := _game.world.dps_post_position
	var dps_road := _game.world.nearest_road_point(dps_pos)
	var dps_app := Vector3(dps_road.x + 14.0, _game.world.sample_height(dps_road.x + 14.0, dps_road.z + 10.0) + 0.3, dps_road.z + 10.0)
	_game.truck.setup_vehicle(4)
	_game.truck.set_chase_view(0.24, 0.22, 16.5)
	_game.relocate_truck(dps_app, _game._yaw_toward(dps_pos - dps_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/landmarks_showcase/03_dps_post_3d.png")

	# 4. Sestroretsk Upgraded City Skyline & Winter 2033 Atmosphere (dachas, panelkas, balconies, roofs, bloom)
	_game.truck.setup_vehicle(0)
	var city_pt := Vector3(-57.1, _game.world.sample_height(-57.1, 522.8), 522.8)
	var city_app := Vector3(city_pt.x + 22.0, _game.world.sample_height(city_pt.x + 22.0, city_pt.z + 18.0) + 0.3, city_pt.z + 18.0)
	_game.truck.set_chase_view(0.12, 0.32, 18.5)
	_game.relocate_truck(city_app, _game._yaw_toward(city_pt - city_app))
	_game.truck.camera_mode = 0
	await _settle()
	await _capture("res://screenshots/landmarks_showcase/04_city_buildings_atmosphere.png")

	print("Landmarks showcase captured to ", out_dir)
	get_tree().quit(0)


func _shoot_visor() -> void:
	var out_dir := ProjectSettings.globalize_path("res://screenshots/vr_showcase")
	DirAccess.make_dir_recursive_absolute(out_dir)
	await get_tree().process_frame
	await get_tree().process_frame
	_game.truck.setup_vehicle(0)
	_game.cargo.set_cargo("trees", 2400.0, _game.truck)
	_game.weather.set_blizzard(false)
	_game.world.update_time_of_day(1.4)
	_game._set_vr_visor(true, false)

	# 1. Exterior VR Visor ON — curved rim, top AR compass, 3D AR bracket over AZS №14, radial speedometer, optical minimap, AR chat!
	var azs := _game.world.poi_position("sestroretsk_azs")
	var app := Vector3(azs.x - 42.0, _game.world.sample_height(azs.x - 42.0, azs.z + 32.0) + 0.3, azs.z + 32.0)
	_game.map_overlay.set_waypoint(_game.world.poi_position("kronstadt"))
	_game._refresh_routes(true)
	_game.truck.set_chase_view(0.14, 0.22, 14.5)
	_game.relocate_truck(app, _game._yaw_toward(azs - app))
	_game.truck.camera_mode = 0
	_game.hud.show_quote("Миха", "Зырь, Оборбот, китайский визор «Орбита-2033» все заказы прямо на стекле рисует!")
	_game.hud.show_quote("Оборбот", "Прошивка v4.2 в строю: компас, 3D-рамка АЗС №14 и восемь площадок в эфире.")
	_game.hud.show_quote("Никита Конкин", "Миха, палитра огонь — в метель глаза не выжигает.")
	await _settle()
	await _capture("res://screenshots/vr_showcase/01_vr_visor_exterior.png")

	# 2. Inside ZIL-130 Cab — VR Visor ON with Michael's hands, Oborbot on dashboard & 3D AR bracket through windshield!
	_game.truck.camera_mode = 1
	_game.truck.set_test_controls(0.20, 0.45)
	await _settle()
	await _capture("res://screenshots/vr_showcase/02_vr_visor_cab.png")
	_game.truck.clear_test_controls()

	# 3. Unified Dispatch Terminal (J) styled in Baltic-ice / Sino-VR 2033 theme!
	_game.dispatch_ui.set_open(true)
	await _settle()
	await _capture("res://screenshots/vr_showcase/03_vr_dispatch_terminal.png")
	_game.dispatch_ui.set_open(false)

	# 4. VR Visor OFF (X) — clean cab comparison!
	_game._set_vr_visor(false, false)
	_game.truck.camera_mode = 1
	await _settle()
	await _capture("res://screenshots/vr_showcase/04_vr_visor_off_cab.png")

	print("VR showcase captured to ", out_dir)
	get_tree().quit(0)


func _settle() -> void:
	for i in 24:
		await get_tree().process_frame


func _capture(res_path: String) -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var abs_path := ProjectSettings.globalize_path(res_path)
	image.save_png(abs_path)
	print("Saved ", abs_path)
