class_name ScamPanel
extends RefCounted
## Draws the scammer duel on the visor: the offer, the oscilloscope strip with
## the sweeping marker and the verdict.

const UiArt := preload("res://scripts/ui_art.gd")

var _view: HudController.HudView
var _duel: ScamDuel


func _init(view: HudController.HudView, duel: ScamDuel) -> void:
	_view = view
	_duel = duel


func draw() -> void:
	var box := _view.scammer_rect()
	var accent := HudController.AMBER
	if _duel.phase == ScamDuel.Phase.WON:
		accent = HudController.PHOSPHOR
	elif _duel.phase == ScamDuel.Phase.LOST:
		accent = HudController.DANGER
	_view.draw_rect(box, Color(0.024, 0.04, 0.03, 0.8))
	_view._draw_glass_mist(box, 0, 1.35)
	_view.draw_line(Vector2(box.position.x + 24.0, box.position.y), Vector2(box.end.x - 24.0, box.position.y), HudController.CRIMSON, 2.2)
	_view.draw_line(Vector2(box.position.x + 48.0, box.end.y), Vector2(box.end.x - 48.0, box.end.y), Color(accent, 0.6), 1.0)
	var inner := box
	var portrait := UiArt.load_texture(UiArt.SCAMMER_AVATAR)
	if portrait != null and box.size.x >= 320.0:
		var pic := Rect2(box.position.x + 12.0, box.position.y + 11.0, 76.0, 76.0)
		var tint := Color(0.6, 0.6, 0.6, 0.55) if _duel.phase == ScamDuel.Phase.WON else Color(1.0, 1.0, 1.0, 0.96)
		_view.draw_texture_rect(portrait, pic, false, tint)
		_view.draw_rect(pic, Color(accent, 0.75), false, 1.5)
		if _duel.phase == ScamDuel.Phase.WON:
			_view.draw_line(pic.position + Vector2(6, 6), pic.end - Vector2(6, 6), HudController.DANGER, 3.0)
			_view.draw_line(Vector2(pic.end.x - 6, pic.position.y + 6), Vector2(pic.position.x + 6, pic.end.y - 6), HudController.DANGER, 3.0)
		inner = Rect2(box.position.x + 92.0, box.position.y, box.size.x - 92.0, box.size.y)
	match _duel.phase:
		ScamDuel.Phase.OFFER:
			_offer(inner, box)
		ScamDuel.Phase.PLAY:
			_hunt(inner, box)
		ScamDuel.Phase.WON:
			_verdict(inner, "СКАММЕР ЗАБАНЕН", "+%d ₽ · +5 репутации Никиты" % _duel.reward(), accent)
		ScamDuel.Phase.LOST:
			_verdict(inner, "СИГНАЛ УПУЩЕН", "Скаммер вытянул токены у Оборбота", accent)


func draw_quiet() -> void:
	var box := _view.scammer_corner_rect()
	_view.draw_rect(box, Color(0.024, 0.04, 0.03, 0.72))
	_view._draw_glass_mist(box, 0, 0.9)
	_view.draw_line(Vector2(box.position.x + 10.0, box.position.y), Vector2(box.end.x - 10.0, box.position.y), HudController.DIM, 1.6)
	_view._text(box.position + Vector2(12.0, 16.0), "警报 РАДИО-СКАММЕР НА ЛИНИИ", HudController.AMBER, 13, _view.display_font)
	_view._text_centered(Vector2(box.get_center().x, box.end.y - 10.0), _offer_line(box.size.x - 24.0), HudController.CREAM, 13, _view.body_font)


func _offer(box: Rect2, full: Rect2) -> void:
	var pulse := 0.5 + 0.5 * sin(_duel.left() * ScamDuel.OFFER_S * 6.0)
	var colour := HudController.AMBER.lerp(HudController.DANGER, pulse)
	_view.draw_multiline_string(_view.display_font, box.position + Vector2(12.0, 20.0), "警报 РАДИО-СКАММЕР: " + _duel.prompt, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - 24.0, 15, 3, colour)
	var line := _offer_line(box.size.x - 24.0)
	_view._text_centered(Vector2(box.get_center().x, box.end.y - 16.0), line, HudController.CREAM, 16, _view.body_font)
	_timer(full, colour)


