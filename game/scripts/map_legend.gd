extends RefCounted
## Explains every line and mark of the map. Stands beside the map in a wide
## window and under it in a tall one, wherever the map stays larger.

const COLUMN_W := 206.0
const ROW_H := 20.0
const TITLE_H := 26.0
const GAP := 18.0
const FONT_SIZE := 13
const CREW := [Color("58dcff"), Color("ff92d0"), Color("b88eff"), Color("ff8fb8")]
const INK := Color(0.82, 0.86, 0.90)

var _items: Array


func _init(items: Array) -> void:
	_items = items


func column() -> Vector2:
	return Vector2(COLUMN_W, TITLE_H + _items.size() * ROW_H)


func band(width: float) -> Vector2:
	return Vector2(width, TITLE_H + ceilf(float(_items.size()) / _columns(width)) * ROW_H)


func draw(canvas: CanvasItem, font: Font, area: Rect2) -> void:
	canvas.draw_string(font, area.position + Vector2(0.0, 13.0), "ОБОЗНАЧЕНИЯ", HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, Color("f0b84b"))
	var columns := _columns(area.size.x)
	var rows := ceili(float(_items.size()) / columns)
	for i in _items.size():
		var cell := area.position + Vector2(floorf(float(i) / rows) * area.size.x / columns, TITLE_H + (i % rows) * ROW_H)
		_mark(canvas, _items[i], cell + Vector2(12.0, ROW_H * 0.5))
		canvas.draw_string(font, cell + Vector2(32.0, 15.0), _items[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1.0, FONT_SIZE, INK)


func _columns(width: float) -> int:
	return maxi(1, floori(width / COLUMN_W))


func flag(canvas: CanvasItem, at: Vector2, color: Color) -> void:
	canvas.draw_circle(at, 9.0, color)
	for index in 9:
		var offset := Vector2(index % 3, floori(index / 3.0)) * 4 - Vector2(6, 6)
		canvas.draw_rect(Rect2(at + offset, Vector2(4, 4)), Color.BLACK if index % 2 == 0 else Color.WHITE)


func _mark(canvas: CanvasItem, item: Array, at: Vector2) -> void:
	var color: Color = item[1]
	match item[0]:
		"race":
			flag(canvas, at, color)
		"line":
			canvas.draw_line(at - Vector2(11, 0), at + Vector2(11, 0), color, 2.5)
		"thin":
			canvas.draw_line(at - Vector2(11, 0), at + Vector2(11, 0), color, 1.2)
		"place":
			canvas.draw_circle(at, 4.5, color)
			canvas.draw_arc(at, 7.5, 0.0, TAU, 16, color, 1.5)
		"sos":
			canvas.draw_circle(at, 4.0, color)
			canvas.draw_arc(at, 8.5, 0.0, TAU, 20, Color("e8453c"), 2.0)
		"cross":
			canvas.draw_arc(at, 6.0, 0.0, TAU, 20, color, 1.8)
			canvas.draw_line(at - Vector2(9, 0), at + Vector2(9, 0), color, 1.4)
			canvas.draw_line(at - Vector2(0, 9), at + Vector2(0, 9), color, 1.4)
		"crew":
			for i in CREW.size():
				canvas.draw_circle(at + Vector2(i * 7.0 - 10.5, 0.0), 3.2, CREW[i])
		"area":
			canvas.draw_rect(Rect2(at - Vector2(9, 5), Vector2(18, 10)), color)
		"arrow":
			canvas.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -9), at + Vector2(6, 7), at + Vector2(-6, 7)]), color)
		_:
			canvas.draw_circle(at, 3.0, color)
