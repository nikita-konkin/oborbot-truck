class_name Surfaces
extends RefCounted
## The photographed materials of the world. Every surface is asked for by name
## and made once, so the whole map shares a handful of materials.

const PHOTO := "res://assets/textures/pbr/%s_%s.jpg"
const SIZES := {"brick": 1.3, "concrete": 2.6, "steel": 2.2, "planks": 1.6, "rust": 1.8, "paint": 2.4, "ice": 5.0, "bark_pine": 1.0, "bark_spruce": 1.0}
const TINTS := {
	"brick": Color(1.02, 1.12, 1.24),
	"steel": Color(1.08, 1.12, 1.16),
	"ice": Color(0.48, 1.14, 1.19, 0.78),
}
const FOLIAGE := {"needles_spruce": Color.WHITE, "needles_pine": Color.WHITE, "twigs": Color.WHITE}
const PAINTS := ["dec897", "9d2936", "ede9df", "427ea8", "416349", "888d93", "f27d21"]
const PLAIN := {
	"skin": Color("c28f73"), "hair": Color("29211a"), "trousers": Color("1f2129"), "quilt": Color("2e333d"),
	"coat_navy": Color("1a2945"), "coat_olive": Color("384229"), "coat_grey": Color("4d5259"), "coat_brown": Color("573621"),
	"fur": Color("3d332b"), "felt": Color("3d3b38"), "hi_vis": Color("c2db17"), "reflector": Color("e0ebf5"),
	"car_trim": Color("303237"), "chrome": Color("ccd1d4"), "rim": Color("a8a8a3"), "canvas": Color("77735a"),
	"headlight": Color("bbc3c6"), "taillight": Color("851e19"), "indicator": Color("e48219"), "interior": Color("393532"),
	"kraft": Color("bc8751"), "tape": Color("dcb57e"), "olive": Color("545d32"), "fir": Color("194436"),
	"orange": Color("ff5617"), "gas": Color("f5ba19"), "frost": Color("bfdff6"),
	"berry": Color("c82419"), "bark_linden": Color("48413a"), "bark_oak": Color("342e28"), "bark_rowan": Color("5c534b"),
	"rubber": Color("1a1c1e"), "glass": Color("2a3a44"), "dark": Color("16181b"), "red": Color("9c2a22"),
	"blue": Color("155798"), "white": Color("d4d6d4"), "wood_cut": Color("b08c62"),
	"bread": Color("db9748"), "hay": Color("c49f61"), "copper": Color("b87345"),
}
const GAINS := {"planks": 3.4, "concrete": 3.6, "steel": 2.3}

static var _made := {}


static func snow() -> ShaderMaterial:
	return _shaded("snow_cover", {"snow_albedo": "snow", "snow_normal": "snow", "soil_albedo": "soil"})


# Snow lying on roofs and props, with no soil under it.
static func pack() -> ShaderMaterial:
	if not _made.has("pack"):
		_made["pack"] = _fresh("snow_cover", {"snow_albedo": "snow", "snow_normal": "snow", "soil_albedo": "soil"})
		_made["pack"].set_shader_parameter("bare", 0.0)
	return _made["pack"]


static func verge() -> ShaderMaterial:
	return _shaded("snow_verge", {"snow_albedo": "snow", "snow_normal": "snow", "soil_albedo": "soil"})


static func ice() -> ShaderMaterial:
	return _shaded("bay_ice", {"ice_albedo": "ice", "ice_normal": "ice", "snow_albedo": "snow", "snow_normal": "snow", "soil_albedo": "soil"})


static func road(layout: Texture2D, bed: String, blended: bool) -> ShaderMaterial:
	var material := _fresh("road_blend" if blended else "road", {
		"bed_albedo": bed, "bed_normal": bed, "bed_rough": bed,
		"soil_albedo": "soil", "snow_albedo": "snow", "snow_normal": "snow",
	})
	material.set_shader_parameter("layout_map", layout)
	return material


static func facade(wall: String, paints: Array, brick_share: float, glow: float) -> ShaderMaterial:
	var material := _fresh("facade", {"wall_albedo": wall, "wall_normal": wall, "brick_albedo": "brick", "brick_normal": "brick"})
	material.set_shader_parameter("paints", _palette(paints))
	material.set_shader_parameter("wall_gain", GAINS[wall])
	material.set_shader_parameter("brick_share", brick_share)
	material.set_shader_parameter("glow", glow)
	return material


static func _palette(paints: Array) -> ImageTexture:
	var card := Image.create_empty(paints.size(), 1, false, Image.FORMAT_RGB8)
	for i in paints.size():
		card.set_pixel(i, 0, paints[i])
	return ImageTexture.create_from_image(card)


