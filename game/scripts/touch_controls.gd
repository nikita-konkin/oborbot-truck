extends CanvasLayer
## Tracks each finger independently and presents the controls for the current driving or race phase.

const FONT := preload("res://assets/fonts/ibmplexmono.ttf")
const CREAM := Color("f4dfb6")
const GOLD := Color("eeb663")
const CRIMSON := Color("a73933")
const BRASS := Color("a88e52")
const INK := Color("151c1aeb")
const LIFT := 136.0
const ROW := 82.0
const PEDAL := Vector2(116, 116)
const HOLD := [&"steer_left", &"steer_right", &"throttle", &"brake_reverse", &"handbrake", &"turbo_boost", &"reel_winch", &"honk_horn", &"radio_yes"]
const SLIDE := [&"steer_left", &"steer_right", &"throttle", &"brake_reverse"]
const SLACK := 40.0
const TRAY := {
	&"toggle_dispatch": "ЗАКАЗЫ", &"toggle_journal": "ЖУРНАЛ", &"toggle_camera": "КАМЕРА", &"toggle_headlights": "ФАРЫ",
	&"toggle_radio": "РАДИО", &"story_next": "СЮЖЕТ", &"toggle_trailer": "ПРИЦЕП", &"toggle_winch": "ЛЕБЁДКА",
	&"toggle_autopilot": "АВТОПИЛОТ", &"toggle_low_gear": "ПОНИЖ.", &"reset_truck": "ВЫРОВНЯТЬ", &"tow_rescue": "ПОМОЩЬ",
	&"wipers": "ДВОРНИКИ", &"toggle_vr_visor": "ВИЗОР", &"toggle_oborbot": "ОБОРБОТ", &"toggle_stream_mode": "БЕЗ МАТА"
}

var game: Node
var tray := false
var keys := {}
var _panel := Control.new()
var _mode := ""
var _fingers := {}
var _pulses := {}
var _looks := {}


static func available(mobile: bool = OS.has_feature("mobile"), screen: bool = DisplayServer.is_touchscreen_available(), args: PackedStringArray = OS.get_cmdline_user_args()) -> bool:
	return "--touch" in args or (mobile and screen)


static func safe(window: Window) -> Rect2:
	var viewport := window.get_visible_rect()
	if not OS.has_feature("mobile"):
		return viewport
	var display := Rect2(DisplayServer.get_display_safe_area())
	display.position -= Vector2(DisplayServer.window_get_position(window.get_window_id()))
	var area := (window.get_stretch_transform().affine_inverse() * display).intersection(viewport)
	return area if area.has_area() else viewport


static func button(caption: String, action: Callable) -> Button:
	var key := Button.new()
	key.text = caption
	key.focus_mode = Control.FOCUS_NONE
	key.custom_minimum_size = Vector2(74, 72)
	key.add_theme_font_override("font", FONT)
	key.add_theme_font_size_override("font_size", 18)
	for style in ["normal", "hover", "pressed"]:
		var frame := StyleBoxFlat.new()
		frame.bg_color = INK if style == "normal" else Color("46392b")
		frame.border_color = BRASS if style == "normal" else GOLD
		frame.set_border_width_all(2)
		frame.set_content_margin_all(12)
		key.add_theme_stylebox_override(style, frame)
	key.pressed.connect(action)
	return key


static func loosen(host: Control) -> void:
	for control: Control in host.find_children("*", "Control", true, false):
		if control.mouse_filter == Control.MOUSE_FILTER_STOP and not (control is BaseButton or control is Range):
			control.mouse_filter = Control.MOUSE_FILTER_PASS


func _init(scene: Node) -> void:
	game = scene
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_panel.draw.connect(_draw)
	add_child(_panel)
	sync()


func sync() -> void:
	var mode: String = "" if game.is_modal_open() else ("road" if game.races.phase.is_empty() else game.races.phase)
	if mode != _mode:
		release()
		tray = false
		_mode = mode
	visible = not mode.is_empty()
	var area := safe(get_window())
	game.hud.touch_bottom = get_window().get_visible_rect().end.y - area.end.y
	var next := layout(area)
	if next != keys:
		keys = next
		for index in _fingers.keys():
			if not keys.has(_fingers[index]):
				_end(index, Vector2.INF, false)
		_panel.queue_redraw()


