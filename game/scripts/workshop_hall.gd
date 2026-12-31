extends Node3D
## Интерьер поста обслуживания с рабочим светом и кран-балкой.

const UiArt := preload("res://scripts/ui_art.gd")
const HALL_WIDTH := 28.0
const HALL_DEPTH := 30.0

var _materials: Dictionary = {}
var _site: String


func _init(site := "") -> void:
	_site = site


func _ready() -> void:
	_make_materials()
	_build_environment()
	_build_shell()
	_build_floor()
	_build_architecture()
	_build_service_bays()
	_build_crane()
	_build_workshop_details()
	_build_posters()
	_build_lighting()


func _make_materials() -> void:
	_materials["floor"] = _material(Color("343a3b"), 0.78, 0.08)
	_materials["floor_dark"] = _material(Color("22292a"), 0.82)
	_materials["concrete"] = _material(Color("777b73"), 0.92)
	_materials["concrete_light"] = _material(Color("a6a18f"), 0.82)
	_materials["cream"] = _material(Color("e6ddc5"), 0.64)
	_materials["red"] = _material(Color("b84332"), 0.56)
	_materials["red_dark"] = _material(Color("762d27"), 0.68)
	_materials["teal"] = _material(Color("3b7774"), 0.62)
	_materials["teal_dark"] = _material(Color("244b4b"), 0.7)
	_materials["steel"] = _material(Color("8d9692"), 0.34, 0.7)
	_materials["dark_steel"] = _material(Color("252b2c"), 0.5, 0.48)
	_materials["yellow"] = _material(Color("e7b747"), 0.62)
	_materials["glass"] = _material(Color(0.12, 0.27, 0.28, 0.58), 0.2, 0.25, true)
	_materials["lamp"] = _material(Color("fff0c8"), 0.26, 0.0, false, Color("ffd789"), 1.8)
	_materials["red_lamp"] = _material(Color("d64b38"), 0.3, 0.0, false, Color("d64b38"), 1.1)


func _build_environment() -> void:
	var environment := WorldEnvironment.new()
	var settings := Environment.new()
	settings.background_mode = Environment.BG_COLOR
	settings.background_color = Color("111b21")
	settings.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	settings.ambient_light_color = Color("9aadb2")
	settings.ambient_light_energy = 0.68
	settings.ssao_enabled = true
	settings.ssao_radius = 0.8
	settings.ssao_intensity = 3.2
	settings.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	settings.glow_enabled = true
	settings.glow_intensity = 0.28
	settings.glow_bloom = 0.08
	environment.environment = settings
	add_child(environment)
	var moonwash := DirectionalLight3D.new()
	moonwash.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	moonwash.light_color = Color("b7c8d0")
	moonwash.light_energy = 0.32
	moonwash.shadow_enabled = false
	add_child(moonwash)


func _build_shell() -> void:
	_box("Hall floor slab", Vector3(0, -0.22, 0), Vector3(HALL_WIDTH, 0.44, HALL_DEPTH), "floor_dark")
	_box("North concrete wall", Vector3(0, 4.0, -14.8), Vector3(28, 8, 0.7), "concrete")
	_box("South concrete wall", Vector3(0, 4.0, 14.8), Vector3(28, 8, 0.7), "concrete")
	_box("West concrete wall", Vector3(-14.35, 4.0, 0), Vector3(0.7, 8, 30), "concrete")
	_box("East concrete wall", Vector3(14.35, 4.0, 0), Vector3(0.7, 8, 30), "concrete")
	_box("Upper cream band north", Vector3(0, 6.85, -14.39), Vector3(27.5, 0.26, 0.12), "cream")
	_box("Upper cream band west", Vector3(-13.94, 6.85, 0), Vector3(0.12, 0.26, 29), "cream")
	_box("Upper cream band east", Vector3(13.94, 6.85, 0), Vector3(0.12, 0.26, 29), "cream")
	_box("Ceiling", Vector3(0, 8.18, 0), Vector3(28.7, 0.36, 30.7), "dark_steel")
	_box("North wall lower teal rail", Vector3(0, 0.65, -14.39), Vector3(27.9, 0.24, 0.13), "teal")
	_box("West wall lower teal rail", Vector3(-13.94, 0.65, 0), Vector3(0.13, 0.24, 29), "teal")
	_box("East wall lower teal rail", Vector3(13.94, 0.65, 0), Vector3(0.13, 0.24, 29), "teal")
	_label("АВТОРЕМОНТНЫЙ ЦЕХ", Vector3(0, 6.0, -14.30), 1.05, "cream", PI)
	_label("СЕВЕР • 1987", Vector3(0, 5.14, -14.29), 0.42, "yellow", PI)
	_label("РЕМОНТ • ДИАГНОСТИКА • СБОРКА", Vector3(0, 4.65, -14.29), 0.27, "cream", PI)
	_box("Sign red underline", Vector3(0, 5.69, -14.27), Vector3(9.2, 0.045, 0.04), "red")


