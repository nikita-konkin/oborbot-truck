extends CanvasLayer
## Полноэкранный пост примерки с независимой копией машины.

signal closed

const Parts := preload("res://scripts/parts.gd")
const Visuals := preload("res://scripts/tuning_visuals.gd")
const Hall := preload("res://scripts/workshop_hall.gd")
const Board := preload("res://scripts/stats_panel.gd")
const Booth := preload("res://scripts/paint_booth.gd")
const Paint := preload("res://scripts/paint.gd")
const VehicleLabels := preload("res://scripts/vehicle_labels.gd")
const INK := Color("102529")
const PAPER := Color("f5ecd4")
const MUTED := Color("a6c1b9")
const GOLD := Color("ffcb62")
const RED := Color("c73929")
const DARK := Color("091b1e")
const FLOOR := 0.231

var _career: CareerManager
var _money: EconomyState
var _site: String
var _galina_rep: int
var _index: int
var _slot := "body"
var _variant := 0
const Lamps := preload("res://scripts/vehicle_lights.gd")
var _lamps: Lamps
var _beams: Array[SpotLight3D] = []
var _lit := true
var _car: Node3D
var _camera := Camera3D.new()
var _view := SubViewport.new()
var _frame := TextureRect.new()
var _tabs: Array[Button] = []
var _options: Array[Button] = []
var _board := Board.new()
var _booth := Booth.new()
var _choices: HBoxContainer
var _balance: Label
var _status: Label
var _detail: Label
var _order: Button
var _condition: Label
var _repair_button: Button
var _angle := -0.85
var _pitch := 0.16
var _zoom := 1.0
var _radius := 10.0
var _target := Vector3.ZERO
var _paused: bool
var touch_mode := false

func _init(career: CareerManager, money: EconomyState, site := "", galina_rep := 0) -> void:
	_career = career
	_money = money
	_site = site
	_galina_rep = galina_rep
	_index = career.tuning_vehicle
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_paused = get_tree().paused
	get_tree().paused = true
	var root := ColorRect.new()
	root.color = INK
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	root.add_child(page)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_theme_constant_override("separation", 0)
	var header := _row(page, 80)
	var title := "Гараж .122" if _site == "kronstadt" else String(DispatchUI.POI_NAMES.get(_site, "Мастерская"))
	_label(header, "    " + title.to_upper() + "    ", PAPER, 22, RED)
	_label(header, "   " + TruckController.VEHICLES[_index].name, PAPER, 23).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_balance = _label(header, "", GOLD, 25)
	_button(header, "   ВЫХОД   " if touch_mode else "   ВЫХОД   [Esc]   ", close)
	var center := _row(page, 0)
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rail := VBoxContainer.new()
	rail.custom_minimum_size.x = 280
	rail.add_theme_constant_override("separation", 1)
	center.add_child(rail)
	for slot: String in Parts.NAMES:
		var tab := _button(rail, "   %02d    %s" % [_tabs.size() + 1, Parts.NAMES[slot]], _select.bind(slot))
		tab.alignment = HORIZONTAL_ALIGNMENT_LEFT
		tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_tabs.append(tab)
	_frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_frame.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(_frame)
	_frame.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_frame.gui_input.connect(_orbit)
	_frame.resized.connect(_resize)
	_scene()
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _fill(DARK))
	side.custom_minimum_size.x = 360
	center.add_child(side)
	var margin := MarginContainer.new()
	for edge in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + edge, 20)
	margin.add_theme_constant_override("margin_bottom", 10)
	side.add_child(margin)
	margin.add_child(_board)
	var caption := _row(page, 56 if touch_mode else 45)
	_status = _label(caption, "", GOLD, 16)
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if touch_mode:
		_button(caption, "ФАРЫ", _lights)
		_button(caption, "−", _magnify.bind(0.08))
		_button(caption, "+", _magnify.bind(-0.08))
		_button(caption, "ВИД", _reset)
	else:
		_label(caption, "Фары — F     /     Вращение — мышь     /     Масштаб — колесо     /     Сброс — ПКМ      ", MUTED, 16)
	_choices = _row(page, 80)
	for i in 3:
		var option := _button(_choices, "", _preview.bind(i))
		option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_options.append(option)
	page.add_child(_booth)
	_booth.offered.connect(_repaint)
	var footer := _row(page, 86)
	_detail = _label(footer, "", PAPER, 20)
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_order = _button(footer, "", _fit)
	_order.custom_minimum_size.x = 390
	var service := _row(page, 56 if touch_mode else 48)
	_condition = _label(service, "", MUTED, 16)
	_condition.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_repair_button = _button(service, "", _repair)
	_repair_button.custom_minimum_size.x = 240
	_select(_slot)

