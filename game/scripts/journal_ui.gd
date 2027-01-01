class_name JournalUI
extends CanvasLayer
## Full-screen message log window opened by key 8 or the Esc menu.

signal closed

const Touch := preload("res://scripts/touch_controls.gd")
const CRIMSON := Color("c42c22")
const AMBER := Color("f0b84b")
const PHOSPHOR := Color("62de8c")
const TEXT := Color("efe4c6")
const BORDER := Color("b5995e")
const GOLD := Color("f5cf6b")
const VIEWER_COLOR := Color("e88464")
const SINO_FONT_PATH := "res://assets/fonts/orbita_vr_sino.ttf"
const KIND_TITLES := {
	"рация": "РАЦИЯ",
	"миха/оборбот": "МИХА/ОБОРБОТ",
	"уведомление": "УВЕДОМЛЕНИЕ",
	"зрители": "ЗРИТЕЛИ",
}

var journal: Journal = null
var _filter := "all"
var _scroll: ScrollContainer
var touch_mode := false
var _rows: VBoxContainer
var _count: Label
var _empty: Label
var _filters := {}
var _stick_bottom := true


func _init() -> void:
	layer = 12
	visible = false


func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.025, 0.036, 0.024, 0.84)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var screen := PanelContainer.new()
	shade.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen.anchor_left = 0.08
	screen.anchor_right = 0.92
	screen.anchor_top = 0.055
	screen.anchor_bottom = 0.945
	screen.add_theme_stylebox_override("panel", _frameless_box(Color.TRANSPARENT, 0, Color.TRANSPARENT, 0))
	screen.theme = _terminal_theme()
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 12)
	screen.add_child(layout)
	var top := HBoxContainer.new()
	layout.add_child(top)
	var link := _label(top, "● ВОЛНОВОД «ОРБИТА-33» · АРХИВ СООБЩЕНИЙ · ГОСТ 2033", PHOSPHOR, 12)
	_apply_sino_font(link)
	_count = _label(top, "", AMBER, 12)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_apply_sino_font(_count)
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", _underline_box(Color(CRIMSON, 0.16), CRIMSON, 10, 3))
	layout.add_child(banner)
	var title := _label(banner, "★ ЖУРНАЛ СООБЩЕНИЙ · НЕВСКАЯ ГУБА · ГОСТ 2033  [日志]", TEXT, 22)
	_apply_sino_font(title)
	var nav := HBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	layout.add_child(nav)
	for item in Journal.FILTERS:
		var id := String(item.id)
		var tab := _button(nav, String(item.title), set_filter.bind(id))
		tab.toggle_mode = true
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_filters[id] = tab
	var close := _button(nav, "ЗАКРЫТЬ" if touch_mode else "[×] ЗАКРЫТЬ (8/Esc)", set_open.bind(false))
	close.custom_minimum_size.x = 130.0 if touch_mode else 190.0
	if touch_mode:
		for key: Button in nav.get_children():
			key.custom_minimum_size.y = 52.0
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = false
	layout.add_child(_scroll)
	_rows = VBoxContainer.new()
	_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows.add_theme_constant_override("separation", 8)
	_scroll.add_child(_rows)
	_empty = _label(layout, "Сообщений пока нет", AMBER, 16)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if touch_mode:
		var pages := HBoxContainer.new()
		pages.alignment = BoxContainer.ALIGNMENT_CENTER
		layout.add_child(pages)
		for direction in [-1.0, 1.0]:
			var key := _button(pages, "↑ РАНЬШЕ" if direction < 0 else "↓ ПОЗЖЕ", scroll_page.bind(direction))
			key.custom_minimum_size = Vector2(140, 52)
	else:
		var hint := _label(layout, "Прокрутка: колесо мыши · ↑ ↓ · PageUp / PageDown · Home / End", PHOSPHOR, 14)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bind_journal()
	_sync_filters()
	if visible:
		if journal != null:
			journal.mark_read()
		_rebuild()
		_stick_bottom = true


func _bind_journal() -> void:
	if journal != null and is_node_ready() and not journal.changed.is_connected(_on_journal_changed):
		journal.changed.connect(_on_journal_changed)


func _on_journal_changed() -> void:
	if not visible or journal == null:
		return
	journal.mark_read()
	_rebuild()
	_stick_bottom = true


func toggle() -> bool:
	set_open(not visible)
	return visible


func set_open(open: bool) -> void:
	if open:
		_bind_journal()
		visible = true
		if journal != null:
			journal.mark_read()
		if is_node_ready():
			_rebuild()
			_stick_bottom = true
			_scroll_to_bottom()
		return
	var was := visible
	visible = false
	if was:
		closed.emit()


func is_open() -> bool:
	return visible


func set_filter(id: String) -> void:
	for item in Journal.FILTERS:
		if String(item.id) == id:
			_filter = id
			break
	_sync_filters()
	if visible:
		_rebuild()
		_stick_bottom = true
		_scroll_to_bottom()


func _sync_filters() -> void:
	for id: String in _filters:
		var button := _filters[id] as Button
		if button != null:
			button.set_pressed_no_signal(id == _filter)


func _rebuild() -> void:
	if _rows == null:
		return
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.free()
	var list := journal.filtered(_filter) if journal != null else []
	for entry in list:
		_add_row(entry)
	if touch_mode:
		Touch.loosen(_rows)
	_empty.visible = list.is_empty()
	_count.text = "ЗАПИСЕЙ: %d  ·  ВСЕГО: %d" % [list.size(), journal.entries.size() if journal != null else 0]