func _build_floor() -> void:
	_box("Service platform shadow", Vector3(0, 0.02, 0), Vector3(9.2, 0.08, 12.2), "dark_steel")
	_box("Service platform top", Vector3(0, 0.12, 0), Vector3(8.7, 0.18, 11.7), "concrete_light")
	_box("Platform inset", Vector3(0, 0.218, 0), Vector3(8.25, 0.025, 11.25), "floor")
	for x in [-4.18, 4.18]:
		_box("Platform red edge", Vector3(x, 0.235, 0), Vector3(0.1, 0.035, 11.25), "red")
	for z in [-5.62, 5.62]:
		_box("Platform red end", Vector3(0, 0.235, z), Vector3(8.3, 0.035, 0.1), "red")
	for x in [-3.9, 3.9]:
		for i in range(10):
			_box("Platform hazard dash", Vector3(x, 0.26, -5.0 + i * 1.1), Vector3(0.11, 0.035, 0.62), "yellow")
	for x in [-6.0, 6.0]:
		_box("Bay lane stripe", Vector3(x, 0.012, 0), Vector3(0.1, 0.025, 20.0), "yellow")
	for z in [-10.8, 10.8]:
		_box("Bay cross stripe", Vector3(0, 0.014, z), Vector3(12.1, 0.028, 0.1), "yellow")
	for z in [-8.0, 8.0]:
		_box("Floor expansion joint", Vector3(0, 0.004, z), Vector3(26.5, 0.018, 0.035), "floor_dark")
	for x in [-12.0, -9.0, 9.0, 12.0]:
		for z in [-11.8, -8.8, 8.8, 11.8]:
			_cylinder("Floor anchor socket", Vector3(x, 0.025, z), 0.13, 0.05, "steel")
	_box("Drain channel", Vector3(0, 0.025, 12.5), Vector3(11.0, 0.04, 0.25), "dark_steel")
	for i in range(20):
		_box("Drain grate", Vector3(-5.1 + i * 0.54, 0.052, 12.5), Vector3(0.045, 0.025, 0.22), "steel")


