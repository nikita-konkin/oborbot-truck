extends RefCounted
## Cached loader for 2D UI artwork, avatars, medals, and windshield sprites.
## Uses imported Godot resources when current, and falls back to loading raw
## PNG/JPG files directly so new assets work immediately before re-import.

const MENU_KEY_ART := "res://assets/ui/menu_key_art.png"
const ENDING_OFFER := "res://assets/ui/ending_offer.png"
const ENDING_CITY := "res://assets/ui/ending_city.png"
const ENDING_RING := "res://assets/ui/ending_ring.png"
const SCAMMER_AVATAR := "res://assets/avatars/avatar_scammer.png"
const GOVNAR_BADGE := "res://assets/ui/emblems/govnar_shlyapa.png"
const PASS_STICKER := "res://assets/textures/cab/pass_prigorod_2033.png"
const DASH_MEMO := "res://assets/textures/cab/dash_memo_2033.png"
const MEHA_PHONE_SCREEN := "res://assets/textures/cab/meha_phone_screen.png"
const POSTCARD_PATHS: Array[String] = [
	"res://assets/ui/postcards/postcard_1.png",
	"res://assets/ui/postcards/postcard_2.png",
	"res://assets/ui/postcards/postcard_3.png",
	"res://assets/ui/postcards/postcard_4.png",
]

static var _cache: Dictionary = {}


static func load_texture(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _cache.has(path):
		return _cache[path] as Texture2D
	var tex: Texture2D = null
	var abs_path := ProjectSettings.globalize_path(path)
	var import_path := abs_path + ".import"
	var raw_newer := FileAccess.file_exists(abs_path) and (
		not FileAccess.file_exists(import_path)
		or FileAccess.get_modified_time(abs_path) > FileAccess.get_modified_time(import_path)
	)
	if not raw_newer and ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Texture2D:
			tex = res as Texture2D
	if tex == null and FileAccess.file_exists(abs_path):
		var img := Image.new()
		if img.load(abs_path) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(path):
		var fallback := ResourceLoader.load(path)
		if fallback is Texture2D:
			tex = fallback as Texture2D
	if tex != null:
		_cache[path] = tex
	return tex


static func medal_texture(medal_id: String) -> Texture2D:
	if medal_id.is_empty():
		return null
	return load_texture("res://assets/ui/medals/%s.png" % medal_id)


static func postcard_texture(index: int) -> Texture2D:
	if POSTCARD_PATHS.is_empty():
		return null
	return load_texture(POSTCARD_PATHS[posmod(index, POSTCARD_PATHS.size())])


static func poster_texture(poster_id: String) -> Texture2D:
	if poster_id.is_empty():
		return null
	return load_texture("res://assets/textures/posters/poster_%s.png" % poster_id)


static func emblem_texture(company_id: String) -> Texture2D:
	if company_id.is_empty():
		return null
	return load_texture("res://assets/ui/emblems/tk_%s.png" % company_id)


static func sign_texture(sign_id: String) -> Texture2D:
	if sign_id.is_empty():
		return null
	return load_texture("res://assets/textures/signs/sign_%s.png" % sign_id)


static func decal_texture(decal_id: String) -> Texture2D:
	if decal_id.is_empty():
		return null
	return load_texture("res://assets/textures/decals/decal_%s.png" % decal_id)