func layout(area: Rect2) -> Dictionary:
	var layout := {}
	var center := area.get_center().x
	var middle := area.get_center().y
	match _mode:
		"road", "drive":
			_drive(layout, area)
			if _mode == "drive":
				_row(layout, {&"race_reset": "К ВОРОТАМ +6 с", &"ui_cancel": "СОЙТИ"}, center, area.end.y - 86.0, Vector2(164, 74))
			else:
				_road(layout, area)
		"offer":
			var actions := {&"ui_cancel": "УЕХАТЬ"}
			if game.races.refusal.is_empty():
				if game.races.cases.rematch(game.races.course):
					actions[&"raise"] = "СНИЗИТЬ СТАВКУ" if game.races.raised else "ПОДНЯТЬ СТАВКУ"
				if game.economy.rubles >= game.races.entry:
					actions[&"ui_accept"] = "НА СТАРТ"
			_row(layout, actions, center, middle + 242, Vector2(200, 74))
		"quit":
			_row(layout, {&"ui_cancel": "ПРОДОЛЖИТЬ", &"ui_accept": "СОЙТИ"}, center, middle + 114, Vector2(188, 74))
		"result":
			var title := "ПОВТОРИТЬ ЗАПИСЬ" if not game.races.saved else ("НА ЛИНИЮ" if game.races.cases.pending.is_empty() else "К ЧЕМОДАНАМ")
			_row(layout, {&"ui_accept": title}, center, middle + 114, Vector2(240, 74))
		"cases":
			if game.races.cases.chosen == -1:
				_row(layout, {&"case_0": "ЧЕМОДАН 1", &"case_1": "ЧЕМОДАН 2", &"case_2": "ЧЕМОДАН 3"}, center, middle + 168, Vector2(268, 74))
			else:
				var title := "НА ЛИНИЮ" if game.races.saved else "ПОВТОРИТЬ ЗАПИСЬ"
				_row(layout, {&"ui_accept": title}, center, middle + 276, Vector2(240, 74))
	return layout


func _drive(layout: Dictionary, area: Rect2) -> void:
	var left := area.position.x + 12.0
	var right := area.end.x - 12.0 - PEDAL.x
	var y := area.end.y - 12.0 - PEDAL.y
	var step := PEDAL.x + 8.0
	_key(layout, &"steer_left", "◀", Vector2(left, y), PEDAL)
	_key(layout, &"steer_right", "▶", Vector2(left + step, y), PEDAL)
	_key(layout, &"handbrake", "РУЧНИК", Vector2(left + step * 2.0, y), PEDAL)
	_key(layout, &"throttle", "ГАЗ", Vector2(right, y), PEDAL)
	_key(layout, &"brake_reverse", "ТОРМОЗ", Vector2(right - step, y), PEDAL)
	_key(layout, &"honk_horn", "СИГНАЛ", Vector2(right - step * 2.0, y), PEDAL)
	if game.winch.is_attached and _mode == "road":
		_key(layout, &"reel_winch", "ТЯНУТЬ", Vector2(right, y - ROW), Vector2(PEDAL.x, 74))
	elif game.truck.has_dflash_turbo:
		_key(layout, &"turbo_boost", "ТУРБО", Vector2(right, y - ROW), Vector2(PEDAL.x, 74))


func _road(layout: Dictionary, area: Rect2) -> void:
	var step := PEDAL.x + 8.0
	var side := Vector2(area.end.x - 12.0 - PEDAL.x - step * 2.0, area.end.y - 12.0 - PEDAL.y - ROW)
	var view: Control = game.hud._view
	var above: float = view.speedometer_rect().position.y - ROW
	var center := area.get_center().x
	_key(layout, &"tray", "СВЕРНУТЬ" if tray else "ЕЩЁ", side, Vector2(PEDAL.x, 74))
	_key(layout, &"interact", "ДЕЙСТВИЕ", side + Vector2(step, 0), Vector2(PEDAL.x, 74))
	_key(layout, &"ui_cancel", "МЕНЮ", Vector2(area.position.x + 12.0, above), Vector2(PEDAL.x, 74))
	_key(layout, &"toggle_map", "КАРТА", Vector2(area.position.x + 12.0 + step, above), Vector2(PEDAL.x, 74))
	if game.scam.duel != null:
		_row(layout, {&"radio_yes": "ОТВЕТ", &"radio_no": "ОТБОЙ"}, center, area.end.y - 367.0, Vector2(180, 74))
	if tray:
		var actions := TRAY.keys()
		var from := maxf(center - 204.0, view.telemetry_rect(view.telemetry_lines()).end.x + 4.0)
		var width := minf(96.0, (view.chat_rect().position.x - 4.0 - from - 24.0) / 4.0)
		for index in actions.size():
			var spot := Vector2(from + (index % 4) * (width + 8.0), area.end.y - 367.0 - ROW * (4.0 - floorf(index / 4.0)))
			_key(layout, actions[index], TRAY[actions[index]], spot, Vector2(width, 74))