func _build_architecture() -> void:
	for z in [-12.5, -8.0, -3.5, 1.0, 5.5, 10.0, 13.5]:
		_box("North roof column", Vector3(-10.2, 4.0, z), Vector3(0.34, 8, 0.42), "dark_steel")
		_box("North roof column", Vector3(10.2, 4.0, z), Vector3(0.34, 8, 0.42), "dark_steel")
		_box("Column cream collar", Vector3(-10.2, 6.6, z), Vector3(0.38, 0.2, 0.46), "cream")
		_box("Column cream collar", Vector3(10.2, 6.6, z), Vector3(0.38, 0.2, 0.46), "cream")
		_box("Column red foot", Vector3(-10.2, 0.42, z), Vector3(0.43, 0.78, 0.52), "red_dark")
		_box("Column red foot", Vector3(10.2, 0.42, z), Vector3(0.43, 0.78, 0.52), "red_dark")
	for z in [-11.2, -6.7, -2.2, 2.3, 6.8, 11.3]:
		_box("Steel roof truss", Vector3(0, 7.72, z), Vector3(27.7, 0.18, 0.22), "steel")
		_box("Truss central tie", Vector3(0, 7.44, z), Vector3(0.12, 0.58, 0.12), "dark_steel")
		for x in [-9.0, -6.0, -3.0, 3.0, 6.0, 9.0]:
			var brace := _box("Truss diagonal brace", Vector3(x, 7.56, z), Vector3(3.55, 0.1, 0.1), "steel")
			brace.rotation.z = 0.19 if x < 0 else -0.19
	for z in [-14.0, -9.5, -5.0, -0.5, 4.0, 8.5, 13.0]:
		_box("Wall conduit north", Vector3(0, 7.14, z), Vector3(27.7, 0.08, 0.08), "dark_steel")
	for x in [-13.9, 13.9]:
		_box("Vertical conduit", Vector3(x, 7.15, 0), Vector3(0.12, 0.12, 29), "steel")
	for z in [-11.5, -2.0, 7.5]:
		_box("Red acoustic wall panel", Vector3(-13.93, 4.0, z), Vector3(0.07, 2.6, 3.5), "red_dark")
		_box("Red acoustic wall panel", Vector3(13.93, 4.0, z), Vector3(0.07, 2.6, 3.5), "red_dark")
	for y in [2.78, 3.0, 5.0]:
		_box("West wall trim", Vector3(-13.84, y, -10.0), Vector3(0.1, 0.07, 2.2), "cream")
		_box("East wall trim", Vector3(13.84, y, -10.0), Vector3(0.1, 0.07, 2.2), "cream")


func _build_service_bays() -> void:
	for x in [-10.1, 10.1]:
		_box("Workshop bay painted header", Vector3(x, 5.9, -14.25), Vector3(5.1, 0.52, 0.16), "teal_dark")
		_label("ПОСТ 01" if x < 0 else "ПОСТ 02", Vector3(x, 5.83, -14.14), 0.34, "cream", PI)
		for dx in [-2.25, 2.25]:
			_box("Bay jamb", Vector3(x + dx, 3.25, -14.18), Vector3(0.18, 5.5, 0.22), "cream")
			_box("Bay red jamb stripe", Vector3(x + dx, 3.25, -14.04), Vector3(0.05, 5.4, 0.04), "red")
		for dx in [-1.6, -0.8, 0.0, 0.8, 1.6]:
			_box("Bay header rib", Vector3(x + dx, 5.94, -14.1), Vector3(0.035, 0.26, 0.05), "steel")
	for z in [-12.8, -11.9, -11.0]:
		_box("Tool trolley side", Vector3(-12.2, 0.8, z), Vector3(0.08, 1.3, 0.08), "dark_steel")
		_box("Tool trolley side", Vector3(-10.2, 0.8, z), Vector3(0.08, 1.3, 0.08), "dark_steel")
	_box("Tool trolley base", Vector3(-11.2, 0.2, -11.9), Vector3(2.2, 0.12, 2.3), "red_dark")
	_box("Tool trolley top", Vector3(-11.2, 1.48, -11.9), Vector3(2.3, 0.12, 2.3), "steel")
	for y in [0.55, 0.85, 1.15]:
		_box("Tool trolley drawer", Vector3(-11.2, y, -11.9), Vector3(2.0, 0.22, 2.1), "teal")
		_box("Drawer handle", Vector3(-11.2, y, -10.82), Vector3(0.46, 0.045, 0.05), "steel")
	for x in [-12.0, -11.2, -10.4]:
		_cylinder("Trolley caster", Vector3(x, 0.12, -10.86), 0.13, 0.1, "dark_steel")
	_box("Parts bench", Vector3(11.5, 0.94, -9.1), Vector3(3.5, 0.2, 1.55), "teal_dark")
	for x in [10.0, 13.0]:
		_box("Parts bench leg", Vector3(x, 0.48, -9.1), Vector3(0.13, 0.9, 1.35), "dark_steel")
	for x in [10.55, 11.5, 12.45]:
		_box("Parts tray", Vector3(x, 1.08, -9.1), Vector3(0.7, 0.12, 1.05), "steel")
		_box("Parts tray insert", Vector3(x, 1.15, -9.1), Vector3(0.56, 0.04, 0.88), "red_dark")
	_box("Wall service cabinet", Vector3(13.82, 2.05, -5.0), Vector3(0.24, 3.1, 2.0), "teal_dark")
	_box("Cabinet door", Vector3(13.65, 2.05, -5.0), Vector3(0.1, 2.85, 1.72), "teal")
	_box("Cabinet warning stripe", Vector3(13.58, 0.77, -5.0), Vector3(0.05, 0.16, 1.7), "yellow")
	_label("МАСЛО", Vector3(13.57, 2.15, -5.0), 0.22, "cream", -PI / 2.0)
	for x in [-12.5, -11.5, -10.5, 10.5, 11.5, 12.5]:
		_cylinder("Small service drum", Vector3(x, 0.55, 11.0), 0.37, 1.1, "red_dark" if x < 0 else "teal_dark")
		_cylinder("Drum lid", Vector3(x, 1.12, 11.0), 0.38, 0.08, "steel")
		_box("Drum label", Vector3(x, 0.58, 10.62), Vector3(0.48, 0.25, 0.04), "cream")