# World-aligned, for meshes that were never unwrapped.
static func cladding(surface: String, tint := Color.WHITE) -> StandardMaterial3D:
	var key := "%s %s" % [surface, tint.to_html()]
	if not _made.has(key):
		var material := _photo(surface, tint)
		material.uv1_triplanar = true
		material.uv1_world_triplanar = true
		_made[key] = material
	return _made[key]


# For models that were unwrapped in metres.
static func skin(surface: String) -> StandardMaterial3D:
	if not _made.has(surface):
		var material := _photo(surface, TINTS.get(surface, Color.WHITE))
		if surface == "ice":
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
			material.roughness = 0.28
		material.vertex_color_use_as_albedo = true
		_made[surface] = material
	return _made[surface]


static func named(title: String, variant := 0) -> Material:
	var surface := title.get_slice(".", 0)
	if surface in ["hi_vis", "reflector"]:
		if not _made.has(surface):
			var vest := _fresh("reflector", {})
			vest.set_shader_parameter("tint", PLAIN[surface])
			vest.set_shader_parameter("tape", surface == "reflector")
			_made[surface] = vest
		return _made[surface]
	if surface == "car_paint":
		var key := surface + str(variant)
		if not _made.has(key):
			var coat := StandardMaterial3D.new()
			coat.vertex_color_use_as_albedo = true
			coat.albedo_color = Color(PAINTS[variant])
			coat.roughness = 0.28
			coat.metallic = 0.20
			coat.clearcoat_enabled = true
			coat.clearcoat = 0.78
			coat.clearcoat_roughness = 0.14
			_made[key] = coat
		return _made[key]
	if surface in ["stop", "wait", "go"]:
		if not _made.has(surface):
			var lens := _fresh("signal", {})
			lens.set_shader_parameter("phase", ["stop", "wait", "go"].find(surface))
			lens.set_shader_parameter("lens", {"stop": Color("ff2311"), "wait": Color("ffae11"), "go": Color("11ff80")}[surface])
			_made[surface] = lens
		return _made[surface]
	if surface == "amber":
		return _shaded("amber", {})
	if surface == "neon":
		if not _made.has(surface):
			var light := StandardMaterial3D.new()
			light.albedo_color = Color("ff6032")
			light.emission_enabled = true
			light.emission = light.albedo_color
			light.emission_energy_multiplier = 3.2
			_made[surface] = light
		return _made[surface]
	if surface in ["lace", "banner", "plate"]:
		if not _made.has(surface):
			var trim := StandardMaterial3D.new()
			trim.albedo_color = {"lace": Color("efe7d5"), "banner": Color("e21724"), "plate": Color("ceeaff")}[surface]
			trim.emission_enabled = true
			trim.emission = trim.albedo_color
			trim.emission_energy_multiplier = 0.2 if surface != "lace" else 0.055
			_made[surface] = trim
		return _made[surface]
	if surface == "ochre":
		if not _made.has(surface):
			var coat := _fresh("house", {"wall_albedo": "concrete", "wall_normal": "concrete"})
			coat.set_shader_parameter("paints", _palette([Color("ae895e"), Color("d3be96"), Color("99b499")]))
			coat.set_shader_parameter("size", SIZES.concrete)
			_made[surface] = coat
		return _made[surface]
	if surface == "plaster":
		if not _made.has(surface):
			var plaster := skin("concrete").duplicate() as StandardMaterial3D
			plaster.albedo_color = Color(1.48, 1.46, 1.41)
			plaster.emission_enabled = true
			plaster.emission_texture = plaster.albedo_texture
			plaster.emission = Color("aabada")
			plaster.emission_energy_multiplier = 0.18
			_made[surface] = plaster
		return _made[surface]
	if surface == "aviation":
		return named("warning")
	if surface == "window":
		return _shaded("window", {})
	if surface in ["boards", "lime", "timber", "slate"]:
		if not _made.has(surface):
			var photo_name: String = {"boards": "planks", "lime": "brick", "timber": "planks", "slate": "concrete"}[surface]
			var finish := _fresh("house", {"wall_albedo": photo_name, "wall_normal": photo_name})
			finish.set_shader_parameter("paints", _palette(CityVisuals.DACHA_PAINTS))
			finish.set_shader_parameter("finish", ["boards", "lime", "timber", "slate"].find(surface))
			finish.set_shader_parameter("size", SIZES[photo_name])
			_made[surface] = finish
		return _made[surface]
	if surface == "sheet":
		if not _made.has(surface):
			var sheet := skin("steel").duplicate() as StandardMaterial3D
			sheet.normal_enabled = false
			_made[surface] = sheet
		return _made[surface]
	if surface == "snow":
		return pack()
	if surface in ["paint", "concrete"]:
		var key := surface + "_wall"
		if not _made.has(key):
			var wall := _fresh("cladding", {"wall_albedo": surface, "wall_normal": surface, "wall_rough": surface})
			wall.set_shader_parameter("size", SIZES[surface])
			wall.set_shader_parameter("painted", surface == "paint")
			_made[key] = wall
		return _made[key]
	if SIZES.has(surface):
		return skin(surface)
	if FOLIAGE.has(surface):
		return _foliage(surface)
	if surface == "stone":
		return cladding("concrete", Color(0.62, 0.64, 0.68))
	if surface == "bark_birch":
		return _birch()
	if not _made.has(surface):
		var paint := StandardMaterial3D.new()
		paint.vertex_color_use_as_albedo = true
		paint.albedo_color = PLAIN.get(surface, Color(0.5, 0.5, 0.5))
		if surface == "phosphor":
			paint.albedo_color = Color("598984")
			paint.emission_enabled = true
			paint.emission = Color("65e9ce")
			paint.emission_energy_multiplier = 0.85
		if surface in ["furnace", "stair"]:
			paint.albedo_color = Color("d18a42")
			paint.emission_enabled = true
			paint.emission = Color("ff9f45")
			paint.emission_energy_multiplier = 0.22 if surface == "stair" else 0.9
		if surface == "warning":
			paint.albedo_color = Color("a1160c")
			paint.emission_enabled = true
			paint.emission = Color("ff1c0c")
			paint.emission_energy_multiplier = 1.25
		if surface == "lamp":
			paint.albedo_color = Color("ffb257")
			paint.emission_enabled = true
			paint.emission = Color("ff9a3c")
			paint.emission_energy_multiplier = 5.0
		paint.roughness = {"glass": 0.12, "berry": 0.36, "bark_oak": 0.96, "bark_linden": 0.92,
			"skin": 0.62, "fur": 0.96, "felt": 0.96, "quilt": 0.9, "trousers": 0.86}.get(surface, 0.8)
		if surface in ["chrome", "rim"]:
			paint.metallic = 0.92 if surface == "chrome" else 0.78
			paint.roughness = 0.12 if surface == "chrome" else 0.30
		elif surface in ["headlight", "taillight", "indicator"]:
			paint.roughness = 0.09
			paint.clearcoat_enabled = true
			paint.clearcoat = 0.85
		_made[surface] = paint
	return _made[surface]


