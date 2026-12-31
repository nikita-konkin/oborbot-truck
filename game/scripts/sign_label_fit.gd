extends RefCounted
## Reusable metric fit for Label3D lettering mounted on a sign backing.
##
## Measures the caption synchronously through the font (longest line width plus
## the sum of line heights, outline added on every side) and scales pixel_size
## so the caption stays inside the backing with even padding, preserving aspect
## and never upscaling past the requested base size. Faces are single-sided and
## the back face is yawed PI so it reads left-to-right without bleeding through
## the front face or overlapping it.


static func mount(parent: Node3D, pos: Vector3, caption: String, backing: Vector2, padding: Vector2, base_font_size: int, base_pixel_size: float, outline_size: int, modulate: Color, outline_modulate: Color, back: bool, billboard: bool, visibility: float) -> Label3D:
	var label := Label3D.new()
	label.font = ThemeDB.get_fallback_font()
	label.text = caption
	label.font_size = base_font_size
	label.pixel_size = base_pixel_size
	label.outline_size = outline_size
	label.modulate = modulate
	label.outline_modulate = outline_modulate
	label.double_sided = false
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED if billboard else BaseMaterial3D.BILLBOARD_DISABLED
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.position = pos
	parent.add_child(label)
	fit(label, backing, padding, base_pixel_size)
	if back:
		label.rotation.y = PI
	if visibility > 0.0:
		label.visibility_range_end = visibility
	return label


static func fit(label: Label3D, backing: Vector2, padding: Vector2, base_pixel_size: float) -> float:
	var px := measure_px(label.text, label.font_size, label.outline_size)
	if px.x <= 0.0 or px.y <= 0.0:
		return 1.0
	var available := Vector2(backing.x - padding.x * 2.0, backing.y - padding.y * 2.0)
	var scale := clampf(minf(available.x / (px.x * base_pixel_size), available.y / (px.y * base_pixel_size)), 0.0, 1.0)
	label.pixel_size = base_pixel_size * scale
	return scale


static func measure_px(caption: String, font_size: int, outline_size: int) -> Vector2:
	var font := ThemeDB.get_fallback_font()
	var lines := caption.split("\n")
	var line_h := float(font.get_height(font_size))
	var width := 0.0
	for line: String in lines:
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return Vector2(width + outline_size * 2.0, line_h * lines.size() + outline_size * 2.0)


static func measure(label: Label3D) -> Vector2:
	var px := measure_px(label.text, label.font_size, label.outline_size)
	return Vector2(px.x, px.y) * label.pixel_size


static func rendered(label: Label3D) -> Vector2:
	var box := label.get_aabb()
	return Vector2(box.size.x, box.size.y)