func _build_crane() -> void:
	for x in [-10.8, 10.8]:
		_box("Overhead crane rail", Vector3(x, 6.95, 0), Vector3(0.24, 0.28, 27.5), "red_dark")
		_box("Crane rail highlight", Vector3(x, 7.12, 0), Vector3(0.08, 0.06, 27.5), "yellow")
	_box("Bridge crane girder", Vector3(0, 7.05, -4.5), Vector3(22.0, 0.38, 0.5), "red")
	_box("Bridge girder lower edge", Vector3(0, 6.83, -4.5), Vector3(21.8, 0.08, 0.18), "yellow")
	_box("Crane trolley body", Vector3(-2.2, 6.78, -4.5), Vector3(1.7, 0.32, 1.1), "teal_dark")
	for x in [-2.75, -1.65]:
		_cylinder("Trolley wheel", Vector3(x, 6.98, -4.12), 0.17, 0.14, "steel", Vector3(90, 0, 0))
	_box("Hoist casing", Vector3(-2.2, 6.42, -4.5), Vector3(0.74, 0.5, 0.66), "yellow")
	_box("Hoist center", Vector3(-2.2, 6.4, -4.14), Vector3(0.38, 0.24, 0.07), "dark_steel")
	_box("Crane cable", Vector3(-2.2, 5.9, -4.5), Vector3(0.055, 0.65, 0.055), "dark_steel")
	_box("Cable hook", Vector3(-2.2, 5.52, -4.5), Vector3(0.22, 0.52, 0.2), "yellow")
	_label("ГРУЗОПОДЪЁМНОСТЬ 12 Т", Vector3(0, 7.08, -4.18), 0.19, "cream", PI)


