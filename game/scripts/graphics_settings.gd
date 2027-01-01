class_name GraphicsSettings
extends RefCounted
## Player's display and sound preferences kept apart from the game progress.

const PATH := "user://settings.cfg"
const AUDIENCE := ["выключено", "имитация", "YouTube", "RUTUBE"]
const QUALITY := ["Низкое", "Среднее", "Высокое"]
const SCALE := [0.65, 0.85, 1.0]
const FILTER := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM]
const SHADOW := [55.0, 95.0, 135.0]
const MOBILE_RUTUBE := "Для чата RUTUBE нужен браузер на компьютере"

var mobile: bool
var fullscreen := false
var vsync := true
var quality := 2
var webcam := false
var audience := 0
var stream_id := ""
var volumes := {}


func _init(phone: bool = OS.has_feature("mobile")) -> void:
	mobile = phone
	quality = 0 if mobile else 2


func restore() -> void:
	var file := ConfigFile.new()
	if file.load(PATH) != OK:
		return
	fullscreen = file.get_value("display", "fullscreen", false) == true
	vsync = file.get_value("display", "vsync", true) != false
	quality = clampi(int(file.get_value("display", "quality", 2)), 0, QUALITY.size() - 1)
	webcam = file.get_value("display", "webcam", false) == true
	audience = clampi(int(str(file.get_value("stream", "audience", 0))), 0, AUDIENCE.size() - 1)
	stream_id = str(file.get_value("stream", "rutube", ""))
	if file.has_section("sound"):
		for channel in file.get_section_keys("sound"):
			volumes[channel] = clampf(float(file.get_value("sound", channel, 1.0)), 0.0, 1.0)


func store() -> void:
	var file := ConfigFile.new()
	file.set_value("display", "fullscreen", fullscreen)
	file.set_value("display", "vsync", vsync)
	file.set_value("display", "quality", quality)
	file.set_value("display", "webcam", webcam)
	file.set_value("stream", "audience", audience)
	file.set_value("stream", "rutube", stream_id)
	for channel: String in volumes:
		file.set_value("sound", channel, volumes[channel])
	if file.save(PATH) != OK:
		push_warning("Graphics settings were not written to %s" % PATH)


func apply(viewport: Viewport, world: WorldBuilder) -> void:
	if not mobile:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	viewport.scaling_3d_scale = SCALE[quality]
	viewport.msaa_3d = Viewport.MSAA_DISABLED if quality == 0 else Viewport.MSAA_2X
	RenderingServer.directional_shadow_atlas_set_size(4096 if quality == 2 else 2048, quality < 2)
	RenderingServer.directional_soft_shadow_filter_set_quality(FILTER[quality])
	world.set_detail(quality > 0, quality > 1, SHADOW[quality])
