extends Control
## Small card of the open vote, on the right between the minimap with its route
## rows and the radio chat.

const TOP := 304.0
const HEIGHT := 108.0

var viewers: Node = null


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(_delta: float) -> void:
	queue_redraw()


func rect(screen: Vector2) -> Rect2:
	var width := minf(402.0, screen.x * 0.32)
	return Rect2(screen.x - width - 18.0, TOP, width, HEIGHT)


func _draw() -> void:
	if viewers == null or not viewers.vote.is_open():
		return
	var box := rect(size)
	draw_rect(box, Color(0.03, 0.042, 0.028, 0.78))
	draw_rect(Rect2(box.position, Vector2(3.0, box.size.y)), HudController.AMBER)
	_line(box, 0, "ГОЛОСОВАНИЕ ЗРИТЕЛЕЙ · %d с" % ceili(viewers.vote.left), HudController.AMBER)
	var options: Array[String] = viewers.options()
	for i in options.size():
		_line(box, i + 1, "!голос %d · %s — %d" % [i + 1, options[i], viewers.vote.count(i + 1)], HudController.CREAM)
	_line(box, 4, "сообщений в эфире: %d" % viewers.messages, HudController.DIM)


func _line(box: Rect2, row: int, text: String, color: Color) -> void:
	draw_string(ThemeDB.fallback_font, box.position + Vector2(12.0, 20.0 + row * 20.0), text, HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20.0, 14, color)