func _build_workshop_details() -> void:
	for z in [-13.3, -9.3, -5.3, -1.3, 2.7, 6.7, 10.7]:
		_box("Wall protective bumper", Vector3(-13.73, 1.03, z), Vector3(0.32, 0.28, 2.7), "dark_steel")
		_box("Wall protective bumper", Vector3(13.73, 1.03, z), Vector3(0.32, 0.28, 2.7), "dark_steel")
		for offset in [-1.0, 0.0, 1.0]:
			_box("Bumper reflector", Vector3(-13.54, 1.04, z + offset), Vector3(0.04, 0.16, 0.24), "yellow")
			_box("Bumper reflector", Vector3(13.54, 1.04, z + offset), Vector3(0.04, 0.16, 0.24), "yellow")
	_box("Electrical board backing", Vector3(-13.87, 4.6, 10.0), Vector3(0.2, 2.4, 3.6), "dark_steel")
	_box("Electrical board face", Vector3(-13.73, 4.6, 10.0), Vector3(0.12, 2.1, 3.2), "teal_dark")
	_label("ЩИТ\n380 В", Vector3(-13.62, 4.95, 10.0), 0.34, "cream", PI / 2.0)
	for i in range(5):
		_box("Breaker switch", Vector3(-13.6, 4.1 + i * 0.28, 9.25), Vector3(0.08, 0.09, 0.18), "red")
	for i in range(5):
		_box("Breaker switch", Vector3(-13.6, 4.1 + i * 0.28, 10.0), Vector3(0.08, 0.09, 0.18), "yellow")
	for i in range(5):
		_box("Breaker switch", Vector3(-13.6, 4.1 + i * 0.28, 10.75), Vector3(0.08, 0.09, 0.18), "teal")
	_box("Clock case", Vector3(13.68, 5.25, 11.3), Vector3(0.26, 1.1, 1.1), "dark_steel")
	_cylinder("Workshop clock", Vector3(13.5, 5.25, 11.3), 0.48, 0.08, "cream", Vector3(0, 0, 90))
	_box("Clock hand vertical", Vector3(13.43, 5.25, 11.3), Vector3(0.035, 0.34, 0.035), "dark_steel")
	_box("Clock hand", Vector3(13.42, 5.33, 11.3), Vector3(0.25, 0.035, 0.035), "red")
	_label("СМЕНА А", Vector3(13.54, 4.48, 11.3), 0.22, "yellow", -PI / 2.0)
	for x in [-12.5, -10.6, 10.6, 12.5]:
		_box("Wall cabinet upper", Vector3(x, 3.3, 13.75), Vector3(1.5, 1.3, 0.22), "teal_dark")
		_box("Cabinet door panel", Vector3(x, 3.3, 13.59), Vector3(1.35, 1.12, 0.08), "teal")
		_box("Cabinet handle", Vector3(x, 3.3, 13.52), Vector3(0.32, 0.045, 0.04), "steel")
	_box("North wall clock placard", Vector3(0, 2.6, -14.22), Vector3(3.4, 0.72, 0.1), "red_dark")
	_label("ТРУД • ЧЕСТЬ • МАШИНА", Vector3(0, 2.6, -14.12), 0.24, "cream", PI, Vector2(3.4, 0.72))
	for x in [-8.2, 8.2]:
		_box("Floor jack base", Vector3(x, 0.3, 4.4), Vector3(1.1, 0.18, 0.65), "red")
		_box("Floor jack lift", Vector3(x, 0.58, 4.4), Vector3(0.18, 0.55, 0.22), "dark_steel")
		_box("Floor jack handle", Vector3(x, 1.05, 4.7), Vector3(0.06, 1.0, 0.06), "steel")
	for x in [-7.3, 7.3]:
		_box("Work lamp post", Vector3(x, 2.6, -3.5), Vector3(0.08, 5.0, 0.08), "dark_steel")
		_box("Work lamp head", Vector3(x, 5.18, -3.5), Vector3(0.65, 0.22, 0.28), "steel")
		_box("Work lamp diffuser", Vector3(x, 5.04, -3.5), Vector3(0.5, 0.05, 0.18), "lamp")
		var spot := SpotLight3D.new()
		spot.position = Vector3(x, 5.0, -3.5)
		spot.rotation_degrees = Vector3(-90, 0, 0)
		spot.light_color = Color("f6d79d")
		spot.light_energy = 2.0
		spot.spot_range = 9.0
		spot.spot_angle = 52.0
		spot.shadow_enabled = false
		add_child(spot)