func _offer_line(width: float) -> String:
	if _view.hud.touch_mode:
		return "Ответ — принять бой  ·  Отбой — не связываться" if _duel.antiscam else "Ответ — наугад 50/50  ·  Отбой — не связываться"
	if _duel.antiscam:
		return "[Y] Принять бой  ·  [Z] Не связываться"
	var full := "[Y] Ответить наугад · 50 на 50  ·  [Z] Не связываться"
	if _view.body_font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16).x <= width:
		return full
	return "[Y] Наугад 50/50 · [Z] Не связываться"


func _hunt(box: Rect2, full: Rect2) -> void:
	_view._text(box.position + Vector2(14.0, 20.0), "警报 ПЕЛЕНГ СКАММЕРА", HudController.AMBER, 14, _view.display_font)
	for index in ScamDuel.BANDS.size():
		var centre := Vector2(box.end.x - 176.0 + index * 18.0, box.position.y + 15.0)
		_view.draw_circle(centre, 6.0, Color(HudController.PHOSPHOR, 1.0 if index < _duel.caught else 0.2))
		_view.draw_arc(centre, 6.0, 0.0, TAU, 16, HudController.PHOSPHOR, 1.2)
	_view._text(Vector2(box.end.x - 110.0, box.position.y + 20.0), "ПОПЫТОК %d" % _duel.tries, HudController.CREAM, 14, _view.display_font)
	var strip := Rect2(box.position.x + 14.0, box.position.y + 30.0, box.size.x - 28.0, 44.0)
	_scope(strip)
	var hint := "ОТВЕТ, КОГДА МЕТКА В ПОЛОСЕ" if _view.hud.touch_mode else "ЖМИ [Y], КОГДА МЕТКА В ПОЛОСЕ"
	var colour := HudController.CREAM
	if _duel.flash > 0.0:
		hint = "ЕСТЬ ЗАХВАТ!" if _duel.hit else "МИМО!"
		colour = HudController.PHOSPHOR if _duel.hit else HudController.DANGER
	_view._text_centered(Vector2(box.get_center().x, box.end.y - 10.0), hint, colour, 15, _view.display_font)
	_timer(full, HudController.AMBER)


func _scope(strip: Rect2) -> void:
	var band := _duel.band()
	var zone := Rect2(strip.position.x + strip.size.x * band.x, strip.position.y, strip.size.x * (band.y - band.x), strip.size.y)
	_view.draw_rect(strip, Color(0.02, 0.05, 0.03, 0.9))
	_view.draw_rect(zone, Color(HudController.AMBER, 0.34))
	_view.draw_rect(zone, HudController.AMBER, false, 2.0)
	var wave := PackedVector2Array()
	for index in 121:
		var share := index / 120.0
		var strength := 17.0 if share >= band.x and share <= band.y else 3.0
		wave.append(Vector2(strip.position.x + strip.size.x * share, strip.get_center().y + sin(share * 190.0 + _duel.left() * 90.0) * strength))
	_view.draw_polyline(wave, HudController.PHOSPHOR, 1.4, true)
	var x := strip.position.x + strip.size.x * _duel.marker()
	_view.draw_line(Vector2(x, strip.position.y - 3.0), Vector2(x, strip.end.y + 3.0), HudController.CRIMSON_GLOW, 4.0)
	_view.draw_colored_polygon(PackedVector2Array([Vector2(x - 7.0, strip.position.y - 6.0), Vector2(x + 7.0, strip.position.y - 6.0), Vector2(x, strip.position.y + 4.0)]), HudController.CREAM)


func _verdict(box: Rect2, title: String, detail: String, accent: Color) -> void:
	_view._text_centered(Vector2(box.get_center().x, box.position.y + 46.0), "★ " + title, accent, 24, _view.display_font)
	_view._text_centered(Vector2(box.get_center().x, box.position.y + 74.0), detail, HudController.CREAM, 15, _view.body_font)


func _timer(box: Rect2, colour: Color) -> void:
	_view.draw_rect(Rect2(box.position.x, box.end.y - 3.0, box.size.x * _duel.left(), 3.0), Color(colour, 0.85))
