extends VBoxContainer
## Щит гаража: цифры машины сейчас и с примеряемой деталью.

const Stats := preload("res://scripts/vehicle_stats.gd")
const Bar := preload("res://scripts/stat_bar.gd")
const PAPER := Color("f5ecd4")
const MUTED := Color("a6c1b9")
const GOOD := Color("7fe08f")
const BAD := Color("ff6b57")
const ROWS := [
	{"key": "speed", "title": "Макс. скорость", "unit": "км/ч", "top": 160.0, "sign": 1},
	{"key": "pull", "title": "Тяга", "unit": "%", "top": 180.0, "sign": 1},
	{"key": "brakes", "title": "Тормоза", "unit": "%", "top": 180.0, "sign": 1},
	{"key": "springs", "title": "Жёсткость подвески", "unit": "%", "top": 180.0, "sign": 1},
	{"key": "clearance", "title": "Клиренс", "unit": "см", "top": 50.0, "sign": 1},
	{"key": "hull", "title": "Защита кузова", "unit": "%", "top": 50.0, "sign": 1},
	{"key": "cargo", "title": "Защита груза", "unit": "%", "top": 50.0, "sign": 1},
	{"key": "grip", "title": "Сцепление: снег и лёд", "unit": "%", "top": 180.0, "sign": 1},
	{"key": "fuel", "title": "Расход топлива", "unit": "%", "top": 180.0, "sign": -1},
]

var _lines := {}


func _ready() -> void:
	add_theme_constant_override("separation", 1)
	var heading := _label(self, "ХАРАКТЕРИСТИКИ", MUTED, 15)
	heading.custom_minimum_size.y = 30
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for row: Dictionary in ROWS:
		var block := VBoxContainer.new()
		block.size_flags_vertical = Control.SIZE_EXPAND_FILL
		block.alignment = BoxContainer.ALIGNMENT_CENTER
		block.add_theme_constant_override("separation", 0)
		add_child(block)
		var title := _label(block, row.title, MUTED, 14)
		var value := _label(block, "", PAPER, 17)
		var bar := Bar.new()
		block.add_child(bar)
		_lines[row.key] = {"title": title, "value": value, "bar": bar}


func compare(index: int, installed: Dictionary, trial: Dictionary) -> void:
	var now := Stats.new(index, installed)
	var then := Stats.new(index, trial)
	for row: Dictionary in ROWS:
		var line: Dictionary = _lines[row.key]
		var before := roundi(now.value(row.key))
		var after := roundi(then.value(row.key))
		var tint: Color = PAPER if before == after else (GOOD if (after - before) * row.sign > 0 else BAD)
		line.value.text = "%d %s" % [before, row.unit] if before == after else "%d %s → %d %s  %+d" % [before, row.unit, after, row.unit, after - before]
		line.value.add_theme_color_override("font_color", tint)
		line.bar.fill(before / float(row.top), after / float(row.top), tint)


func text(key: String) -> String:
	return _lines[key].value.text


func tint(key: String) -> Color:
	return _lines[key].value.get_theme_color("font_color")


func _label(parent: Control, caption: String, color: Color, size: int) -> Label:
	var label := Label.new()
	label.text = caption
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label