func _build_posters() -> void:
	# South wall (visible behind the truck in default workshop camera, left of the crimson sign)
	_poster("PosterPetroelektrosbyt", Vector3(-3.4, 3.55, 14.22), Vector2(1.95, 2.60), PI, UiArt.poster_texture("petroelektrosbyt"))
	_poster("PosterSubnet122", Vector3(-6.4, 3.55, 14.22), Vector2(1.95, 2.60), PI, UiArt.poster_texture("subnet_122"))
	# North wall (between center header and ПОСТ 01 / ПОСТ 02)
	_poster("PosterMegalopolis", Vector3(-5.2, 3.15, -14.22), Vector2(1.95, 2.60), 0.0, UiArt.poster_texture("megalopolis"))
	_poster("PosterElochnyDvorik", Vector3(5.2, 3.15, -14.22), Vector2(1.95, 2.60), 0.0, UiArt.poster_texture("elochny_dvorik"))
	# West & East open concrete bays
	_poster("PosterSafetyIce", Vector3(-13.88, 3.35, 2.8), Vector2(1.95, 2.60), PI / 2.0, UiArt.poster_texture("safety_ice"))
	_poster("PosterKaspersky2033", Vector3(13.88, 3.35, 2.8), Vector2(1.95, 2.60), -PI / 2.0, UiArt.poster_texture("kaspersky_2033"))
	# Mikhail Bazarov's GitHub project posters on the flanking workshop bays
	_poster("PosterHarnesS", Vector3(-13.88, 3.35, -6.75), Vector2(1.95, 2.60), PI / 2.0, UiArt.poster_texture("harnes_s"))
	_poster("PosterMeha546", Vector3(-13.85, 3.35, -2.0), Vector2(1.95, 2.60), PI / 2.0, UiArt.poster_texture("meha_546"))
	_poster("PosterBitrixMcp", Vector3(13.85, 3.35, -2.0), Vector2(1.95, 2.60), -PI / 2.0, UiArt.poster_texture("bitrix_mcp"))
	_poster("PosterDesignS", Vector3(13.85, 3.35, 7.5), Vector2(1.95, 2.60), -PI / 2.0, UiArt.poster_texture("design_s"))
	# Easter egg: Royal Govnar I & Fly Shlyapa crest on the oil cabinet door
	_poster("StickerGovnarShlyapa", Vector3(13.56, 2.95, -5.0), Vector2(0.72, 0.72), -PI / 2.0, UiArt.load_texture(UiArt.GOVNAR_BADGE), true)


func _poster(title: String, pos: Vector3, size_xy: Vector2, yaw: float, tex: Texture2D, transparent := false) -> void:
	if tex == null:
		return
	var quad := QuadMesh.new()
	quad.size = size_xy
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = tex
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission_texture = tex
	mat.emission_energy_multiplier = 0.24
	if transparent:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = quad
	item.material_override = mat
	item.position = pos
	item.rotation.y = yaw
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)


