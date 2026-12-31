extends SceneTree
## Verifies Tier 1, Tier 3, Option A, and Option B 2D/3D art assets and UI hooks.

const UiArt := preload("res://scripts/ui_art.gd")
const CabProps := preload("res://scripts/cab_props.gd")
const RouteProps := preload("res://scripts/route_props.gd")
const WorkshopHall := preload("res://scripts/workshop_hall.gd")
const VehicleLabels := preload("res://scripts/vehicle_labels.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_core_textures()
	_check_hud_avatars()
	_check_game_menu_artwork()
	_check_workshop_and_cab_props()
	_check_world_and_road_art()
	print("Art asset failures ", failures)
	quit(1 if failures else 0)


func _check_core_textures() -> void:
	for path: String in [
		UiArt.MENU_KEY_ART,
		UiArt.ENDING_OFFER,
		UiArt.ENDING_CITY,
		UiArt.ENDING_RING,
		UiArt.SCAMMER_AVATAR,
		UiArt.GOVNAR_BADGE,
		UiArt.PASS_STICKER,
		UiArt.DASH_MEMO,
		UiArt.MEHA_PHONE_SCREEN,
		"res://assets/textures/tire_tread.png",
		"res://assets/textures/azs_cabinet_492.png",
		"res://icon.png",
	]:
		_check(UiArt.load_texture(path) != null, "Missing texture: " + path)
	for medal in Achievements.MEDALS:
		_check(UiArt.medal_texture(String(medal.id)) != null, "Missing medal icon: " + String(medal.id))
	for i in UiArt.POSTCARD_PATHS.size():
		_check(UiArt.postcard_texture(i) != null, "Missing rose postcard #%d" % (i + 1))
	for i in TruckController.VEHICLES.size():
		var photo := UiArt.load_texture("res://assets/ui/vehicles/%d.jpg" % i)
		_check(photo != null and photo.get_size() == Vector2(960, 540), "Missing or cropped photo of " + TruckController.VEHICLES[i].name)
	for poster_id: String in [
		"petroelektrosbyt", "megalopolis", "elochny_dvorik", "subnet_122", "kaspersky_2033", "safety_ice",
		"harnes_s", "meha_546", "bitrix_mcp", "design_s",
	]:
		_check(UiArt.poster_texture(poster_id) != null, "Missing poster: " + poster_id)
	for decal_id: String in [
		"coe_elochny", "uaz_meha", "rutrike_seo", "trailer_projects", "van_design", "door_meha", "tesla_docs",
	]:
		_check(UiArt.decal_texture(decal_id) != null, "Missing vehicle decal: " + decal_id)
	for company_id: String in ["player", "sharynin", "karpyza", "konkin", "galina"]:
		_check(UiArt.emblem_texture(company_id) != null, "Missing TK emblem: " + company_id)
	for sign_id: String in ["speed_60", "speed_40", "slippery", "thin_ice", "rovers", "azs", "no_gps", "kpp"]:
		_check(UiArt.sign_texture(sign_id) != null, "Missing GOST sign: " + sign_id)


func _check_hud_avatars() -> void:
	var hud := HudController.new()
	var bot := OborbotController.new()
	hud.oborbot = bot
	root.add_child(hud)
	root.add_child(bot)
	for speaker: String in [
		"Миха", "Оборбот", "Дмитрий Шарынин", "Максим Карпыза",
		"Никита Конкин", "Прекрасная Галина", "Американский дед",
		"Боря", "Радио-скаммер", "Инспектор ДПС",
	]:
		_check(hud.get_speaker_avatar(speaker) != null, "Missing speaker avatar: " + speaker)
	var seen: Dictionary = {}
	for mood: String in [OborbotController.MOOD_ONLINE, OborbotController.MOOD_HAPPY, OborbotController.MOOD_OVERHEAT, OborbotController.MOOD_Q4]:
		bot.current_mood = mood
		var tex := hud.get_speaker_avatar("Оборбот")
		_check(tex != null, "Missing Oborbot mood avatar: " + mood)
		if tex != null:
			seen[tex.get_rid()] = true
	_check(seen.size() == 4, "Oborbot mood avatars did not produce 4 distinct textures (%d)" % seen.size())
	hud.add_rose_postcard()
	_check(hud.rose_postcards.size() == 1 and hud.rose_postcards[0].has("variant"), "Rose postcard missing variant index")
	hud.free()
	bot.free()


func _check_game_menu_artwork() -> void:
	var settings := GraphicsSettings.new()
	var menu := GameMenu.new(settings)
	root.add_child(menu)
	menu.open(true, false)
	_check(menu._backdrop.visible and menu._backdrop.texture != null, "Start menu key art not visible")
	menu.open(false, true)
	_check(not menu._backdrop.visible, "Pause menu kept key art visible over gameplay")
	menu.page("TEST", "BODY", {"OK": func(): pass}, 0.5, UiArt.ENDING_RING)
	_check(menu._art_frame.visible and menu._artwork.texture != null, "Ending artwork frame not visible")
	menu.close()
	menu.free()


func _check_workshop_and_cab_props() -> void:
	var hall := WorkshopHall.new("kronstadt")
	root.add_child(hall)
	_check(hall.get_node_or_null("PosterPetroelektrosbyt") != null, "Workshop missing PosterPetroelektrosbyt")
	_check(hall.get_node_or_null("PosterSubnet122") != null, "Workshop missing PosterSubnet122")
	_check(hall.get_node_or_null("PosterHarnesS") != null, "Workshop missing PosterHarnesS")
	_check(hall.get_node_or_null("PosterMeha546") != null, "Workshop missing PosterMeha546")
	_check(hall.get_node_or_null("PosterBitrixMcp") != null, "Workshop missing PosterBitrixMcp")
	_check(hall.get_node_or_null("PosterDesignS") != null, "Workshop missing PosterDesignS")
	_check(hall.get_node_or_null("StickerGovnarShlyapa") != null, "Workshop missing StickerGovnarShlyapa")
	hall.free()

	var pad := Node3D.new()
	root.add_child(pad)
	CabProps.populate(pad)
	var props := pad.get_node_or_null("CabProps")
	_check(props != null and props.get_node_or_null("Thermos") != null and props.get_node_or_null("BlueTape") != null and props.get_node_or_null("OborbotCables") != null and props.get_node_or_null("MehaPhone/Screen") != null, "CabProps missing expected 3D cab ornaments")
	pad.free()

	for path: String in [
		"res://assets/models/vehicles/chevrolet_coe.glb",
		"res://assets/models/vehicles/uaz_452.glb",
		"res://assets/models/vehicles/rutrike_reys.glb",
		"res://assets/models/vehicles/tesla_semi_ev.glb",
	]:
		var holder := Node3D.new()
		VehicleLabels.apply(holder, path)
		_check(holder.get_node_or_null("VehicleLabels/SideLeft") != null and holder.get_node_or_null("VehicleLabels/SideRight") != null, "Missing VehicleLabels for " + path)
		holder.free()
	var tr_holder := Node3D.new()
	VehicleLabels.apply_trailer(tr_holder, "curtain")
	_check(tr_holder.get_node_or_null("VehicleLabels/SideLeft") != null and tr_holder.get_node_or_null("VehicleLabels/SideRight") != null, "Missing VehicleLabels for curtain trailer")
	tr_holder.free()

	var fx := WheelEffects.new()
	root.add_child(fx)
	_check(fx.get_node_or_null("ExhaustSteam") != null, "WheelEffects missing ExhaustSteam")
	_check(fx._tracks.instance_count == WheelEffects.TRACK_CAPACITY and WheelEffects.TRACK_CAPACITY >= 480, "WheelEffects track capacity below 480")
	fx.free()


func _check_world_and_road_art() -> void:
	var world := WorldBuilder.new()
	root.add_child(world)
	var garage := world.get_node_or_null("SestroretskGarage")
	var azs := world.get_node_or_null("AZS14")
	_check(garage != null and garage.get_node_or_null("GarageProps") != null, "SestroretskGarage missing GarageProps")
	_check(azs != null and azs.get_node_or_null("AzsProps/TransformerCabinet492") != null, "AZS14 missing TransformerCabinet492")

	_check(_wall_z(garage) < garage.get_node("GarageProps/GarageNoticePoster").position.z, "The garage poster does not stand clear of the wall")

	var infra := RoadInfrastructure.new()
	root.add_child(infra)
	infra.build_all(world)
	var gost := infra.get_node_or_null("GostRoadSigns")
	var boards := infra.get_node_or_null("RoadsideBillboards")
	_check(gost != null and gost.get_child_count() >= 10, "RoadInfrastructure missing GostRoadSigns")
	_check(boards != null and boards.get_child_count() == 10, "RoadInfrastructure missing 10 RoadsideBillboards")
	for board: Node3D in boards.get_children():
		var at := board.global_position
		var road := world.nearest_road_point(at)
		road.y = at.y
		_check(not world.is_built(at), "%s overlaps a building" % board.name)
		_check(at.distance_to(road) >= 12.0, "%s is too close to the roadway" % board.name)
		_check(absf(board.global_basis.z.dot(at.direction_to(road))) > 0.5, "%s faces away from passing vehicles" % board.name)
	infra.free()
	world.free()


func _wall_z(garage: Node3D) -> float:
	var front := -INF
	var poster: MeshInstance3D = garage.get_node("GarageProps/GarageNoticePoster")
	var half := (poster.mesh as QuadMesh).size * 0.5
	for part: MeshInstance3D in garage.find_children("*", "MeshInstance3D", true, false):
		if part.owner == null:
			continue
		var place := garage.global_transform.affine_inverse() * part.global_transform
		var solid := part.mesh.generate_triangle_mesh()
		for corner: Vector2 in [Vector2.ZERO, half, -half, Vector2(half.x, -half.y), Vector2(-half.x, half.y)]:
			var from := poster.position + Vector3(corner.x, corner.y, 2.0)
			var hit := solid.intersect_ray(place.affine_inverse() * from, place.basis.inverse() * Vector3.FORWARD)
			if not hit.is_empty():
				front = maxf(front, (place * hit.position).z)
	print("Garage wall front ", front)
	return front


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