func _add_row(entry: Dictionary) -> void:
	var panel := PanelContainer.new()
	var box := _frameless_box(Color(0.09, 0.125, 0.085, 0.34), 10, Color(BORDER, 0.24), 0)
	box.border_width_bottom = 1
	panel.add_theme_stylebox_override("panel", box)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.set_meta("kind", entry.kind)
	_rows.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)
	var time_label := _label(row, _time_label(float(entry.time)), AMBER, 14)
	time_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	time_label.custom_minimum_size.x = 52
	var kind := String(entry.kind)
	var kind_label := _label(row, String(KIND_TITLES.get(kind, kind)), _kind_color(kind), 13)
	kind_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	kind_label.custom_minimum_size.x = 132
	var who_label := _label(row, String(entry.who), TEXT, 15)
	who_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	who_label.custom_minimum_size.x = 168
	who_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var body := String(entry.text)
	if int(entry.count) > 1:
		body += " ×%d" % int(entry.count)
	var body_label := _label(row, body, TEXT, 15)
	body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _kind_color(kind: String) -> Color:
	match kind:
		Journal.VOICE:
			return PHOSPHOR
		Journal.NOTICE:
			return GOLD
		Journal.VIEWERS:
			return VIEWER_COLOR
	return AMBER


func _time_label(hours: float) -> String:
	var wrapped := fposmod(hours, 24.0)
	var hour := floori(wrapped)
	var minute := floori((wrapped - floorf(wrapped)) * 60.0)
	return "%02d:%02d" % [hour, minute]


func _process(_delta: float) -> void:
	if visible and _stick_bottom:
		_scroll_to_bottom()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_stick_bottom = false
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			scroll_by(-72.0)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			scroll_by(72.0)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode if event.keycode != 0 else event.physical_keycode
		var handled := true
		match key:
			KEY_UP:
				scroll_by(-48.0)
			KEY_DOWN:
				scroll_by(48.0)
			KEY_PAGEUP:
				scroll_page(-1.0)
			KEY_PAGEDOWN:
				scroll_page(1.0)
			KEY_HOME:
				_scroll_vertical(0)
			KEY_END:
				_stick_bottom = true
				_scroll_to_bottom()
			_:
				handled = false
		if handled:
			get_viewport().set_input_as_handled()


func scroll_by(amount: float) -> void:
	_stick_bottom = false
	_scroll_vertical(_scroll_value() + amount)


func scroll_page(direction: float) -> void:
	_stick_bottom = false
	_scroll_vertical(_scroll_value() + direction * maxf(80.0, _scroll.size.y * 0.8))


func _scroll_value() -> float:
	return float(_scroll.scroll_vertical) if _scroll != null else 0.0


func _scroll_vertical(value: float) -> void:
	if _scroll == null:
		return
	_scroll.scroll_vertical = clampi(int(value), 0, _max_scroll())


func _scroll_to_bottom() -> void:
	if _scroll == null:
		return
	_scroll.scroll_vertical = _max_scroll()


func _max_scroll() -> int:
	if _scroll == null:
		return 0
	var bar := _scroll.get_v_scroll_bar()
	return maxi(0, int(bar.max_value - bar.page))


func _apply_sino_font(ctrl: Control) -> void:
	if ResourceLoader.exists(SINO_FONT_PATH):
		var font := ResourceLoader.load(SINO_FONT_PATH) as Font
		if font != null:
			ctrl.add_theme_font_override("font", font)


func _label(parent: Control, caption: String, color: Color, font_size: int = 16) -> Label:
	var label := Label.new()
	label.text = caption
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(158.0, 44.0)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button


func _terminal_theme() -> Theme:
	var theme := Theme.new()
	if ResourceLoader.exists(SINO_FONT_PATH):
		var sino := ResourceLoader.load(SINO_FONT_PATH) as Font
		if sino != null:
			theme.set_font("font", "Button", sino)
	theme.set_font_size("font_size", "Button", 15)
	theme.set_color("font_color", "Button", TEXT)
	theme.set_color("font_hover_color", "Button", GOLD)
	theme.set_color("font_pressed_color", "Button", TEXT)
	theme.set_color("font_hover_pressed_color", "Button", GOLD)
	theme.set_color("font_disabled_color", "Button", Color("6b7360"))
	theme.set_stylebox("normal", "Button", _underline_box(Color(0.12, 0.16, 0.11, 0.38), Color(BORDER, 0.35), 10, 2))
	theme.set_stylebox("hover", "Button", _underline_box(Color(0.19, 0.24, 0.16, 0.62), AMBER, 10, 2))
	theme.set_stylebox("pressed", "Button", _underline_box(Color(CRIMSON, 0.32), CRIMSON, 10, 3))
	theme.set_stylebox("hover_pressed", "Button", _underline_box(Color(CRIMSON, 0.45), GOLD, 10, 3))
	theme.set_stylebox("disabled", "Button", _underline_box(Color(0.06, 0.08, 0.05, 0.22), Color(0.28, 0.32, 0.24, 0.25), 10, 1))
	theme.set_stylebox("focus", "Button", _underline_box(Color.TRANSPARENT, PHOSPHOR, 0, 2))
	return theme


func _frameless_box(fill: Color, padding: int, accent: Color, left_width: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = accent
	box.border_width_left = left_width
	box.border_width_top = 0
	box.border_width_right = 0
	box.border_width_bottom = 0
	box.set_content_margin_all(padding)
	return box


func _underline_box(fill: Color, line_color: Color, padding: int, line_h: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = line_color
	box.border_width_left = 0
	box.border_width_top = 0
	box.border_width_right = 0
	box.border_width_bottom = line_h
	box.set_content_margin_all(padding)
	return box
