extends VBoxContainer
## Пост покраски: часть машины, отделка и цвет примеряются до оплаты.

signal offered(job: Dictionary)

const Paint := preload("res://scripts/paint.gd")
const PAPER := Color("f5ecd4")
const RED := Color("c73929")
const DARK := Color("091b1e")

var _job := {}
var _part := "cab"
var _parts := HBoxContainer.new()
var _finishes := HBoxContainer.new()
var _swatches := HBoxContainer.new()
var _picker := ColorPickerButton.new()


func _init() -> void:
	add_theme_constant_override("separation", 2)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 24)
	add_child(top)
	for row: HBoxContainer in [_parts, _finishes, _swatches]:
		row.add_theme_constant_override("separation", 2)
	top.add_child(_parts)
	top.add_child(_finishes)
	_finishes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_swatches)
	_choice(_finishes, "Заводская", "").size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for finish: String in Paint.FINISHES:
		_choice(_finishes, Paint.FINISHES[finish].title, finish).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for color: String in Paint.PALETTE:
		var swatch := Button.new()
		swatch.name = color
		swatch.tooltip_text = Paint.PALETTE[color]
		swatch.custom_minimum_size = Vector2(0, 40)
		swatch.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		swatch.focus_mode = Control.FOCUS_NONE
		swatch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		swatch.pressed.connect(_colour.bind(color))
		_swatches.add_child(swatch)
	var own := Label.new()
	own.text = "   Свой цвет  "
	own.add_theme_font_size_override("font_size", 18)
	own.add_theme_color_override("font_color", PAPER)
	_swatches.add_child(own)
	_picker.custom_minimum_size = Vector2(110, 40)
	_picker.edit_alpha = false
	_picker.edit_intensity = false
	var backing := StyleBoxFlat.new()
	backing.bg_color = DARK
	backing.set_content_margin_all(12)
	_picker.get_popup().add_theme_stylebox_override("panel", backing)
	var picker := _picker.get_picker()
	picker.presets_visible = false
	picker.sampler_visible = false
	picker.color_modes_visible = false
	picker.can_add_swatches = false
	_picker.focus_mode = Control.FOCUS_NONE
	_picker.color_changed.connect(func(color: Color) -> void: _colour(color.to_html(false)))
	_swatches.add_child(_picker)


func open(job: Dictionary, parts: Array) -> void:
	for button in _parts.get_children():
		button.free()
	for part: String in parts:
		var button := _button(_parts, Paint.PARTS[part], _turn.bind(part))
		button.name = part
		button.custom_minimum_size.x = 150
	_part = parts[0]
	offer(job)


func offer(job: Dictionary) -> void:
	_job = job.duplicate(true)
	_refresh()
	offered.emit(job_offered())


func job_offered() -> Dictionary:
	return _job.duplicate(true)


func summary() -> String:
	var lines: Array = _parts.get_children().map(func(button: Button) -> String:
		var coat: Variant = _job.get(button.name)
		return "%s: %s" % [button.text, "заводская" if coat == null else Paint.FINISHES[coat.finish].title.to_lower()])
	return "  ·  ".join(lines)


func _turn(part: String) -> void:
	_part = part
	_refresh()


func _finish(finish: String) -> void:
	if finish.is_empty():
		_job.erase(_part)
	else:
		_job[_part] = {"color": _job.get(_part, {}).get("color", Paint.PALETTE.keys()[0]), "finish": finish}
	offer(_job)


func _colour(color: String) -> void:
	_job[_part] = {"color": color, "finish": _job.get(_part, {}).get("finish", "gloss")}
	offer(_job)


func _refresh() -> void:
	var coat: Dictionary = _job.get(_part, {})
	for button: Button in _parts.get_children():
		_style(button, button.name == _part)
	for button: Button in _finishes.get_children():
		_style(button, button.name == coat.get("finish", "factory"))
	for swatch: Control in _swatches.get_children():
		if not Paint.PALETTE.has(String(swatch.name)):
			continue
		var style := StyleBoxFlat.new()
		style.bg_color = Color(String(swatch.name))
		style.set_border_width_all(4 if swatch.name == coat.get("color", "") else 1)
		style.border_color = PAPER if swatch.name == coat.get("color", "") else DARK
		for state in ["normal", "hover", "pressed"]:
			swatch.add_theme_stylebox_override(state, style)
	_picker.color = Color(coat.get("color", "ffffff"))


func _choice(parent: Control, caption: String, finish: String) -> Button:
	var button := _button(parent, caption, _finish.bind(finish))
	button.name = "factory" if finish.is_empty() else finish
	return button


func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size.y = 40
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_color", PAPER)
	button.pressed.connect(callback)
	parent.add_child(button)
	return button


func _style(button: Button, active: bool) -> void:
	for state in ["normal", "hover", "pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = RED if active else (Color("235155") if state == "hover" else DARK)
		button.add_theme_stylebox_override(state, style)
