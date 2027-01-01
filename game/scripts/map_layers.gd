## Visibility preferences for the full map, independent of the minimap and travel destinations.
extends RefCounted

const GROUPS := {
	"places": ["Города и объекты", Color("d19eff")],
	"garages": ["Гаражи", Color("62de8c")],
	"fuel": ["Заправки", Color("f0b84b")],
	"posts": ["КПП и посты ДПС", Color("e8453c")],
	"races": ["Гонки", Color("f0b84b")],
	"drivers": ["Водители и SOS", Color("ff92d0")],
	"traffic": ["Транспорт и роверы", Color("fff0a1")],
	"hazards": ["Сугробы и тонкий лёд", Color("bdd5ed")],
}
const MODES := ["Авто", "Все", "При наведении", "Выкл"]
const GOLD := Color("f0b84b")
const GREEN := Color("62de8c")
const TEXT := Color("efe4c6")
var legend := false
var finger := false
var _hidden: Array[String] = []
var _mode := 0


func save() -> Dictionary:
	return {"hidden": _hidden.duplicate(), "labels": MODES[_mode]}


func restore(data: Variant) -> void:
	_hidden.clear()
	_mode = 0
	if data is Dictionary:
		_mode = maxi(0, MODES.find(data.get("labels")))
		if data.get("hidden") is Array:
			for id in GROUPS:
				if id in data.hidden:
					_hidden.append(id)


func enabled(id: String) -> bool:
	return id not in _hidden


func caption(rank: int, hover: bool, zoom: float, town: bool) -> bool:
	if rank == 0:
		return true
	match _mode:
		0:
			return hover or town or rank == 1 or zoom >= 1.65
		1:
			return true
		2:
			return hover
	return false


func toggle(id: String) -> void:
	match id:
		"labels":
			_mode = (_mode + 1) % MODES.size()
		"legend":
			legend = not legend
		"all":
			if _hidden.is_empty():
				_hidden.assign(GROUPS.keys())
			else:
				_hidden.clear()
		_:
			if enabled(id):
				_hidden.append(id)
			else:
				_hidden.erase(id)


func buttons(area: Rect2) -> Dictionary:
	var boxes := {"legend": Rect2(area.position + Vector2(area.size.x - (110 if finger else 94), 0), Vector2(110, 46) if finger else Vector2(94, 23))}
	if legend:
		return boxes
	var columns := maxi(1, floori(area.size.x / 206.0))
	var rows := ceili((GROUPS.size() + 2.0) / columns)
	var width := area.size.x / columns
	var top := 52.0 if finger else 28.0
	var height := minf(64.0 if finger else 35.0, (area.size.y - top) / rows)
	var index := 0
	for id in ["labels", "all"] + GROUPS.keys():
		var offset := Vector2(width * (index % columns), top + height * floorf(float(index) / columns))
		boxes[id] = Rect2(area.position + offset, Vector2(width - 3.0, height - 2.0))
		index += 1
	return boxes


func press(area: Rect2, point: Vector2) -> bool:
	var boxes := buttons(area)
	for id in boxes:
		if boxes[id].has_point(point):
			toggle(id)
			return true
	return false


func draw(view: Control, font: Font, area: Rect2, mouse: Vector2) -> void:
	if not legend:
		view.draw_string(font, area.position + Vector2(0, 29 if finger else 15), "СЛОИ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, GOLD)
	var boxes := buttons(area)
	for id in boxes:
		var box: Rect2 = boxes[id]
		var y := box.get_center().y
		var point := Vector2(box.position.x + 8, y + 5)
		var tint := TEXT
		var label := ""
		match id:
			"legend":
				label = "К СЛОЯМ" if legend else "ЛЕГЕНДА"
				tint = GOLD
			"labels":
				label = "Подписи  ·  " + MODES[_mode]
				tint = GREEN
			"all":
				label = "Только маршрут" if _hidden.is_empty() else "Показать всё"
				tint = GOLD
			_:
				label = GROUPS[id][0]
				tint = TEXT if enabled(id) else Color("94a09c")
				var mark := Rect2(box.position.x + 8, y - 6, 12, 12)
				view.draw_rect(mark, GROUPS[id][1] if enabled(id) else tint, false, 1.4)
				if enabled(id):
					view.draw_rect(mark.grow(-3.0), GROUPS[id][1])
				point.x += 21
		view.draw_rect(box, Color(tint, 0.19 if box.has_point(mouse) else (0.09 if not GROUPS.has(id) else 0.035)))
		view.draw_string(font, point, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 15 if finger else 13, tint)