static func _birch() -> StandardMaterial3D:
	if not _made.has("bark_birch"):
		var bark := StandardMaterial3D.new()
		bark.albedo_texture = load("res://assets/textures/nature/bark_birch.png")
		bark.vertex_color_use_as_albedo = true
		bark.roughness = 0.9
		_made["bark_birch"] = bark
	return _made["bark_birch"]


# Boughs let some light through, so a crown is never a black cut-out.
static func _foliage(atlas: String) -> StandardMaterial3D:
	if not _made.has(atlas):
		var leaves := StandardMaterial3D.new()
		leaves.albedo_texture = load("res://assets/textures/nature/%s.png" % atlas)
		leaves.albedo_color = FOLIAGE[atlas]
		leaves.vertex_color_use_as_albedo = true
		leaves.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		leaves.alpha_scissor_threshold = 0.4
		leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
		leaves.roughness = 0.95
		leaves.backlight_enabled = true
		leaves.backlight = Color(0.10, 0.12, 0.11)
		leaves.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_made[atlas] = leaves
	return _made[atlas]


static func photo(surface: String, map: String) -> Texture2D:
	return load(PHOTO % [surface, map])


static func _photo(surface: String, tint: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = tint
	material.albedo_texture = photo(surface, "albedo")
	material.normal_enabled = true
	material.normal_texture = photo(surface, "normal")
	material.roughness_texture = photo(surface, "rough")
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	material.uv1_scale = Vector3.ONE / SIZES[surface]
	return material


static func _shaded(shader: String, maps: Dictionary) -> ShaderMaterial:
	if not _made.has(shader):
		_made[shader] = _fresh(shader, maps)
	return _made[shader]


static func _fresh(shader: String, maps: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = load("res://scripts/%s.gdshader" % shader)
	for uniform: String in maps:
		material.set_shader_parameter(uniform, photo(maps[uniform], uniform.get_slice("_", 1)))
	return material