func _row(layout: Dictionary, actions: Dictionary, center: float, y: float, size: Vector2) -> void:
	var x := center - ((size.x + 8.0) * actions.size() - 8.0) / 2.0
	for action: StringName in actions:
		_key(layout, action, actions[action], Vector2(x, y), size)
		x += size.x + 8.0


func _key(layout: Dictionary, action: StringName, caption: String, spot: Vector2, size: Vector2) -> void:
	layout[action] = {"box": Rect2(spot, size), "caption": caption}


func _process(_delta: float) -> void:
	sync()


func _physics_process(_delta: float) -> void:
	for action in _pulses.keys():
		if Engine.get_physics_frames() > _pulses[action]:
			Input.action_release(action)
			_pulses.erase(action)
			_panel.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenTouch:
		_press(event.index, event.position, event.pressed, event.canceled)
	elif event is InputEventScreenDrag:
		_drag(event.index, event.position, event.relative)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_press(-2, event.position, event.pressed, event.canceled)
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		_drag(-2, event.position, event.relative)


func _press(index: int, spot: Vector2, pressed: bool, canceled: bool) -> void:
	get_viewport().set_input_as_handled()
	if not pressed or canceled:
		_end(index, spot, not canceled)
		return
	for action: StringName in keys:
		if not keys[action].box.has_point(spot):
			continue
		_fingers[index] = action
		if action in HOLD:
			Input.action_press(action)
		_panel.queue_redraw()
		return
	if _looks.size() < 2 and _mode in ["road", "drive"] and game.truck.controls_enabled:
		_looks[index] = spot


func _drag(index: int, spot: Vector2, motion: Vector2) -> void:
	get_viewport().set_input_as_handled()
	if _fingers.has(index):
		_slide(index, spot)
	if not _looks.has(index) or not game.truck.controls_enabled:
		return
	var before := _spread()
	_looks[index] = spot
	if _looks.size() == 1:
		game.truck.drag_look(motion)
	else:
		game.truck.zoom((before - _spread()) / 40.0)


func _slide(index: int, spot: Vector2) -> void:
	var action: StringName = _fingers[index]
	if not action.is_empty() and (action not in HOLD or keys[action].box.has_point(spot)):
		return
	var next := &""
	for other: StringName in SLIDE:
		if keys.has(other) and keys[other].box.has_point(spot):
			next = other
	if next.is_empty() and not action.is_empty() and keys[action].box.grow(SLACK).has_point(spot):
		return
	_end(index, spot, false)
	_fingers[index] = next
	if not next.is_empty():
		Input.action_press(next)


func _spread() -> float:
	return maxf(1.0, _looks.values()[0].distance_to(_looks.values()[-1]))


func _end(index: int, spot: Vector2, activate: bool) -> void:
	if _looks.erase(index) and _looks.is_empty():
		game.truck.release_look()
	if not _fingers.has(index):
		return
	var action: StringName = _fingers[index]
	_fingers.erase(index)
	if action in HOLD:
		if action not in _fingers.values():
			Input.action_release(action)
	elif activate and keys.has(action) and keys[action].box.has_point(spot):
		_tap(action)
	_panel.queue_redraw()


func _tap(action: StringName) -> void:
	if action == &"tray":
		tray = not tray
		sync()
		return
	tray = tray and action == &"toggle_radio"
	if action == &"ui_cancel":
		game.back()
	elif _mode not in ["road", "drive"] or action == &"race_reset":
		game.races.command(action)
	else:
		Input.action_press(action)
		_pulses[action] = Engine.get_physics_frames() + 1
	sync()


func release() -> void:
	for index in _fingers.keys():
		_end(index, Vector2.INF, false)
	for action in _pulses:
		Input.action_release(action)
	_pulses.clear()
	for index in _looks.keys():
		_end(index, Vector2.INF, false)
	_panel.queue_redraw()


func _draw() -> void:
	var held := _fingers.values()
	for action in keys:
		var box: Rect2 = keys[action].box
		var caption: String = keys[action].caption
		var hot: bool = action in held or _pulses.has(action) or (action == &"tray" and tray)
		var points := 22
		while FONT.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > box.size.x - 18.0:
			points -= 1
		_panel.draw_rect(box, Color("59442eee") if hot else INK)
		_panel.draw_rect(box, GOLD if hot else BRASS, false, 2.0)
		_panel.draw_rect(Rect2(box.position + Vector2(3, 3), Vector2(4, box.size.y - 6)), CRIMSON if action in [&"ui_cancel", &"brake_reverse", &"handbrake"] else BRASS)
		_panel.draw_string(FONT, Vector2(box.position.x + 9.0, box.get_center().y + (FONT.get_ascent(points) - FONT.get_descent(points)) * 0.5), caption, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 13.0, points, CREAM)