func _scene() -> void:
	_view.own_world_3d = true
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_frame.add_child(_view)
	_frame.texture = _view.get_texture()
	_view.add_child(Hall.new(_site))
	_car = load(TruckController.VEHICLES[_index].path).instantiate()
	_view.add_child(_car)
	VehicleLabels.apply(_car, TruckController.VEHICLES[_index].path)
	_lamps = Lamps.new(_car, TruckController.VEHICLES[_index].path)
	_lamps.add_tail_spots(_car)
	for side: float in [-1.0, 1.0]:
		var beam := SpotLight3D.new()
		beam.transform = _lamps.head_transform(side)
		beam.light_color = _lamps.color
		beam.light_energy = 5.0
		beam.spot_angle = 31.0
		beam.spot_range = 14.0
		beam.shadow_enabled = true
		_car.add_child(beam)
		_beams.append(beam)
	var bounds := Visuals._bounds(_car)
	_target.y = FLOOR + bounds.end.y * 0.5
	_radius = maxf(bounds.size.z * 1.40, bounds.end.y * 2.95)
	_view.add_child(_camera)
	_camera.fov = 34.0
	_camera.current = true
	_resize()

func _resize() -> void:
	_view.size = Vector2i(_frame.size).max(Vector2i(16, 16))
	if _camera.is_inside_tree():
		_point()

func _point() -> void:
	var direction := Vector3(sin(_angle) * cos(_pitch), sin(_pitch), -cos(_angle) * cos(_pitch))
	var distance := _radius * _zoom * maxf(1.0, 1.8 * _view.size.y / _view.size.x)
	_camera.position = _target + direction * minf(9.4, distance)
	_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(17.0)) * maxf(1.0, distance / 9.4)))
	_camera.look_at(_target)

