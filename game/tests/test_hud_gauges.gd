extends SceneTree
## Проверяет, что строки приборов не накладываются друг на друга и помещаются в панель.

const SCREENS: Array[Vector2] = [Vector2(1280, 720), Vector2(1920, 1080)]
const DRIFT_TEXT := "ДРИФТ + СКОРОСТЬ +451 (×3.0)"
const EVENT_TEXT := "+99999 ХАЙП · +350 ₽ · +22% ТОКЕНОВ ★ РЕКОРД!"
const BRAKE_TEXT := "РУЧНИК · ПРОБЕЛ"
const TURBO_TEXT := "ТУРБО 100%"
const FUEL_TEXT := "ЗАРЯД 100%"
const TOKENS_TEXT := "ТОК 100,0%"

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_all_states_keep_rows_apart()
	_tokens_fill_smoothly()
	print("HUD gauge failures ", failures)
	quit(1 if failures else 0)


func _tokens_fill_smoothly() -> void:
	var hud := HudController.new()
	hud.economy = EconomyState.new()
	hud.economy.tokens_pct = 94.5
	root.add_child(hud)
	hud.economy.replenish(4.0)
	_check(is_equal_approx(hud.token_level(), 94.5), "Fill did not start at the old balance")
	hud._process(0.4)
	_check(is_equal_approx(hud.token_level(), 96.5), "Fill skipped the midpoint")
	hud.economy.replenish(6.0)
	_check(is_equal_approx(hud.token_level(), 96.5), "Second reward restarted the bar")
	_check(is_equal_approx(hud.token_gain, 5.5), "Reward ignored available capacity")
	hud._process(0.9)
	_check(is_equal_approx(hud.token_level(), 100.0), "Fill did not reach the balance")
	hud._process(3.0)
	hud.economy.replenish(1.0)
	_check(hud.token_gain == 0.0, "Full quota displayed a false reward")
	hud.free()


func _all_states_keep_rows_apart() -> void:
	var hud := HudController.new()
	if ResourceLoader.exists(HudController.SINO_FONT_PATH):
		hud.sino_font = ResourceLoader.load(HudController.SINO_FONT_PATH) as Font
	hud.truck = TruckController.new()
	hud.truck.low_gear = true
	hud.truck.is_electric = true
	hud.economy = EconomyState.new()
	hud.economy.fuel_pct = 100.0
	hud.economy.tokens_pct = 100.0
	hud.drift_scorer = DriftScorer.new()
	hud.oborbot = OborbotController.new()
	hud.oborbot.tokens_pct = 100.0
	hud.oborbot.at_wheel = true
	var view := HudController.HudView.new()
	view.hud = hud
	root.add_child(view)
	_check(view._tokens_label() == TOKENS_TEXT, "Token balance was missing")
	_check(ResourceLoader.exists("res://assets/fonts/tektur.ttf"), "Speed typeface was missing")
	_check(ResourceLoader.exists("res://assets/fonts/ibmplexmono.ttf"), "Radio typeface was missing")
	var combos: Array[Dictionary] = []
	for brake: bool in [false, true]:
		for mode: String in ["none", "drift", "event"]:
			for turbo: bool in [false, true]:
				combos.append({"brake": brake, "mode": mode, "turbo": turbo})
	for screen: Vector2 in SCREENS:
		view.size = screen
		var hint := view.controls_hint_rect()
		var points := view.controls_hint_size()
		var width := _width(view.body_font, HudController.CONTROLS_HINT, points) + 48.0
		_check(is_equal_approx(width, hint.size.x) and hint.get_center().x == screen.x * 0.5, "Controls did not refit after resize")
		for combo: Dictionary in combos:
			_apply(hud, combo)
			_check_rows(view, combo, screen)
	hud.oborbot.free()
	hud.truck.free()
	view.free()
	hud.free()


func _apply(hud: HudController, combo: Dictionary) -> void:
	hud.truck.is_handbraking = bool(combo.brake)
	hud.truck.has_dflash_turbo = bool(combo.turbo)
	hud.truck.turbo_heat_pct = 100.0
	hud.truck.is_drifting = combo.mode == "drift"
	hud.drift_scorer.live_mode_label = "ДРИФТ + СКОРОСТЬ"
	hud.drift_scorer.live_points = 451.0 if combo.mode == "drift" else 0.0
	hud.drift_scorer.combo_mult = 3.0 if combo.mode == "drift" else 1.0
	hud.drift_scorer.chain_ttl = DriftScorer.CHAIN_GRACE_S if combo.mode == "drift" else 0.0
	hud.drift_scorer.last_event_text = EVENT_TEXT
	hud.drift_scorer.last_event_ttl = 3.5 if combo.mode == "event" else 0.0
	hud.drift_scorer.last_event_positive = true


func _check_rows(view: HudController.HudView, combo: Dictionary, screen: Vector2) -> void:
	var panel := view.speedometer_rect()
	var rows := view.gauge_rows()
	var names: Array = rows.keys()
	for key: String in ["gear", "handbrake", "drift", "turbo", "fuel", "tokens", "oscilloscope", "arc"]:
		_check(rows.has(key), "Gauge layout lost %s at %dx%d" % [key, screen.x, screen.y])
	for first: int in names.size():
		var a: Rect2 = rows[names[first]]
		_check(panel.encloses(a), "%s left the speedometer panel at %dx%d (%s vs %s)" % [names[first], screen.x, screen.y, a, panel])
		for second: int in range(first + 1, names.size()):
			var b: Rect2 = rows[names[second]]
			_check(not a.intersects(b), "%s and %s overlap at %dx%d (%s vs %s)" % [names[first], names[second], screen.x, screen.y, a, b])
	_check_text_fits(view, rows, combo, screen)


func _check_text_fits(view: HudController.HudView, rows: Dictionary, combo: Dictionary, screen: Vector2) -> void:
	var font := view.display_font
	var gear := "КПП · " + view.hud.truck.gear_label()
	var drift := DRIFT_TEXT if combo.mode == "drift" else EVENT_TEXT
	var drift_size := 14 if combo.mode == "drift" else 12
	_check((rows.gear as Rect2).size.x >= _width(font, gear, 17), "Gear text wider than its row at %dx%d" % [screen.x, screen.y])
	_check((rows.handbrake as Rect2).size.x >= _width(font, BRAKE_TEXT, 15), "Handbrake text wider than its row at %dx%d" % [screen.x, screen.y])
	if combo.mode != "none":
		_check((rows.drift as Rect2).size.x >= _width(font, drift, drift_size), "Drift text wider than its row at %dx%d" % [screen.x, screen.y])
	_check((rows.turbo as Rect2).size.x >= 148.0 + 8.0 + _width(font, TURBO_TEXT, 12), "Turbo label leaves its row at %dx%d" % [screen.x, screen.y])
	_check((rows.fuel as Rect2).size.x >= 148.0 + 8.0 + _width(font, FUEL_TEXT, 12), "Fuel label leaves its row at %dx%d" % [screen.x, screen.y])
	_check((rows.tokens as Rect2).size.x >= 148.0 + 8.0 + _width(font, TOKENS_TEXT, 12), "Tokens label leaves its row at %dx%d" % [screen.x, screen.y])


func _width(font: Font, text: String, points: int) -> float:
	return font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