func _build_lighting() -> void:
	for point: Vector3 in [Vector3(-4, 5.8, -5), Vector3(3.2, 6, 3.5), Vector3(-5, 3, 3), Vector3(4, 4, -4)]:
		var key := SpotLight3D.new()
		add_child(key)
		key.position = point
		key.look_at(Vector3(0, 0.8, 0))
		key.light_color = Color("fff0d9") if point.z < 0 else Color("b4e7ff")
		key.light_energy = 6.0 if point.x < 0 and point.z < 0 else 3.2
		key.light_specular = 0.07
		key.spot_range = 14
		key.spot_attenuation = 0.65
		key.spot_angle = 44
		key.shadow_enabled = true
		key.shadow_bias = 0.025
		key.light_size = 0.08
	_box("Workshop sign", Vector3(5, 3.6, 14.28), Vector3(8.9, 2.45, 0.16), "red")
	var title := "С Е В Е Р   /   07"
	var location := "СЕСТРОРЕЦК     •     2033"
	if _site == "kronstadt":
		title = "ГАРАЖ  .122"
		location = "КРОНШТАДТ     •     2033"
	elif _site == "gsk_u_deda":
		title = "ГСК  «У ДЕДА»"
		location = "ПРИМОРСКОЕ ШОССЕ     •     2033"
	elif _site == "bronka":
		title = "РАДИОТЕХНИК  НИКИТА"
		location = "БРОНКА     •     2033"
	_label(title, Vector3(5, 3.94, 14.16), 0.84, "cream", PI, Vector2(8.9, 1.18))
	_label(location, Vector3(5, 3.05, 14.16), 0.31, "yellow", PI, Vector2(8.9, 0.56))
	for x in [-1.6, 1.6]:
		_box("Lane guide", Vector3(x, 0.234, 0), Vector3(0.055, 0.006, 9.3), "cream")
		for i in 12:
			_box("Inspection strip", Vector3(x * 1.2, 0.238, i * 0.78 - 4.3), Vector3(0.10, 0.012, 0.56), "lamp")

	for x in [-9.0, -4.5, 0.0, 4.5, 9.0]:
		for z in [-10.5, -3.0, 4.5, 11.5]:
			_box("Ceiling luminaire housing", Vector3(x, 7.82, z), Vector3(2.45, 0.12, 0.74), "dark_steel")
			_box("Ceiling opal diffuser", Vector3(x, 7.73, z), Vector3(2.18, 0.055, 0.52), "lamp")
			var light := OmniLight3D.new()
			light.position = Vector3(x, 7.28, z)
			light.light_color = Color("ffe5bd")
			light.light_energy = 1.45 if absf(x) < 5.0 and absf(z) < 8.0 else 0.85
			light.omni_range = 8.0
			light.light_specular = 0.18
			light.omni_attenuation = 1.4
			light.shadow_enabled = x == 0.0 and z == -3.0
			light.shadow_bias = 0.08
			add_child(light)
	for x in [-13.76, 13.76]:
		for z in [-11.5, -2.0, 7.5]:
			_box("Wall sconce housing", Vector3(x, 5.6, z), Vector3(0.14, 0.55, 0.8), "dark_steel")
			_box("Wall sconce diffuser", Vector3(x - signf(x) * 0.11, 5.6, z), Vector3(0.06, 0.3, 0.45), "lamp")
			var sconce := OmniLight3D.new()
			sconce.position = Vector3(x - signf(x) * 0.25, 5.35, z)
			sconce.light_color = Color("f1d29b")
			sconce.light_energy = 1.1
			sconce.omni_range = 5.2
			sconce.shadow_enabled = false
			add_child(sconce)
	for x in [-13.7, 13.7]:
		_box("Red beacon guard", Vector3(x, 6.72, -14.05), Vector3(0.28, 0.14, 0.28), "dark_steel")
		_box("Red beacon lens", Vector3(x, 6.85, -14.05), Vector3(0.19, 0.18, 0.19), "red_lamp")
		var beacon := OmniLight3D.new()
		beacon.position = Vector3(x, 6.85, -13.8)
		beacon.light_color = Color("d64b38")
		beacon.light_energy = 0.65
		beacon.omni_range = 3.2
		beacon.shadow_enabled = false
		add_child(beacon)


func _box(title: String, point: Vector3, size: Vector3, material: String) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.material_override = _materials[material]
	item.position = point
	add_child(item)
	return item


func _cylinder(title: String, point: Vector3, radius: float, height: float, material: String, angles: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 20
	var item := MeshInstance3D.new()
	item.name = title
	item.mesh = mesh
	item.material_override = _materials[material]
	item.position = point
	item.rotation_degrees = angles
	add_child(item)
	return item


func _label(words: String, point: Vector3, size: float, material: String, yaw: float = 0.0, backing := Vector2.ZERO) -> Label3D:
	var item := Label3D.new()
	item.text = words
	item.font_size = int(size * 100.0)
	item.pixel_size = 0.01
	item.modulate = _materials[material].albedo_color
	item.position = point
	item.rotation.y = 0.0 if point.z < -14 or point.z == -4.18 else yaw
	item.outline_size = 3
	item.outline_modulate = Color("252b2c")
	item.no_depth_test = false
	if backing != Vector2.ZERO:
		preload("res://scripts/sign_label_fit.gd").fit(item, backing, Vector2(0.14, 0.04), item.pixel_size)
	add_child(item)
	return item


func _material(color: Color, roughness: float, metallic: float = 0.0, transparent: bool = false, emission: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
	var item := StandardMaterial3D.new()
	item.albedo_color = color
	item.roughness = roughness
	item.metallic = metallic
	item.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if transparent else BaseMaterial3D.TRANSPARENCY_DISABLED
	if emission_energy > 0.0:
		item.emission_enabled = true
		item.emission = emission
		item.emission_energy_multiplier = emission_energy
	return item
