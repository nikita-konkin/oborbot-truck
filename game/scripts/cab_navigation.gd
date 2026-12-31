extends Control
## Physical north-up navigation screen. The cab owns the viewport, so changing
## vehicle releases both the render target and the material with the old cab.

const WIDTH := 384
const PX_PER_M := 0.15
const NIGHT := Color("0c1927")
const WHITE := Color("effaff")

var hud: HudController
var surface: SubViewport
var _elapsed := 0.0


func mount(display: MeshInstance3D, source: HudController) -> void:
	hud = source
	surface = SubViewport.new()
	surface.name = "Navigation"
	var glass := display.mesh as QuadMesh
	surface.size = Vector2i(WIDTH, roundi(WIDTH * glass.size.y / glass.size.x))
	surface.disable_3d = true
	surface.gui_disable_input = true
	surface.render_target_update_mode = SubViewport.UPDATE_DISABLED
	display.add_child(surface)
	size = surface.size
	surface.add_child(self)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = surface.get_texture()
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	display.material_override = material


func _process(delta: float) -> void:
	if not is_instance_valid(hud) or hud.truck.camera_mode != 1:
		_elapsed = 0.0
		return
	_elapsed -= delta
	if _elapsed <= 0.0:
		_elapsed = 1.0 / 15.0
		queue_redraw()
		surface.render_target_update_mode = SubViewport.UPDATE_ONCE


func _status() -> String:
	if hud.rf_jammed or hud.gnss_outage:
		return "НЕТ СИГНАЛА"
	if hud.truck.oborbot != null and not hud.truck.oborbot.is_powered:
		return "ОБОРОБОТ ОТКЛЮЧЁН"
	if hud.map_overlay == null or not hud.map_overlay.has_baked_texture():
		return "ПОИСК СПУТНИКОВ"
	return ""


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), NIGHT)
	if not is_instance_valid(hud):
		return
	var status := _status()
	if not status.is_empty():
		draw_string(ThemeDB.fallback_font, Vector2(0, size.y * 0.5 + 8), status, HORIZONTAL_ALIGNMENT_CENTER, size.x, 23, Color("ffba62"))
		return
	var overlay := hud.map_overlay
	var world := hud.world
	var center := size * 0.5
	var pos := hud.truck.global_position
	var origin := center - Vector2(pos.x, pos.z) * PX_PER_M
	if hud.gnss_glitch > 0.0:
		origin += Vector2.from_angle(hud._anim_time * 31.0) * 12.0 * hud.gnss_glitch
	var low := Vector2(world.terrain_x_min, world.terrain_z_min)
	var high := Vector2(world.terrain_x_max, world.terrain_z_max)
	var bounds := Rect2(origin + low * PX_PER_M, (high - low) * PX_PER_M)
	draw_texture_rect(overlay.get_baked_texture(), bounds, false)
	# The tablet is seen at an angle. Draw in larger units to thicken the
	# standard route strokes without changing their position on the map.
	const STROKE := 1.8
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * STROKE)
	overlay.draw_routes(self, Rect2(Vector2.ZERO, size / STROKE), origin / STROKE, Vector2.ONE * PX_PER_M / STROKE)
	draw_set_transform(Vector2.ZERO)
	if overlay.has_target:
		_marker(origin, overlay.target_pos, MapOverlay.PHOSPHOR)
	if overlay.has_waypoint:
		_marker(origin, overlay.waypoint_pos, MapOverlay.CYAN)
	var forward := -hud.truck.global_basis.z
	var direction := Vector2(forward.x, forward.z).normalized()
	var side := direction.orthogonal()
	var arrow := PackedVector2Array([center + direction * 19, center - direction * 12 + side * 12,
			center - direction * 7, center - direction * 12 - side * 12])
	draw_circle(center, 22, Color(NIGHT, 0.8), true, -1, true)
	draw_colored_polygon(arrow, Color("249dff"))
	arrow.append(arrow[0])
	draw_polyline(arrow, WHITE, 2.8, true)
	draw_circle(Vector2(26, 27), 18, NIGHT, true, -1, true)
	draw_string(ThemeDB.fallback_font, Vector2(18, 35), "С", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, WHITE)
	if overlay.has_waypoint or overlay.has_target:
		var km := overlay.selected_km() if overlay.has_waypoint else overlay.target_km()
		var color := MapOverlay.CYAN if overlay.has_waypoint else MapOverlay.PHOSPHOR
		draw_rect(Rect2(size.x - 118, 7, 111, 35), NIGHT)
		draw_string(ThemeDB.fallback_font, Vector2(size.x - 118, 32), "%.1f км" % km, HORIZONTAL_ALIGNMENT_CENTER, 111, 23, color)


func _marker(origin: Vector2, destination: Vector3, color: Color) -> void:
	var offset := origin + Vector2(destination.x, destination.z) * PX_PER_M - size * 0.5
	# Project distant pins onto the edge along their actual bearing.
	var ratio := offset.abs() / (size * 0.5 - Vector2(13, 13))
	var pin := offset / maxf(1.0, maxf(ratio.x, ratio.y))
	var point := size * 0.5 + pin
	# Keep pins clear of the north indicator and the distance readout.
	if point.y < 54.0 and (point.x < 56.0 or point.x > size.x - 130.0):
		point = size * 0.5 + pin * ((54.0 - size.y * 0.5) / pin.y)
	draw_circle(point, 10, NIGHT, true, -1, true)
	draw_circle(point, 7, color, true, -1, true)