func _orbit(event: InputEvent) -> void:
	if touch_mode and event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if (touch_mode and event is InputEventScreenDrag) or (event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_angle += event.relative.x * 0.008
		_pitch = clampf(_pitch + event.relative.y * 0.006, -0.03, 0.55)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP: _magnify(-0.08)
			MOUSE_BUTTON_WHEEL_DOWN: _magnify(0.08)
			MOUSE_BUTTON_RIGHT: _reset()
		return
	_point()

func _magnify(amount: float) -> void:
	_zoom = clampf(_zoom + amount, 0.65, 1.45)
	_point()

func _reset() -> void:
	_angle = -0.85
	_zoom = 1.0
	_pitch = 0.16
	_point()

func _select(slot: String) -> void:
	_slot = slot
	for i in _tabs.size():
		_style(_tabs[i], Parts.NAMES.keys()[i] == slot)
	_choices.visible = slot != "paint"
	_booth.visible = slot == "paint"
	if slot == "paint":
		_booth.open(_career.fitted().get("paint", {}), Paint.parts(_car, _index))
	else:
		_preview(_career.fitted().get(slot, 0))

func _preview(variant: int) -> void:
	_variant = variant
	var installed := _career.fitted()
	var current := int(installed.get(_slot, 0))
	installed[_slot] = variant
	_show(installed)
	for i in _options.size():
		var button := _options[i]
		button.visible = Parts.valid(_slot, i)
		if not button.visible:
			continue
		var price := _career.part_cost(_slot, i, _galina_rep)
		var tag := "Установлено" if i == current else ("В наличии" if price == 0 else "%d ₽" % price)
		button.text = Parts.title(_slot, i) + "\n" + tag
		_style(button, i == variant)
	var cost := _career.part_cost(_slot, variant, _galina_rep)
	_offer(current == variant, cost, "Штатное оборудование. Снятые детали остаются в гараже." if variant == 0 else Parts.ITEMS[_slot][variant - 1][2])

func _repaint(job: Dictionary) -> void:
	var installed := _career.fitted()
	var current: Dictionary = installed.get("paint", {})
	installed["paint"] = job
	_show(installed)
	_offer(job == current, _career.paint_cost(job, _galina_rep), _booth.summary())

func _offer(fitted: bool, cost: int, detail: String) -> void:
	_status.text = "      %s     /     %s" % ["НА МАШИНЕ" if fitted else "ПРИМЕРКА", Parts.NAMES[_slot].to_upper()]
	_detail.text = "     " + (preload("res://scripts/touch_words.gd").new().phrase(detail) if touch_mode else detail)
	_order.disabled = fitted or cost > _money.rubles
	_order.text = "УСТАНОВЛЕНО" if fitted else ("УСТАНОВИТЬ БЕСПЛАТНО" if cost == 0 else "КУПИТЬ И УСТАНОВИТЬ   /   %d ₽" % cost)
	if cost > _money.rubles:
		_order.text = "НЕ ХВАТАЕТ   %d ₽" % ceili(cost - _money.rubles)
	_style(_order, not _order.disabled)

func _show(installed: Dictionary) -> void:
	Visuals.apply(_car, _index, installed)
	_car.position.y = FLOOR + Visuals.stance(_car, _index, installed)
	Visuals.lights(_car, _lit)
	_board.compare(_index, _career.fitted(), installed)
	_balance.text = "%d ₽     " % int(_money.rubles)
	var repair := _career.repair_cost(_galina_rep)
	_condition.text = "     КУЗОВ %d%%   /   ШИНЫ %d%%" % [roundi(_career.hull_health_pct), roundi(_career.tire_health_pct)]
	if _galina_rep >= CareerManager.PERK_REP_THRESHOLD:
		_condition.text += "   /   СКИДКА ГАЛИНЫ −20%"
	elif _galina_rep <= CareerManager.HOSTILE_REP:
		_condition.text += "   /   ГАЛИНА В ОБИДЕ +25%"
	_repair_button.disabled = repair == 0 or repair > _money.rubles
	_repair_button.text = "РЕМОНТ · %d ₽" % repair if repair > 0 else "РЕМОНТ НЕ ТРЕБУЕТСЯ"
	_repair_button.tooltip_text = "Недостаточно рублей" if repair > _money.rubles else ""

func _fit() -> void:
	if _career.tuning_vehicle != _index:
		return
	if _slot == "paint":
		if _career.repaint(_booth.job_offered(), _money, _galina_rep):
			_refresh()
			_status.text = "      ГОТОВО     /     МАШИНА ПОКРАШЕНА"
	elif _career.fit(_slot, _variant, _money, _galina_rep):
		_refresh()
		_status.text = "      ГОТОВО     /     " + Parts.title(_slot, _variant).to_upper()

func _refresh() -> void:
	if _slot == "paint":
		_repaint(_booth.job_offered())
	else:
		_preview(_variant)

func _repair() -> void:
	if _career.repair_vehicle(_money, _galina_rep):
		_refresh()
		_status.text = "      РЕМОНТ ВЫПОЛНЕН"


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_headlights"):
		_lights()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("toggle_dispatch"):
		get_viewport().set_input_as_handled()
		close()

func _lights() -> void:
	_lit = not _lit
	_lamps.set_state(_lit, false)
	Visuals.lights(_car, _lit)
	for beam in _beams:
		beam.visible = _lit

func close() -> void:
	if is_queued_for_deletion():
		return
	get_tree().paused = _paused
	closed.emit()
	queue_free()

func _row(parent: Control, height: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = height
	row.add_theme_constant_override("separation", 2)
	parent.add_child(row)
	return row

func _label(parent: Control, caption: String, tint: Color, size: int, fill := INK) -> Label:
	var label := Label.new()
	label.text = caption
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", tint)
	label.add_theme_stylebox_override("normal", _fill(fill))
	parent.add_child(label)
	return label

func _button(parent: Control, caption: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	if touch_mode:
		button.custom_minimum_size = Vector2(72, 47)
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 19)
	button.pressed.connect(callback)
	parent.add_child(button)
	_style(button, false)
	return button

func _style(button: Button, active: bool) -> void:
	button.add_theme_stylebox_override("normal", _fill(RED if active else DARK))
	button.add_theme_stylebox_override("hover", _fill(Color("e34832") if active else Color("235155")))
	button.add_theme_stylebox_override("pressed", _fill(RED))
	button.add_theme_stylebox_override("disabled", _fill(DARK))
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(key, PAPER)
	button.add_theme_color_override("font_disabled_color", MUTED)

func _fill(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style
