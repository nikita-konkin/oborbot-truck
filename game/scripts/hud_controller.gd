class_name HudController
extends CanvasLayer
## HudController renders the futuristic Soviet-Sino "ОРБИТА-ВР · БУРАН-33"
## optical waveguide AR helmet HUD: USSR-2033 palette (bakelite olive, enamel
## crimson, brass, warm cream, VFD phosphor green) fused with futuristic
## Buran/MiG-29 holographic optics: translucent waveguide glass,
## segmented dual-ring holographic speedometer, live Oborbot
## VFD oscilloscope waveform, rotating radar sweep, and 3D AR laser beacons.

const CabNavigation := preload("res://scripts/cab_navigation.gd")
const UiArt := preload("res://scripts/ui_art.gd")
const Touch := preload("res://scripts/touch_controls.gd")
const CRIMSON := Color("d13228")     # USSR enamel crimson red
const CRIMSON_GLOW := Color("ff4d42")
const AMBER := Color("f0b84b")       # Vintage ZIL dash lamp & sodium amber
const CREAM := Color("efe4c6")       # Warm GOST cream
const PHOSPHOR := Color("62de8c")    # Soviet VFD (ИВ-18 / С1-65) phosphor green
const BRASS := Color("b5995e")       # GOST brass trim
const OLIVE_LINE := Color("566647")
const DANGER := Color("f0453b")
const DIM := Color("7d8774")
const GOLD := Color("f5cf6b")
const WIPER_DURATION := 0.85
const BOOT_DURATION := 0.72
const MINIMAP_HALF_SPAN_M := 950.0
const RADIO := preload("res://assets/fonts/ibmplexmono.ttf")
const DIGITS := preload("res://assets/fonts/digits.tres")
const SINO_FONT_PATH := "res://assets/fonts/orbita_vr_sino.ttf"
const SOS_WORLD_RANGE_M := 400.0
const SOS_FADE_M := 60.0
const CONTROLS_HINT := "WASD езда · Пробел ручник · W+S резина · L пониж · Q/K сигнал · P дворники · Shift турбо · X визор · J заказы/гараж · U сюжет · 0 автопилот · 9 тихий режим · H эвакуатор · Tab карта · 8 журнал · G/V лебёдка · T прицеп · C камера · E помощь/АЗС/цех · F5 сейв · Esc меню"

const MINI_POIS := {
	"sestroretsk_azs": ["АЗС", Color("62de8c")],
	"zelenogorsk_azs": ["АЗС", Color("62de8c")],
	"kronstadt_azs": ["АЗС", Color("62de8c")],
	"bronka_azs": ["АЗС", Color("62de8c")],
	"gorskaya_azs": ["АЗС", Color("62de8c")],
	"pesochny_azs": ["АЗС", Color("62de8c")],
	"arfa_azs": ["АЗС", Color("62de8c")],
	"peterhof_azs": ["АЗС", Color("62de8c")],
	"sestroretsk_garage": ["ГАРАЖ", Color("62de8c")],
	"ice_ramp_sestroretsk": ["ЛЁД", Color("efe4c6")],
	"gsk_u_deda": ["ДЕД", Color("f0b84b")],
	"dam_dps_post": ["ДПС", Color("f0453b")],
	"kpp_lakhta": ["ЗСД-6А", Color("f0453b")],
	"kpp_strelna": ["ЗСД-6Б", Color("f0453b")],
	"kronstadt": [".122", Color("f0b84b")],
	"bronka": ["БРОНКА", Color("e8a66b")],
	"peterhof": ["ПЕТЕР", Color("f0b84b")],
	"arfa": ["АРФА", Color("f0b84b")],
	"chernaya_rechka": ["Ч. РЕЧКА", Color("f0b84b")],
	"pesochny": ["ПЕСОЧ.", Color("f0b84b")],
	"sertolovo": ["СЕРТ.", Color("f0b84b")],
	"zelenogorsk": ["ЗЕЛЕН", Color("62de8c")],
	"crystal_island": ["РИФ", Color("efe4c6")],
}

const SPEAKER_AVATARS := {
	"миха": "res://assets/avatars/avatar_mikha.png",
	"оборбот": "res://assets/avatars/avatar_oborbot.png",
	"дмитрий шарынин": "res://assets/avatars/avatar_sharynin.png",
	"максим карпыза": "res://assets/avatars/avatar_karpyza.png",
	"никита конкин": "res://assets/avatars/avatar_konkin.png",
	"прекрасная галина": "res://assets/avatars/avatar_galina.png",
	"американский дед": "res://assets/avatars/avatar_grandfather.png",
	"дед": "res://assets/avatars/avatar_grandfather.png",
	"боря": "res://assets/avatars/avatar_borya.png",
	"призрак": "res://assets/avatars/avatar_borya.png",
	"скаммер": "res://assets/avatars/avatar_scammer.png",
	"саня": "res://assets/avatars/avatar_sanya.png",
	"владимир": "res://assets/avatars/avatar_vladimir.png",
	"сергей": "res://assets/avatars/avatar_sergey.png",
	"алексей": "res://assets/avatars/avatar_alexey.png",
	"дпс": "res://assets/avatars/avatar_dps.png",
	"инспектор": "res://assets/avatars/avatar_dps.png",
	"мэрия": "res://assets/avatars/avatar_dps.png",
}

const OBORBOT_MOOD_AVATARS := {
	"online": "res://assets/avatars/avatar_oborbot.png",
	"happy": "res://assets/avatars/avatar_oborbot_happy.png",
	"overheat": "res://assets/avatars/avatar_oborbot_overheat.png",
	"glitch_q4": "res://assets/avatars/avatar_oborbot_q4.png",
}

var truck: TruckController = null
var economy: EconomyState = null
var oborbot: OborbotController = null
var world: WorldBuilder = null
var map_overlay: MapOverlay = null
var career: CareerManager = null
var story: StoryDirector = null
var weather: WeatherSystem = null
var rivals: RivalEvents = null
var traffic: TrafficManager = null
var drift_scorer: DriftScorer = null
var vr_visor_enabled: bool = true
var rf_jammed: bool = false
var gnss_glitch: float = 0.0
var gnss_outage: bool = false
var webcam: bool = false
var rose_postcards: Array[Dictionary] = []
var frost_level: float = 0.0
var wiper_timer: float = 0.0
var scam: ScamRadio = null
var journal: Journal = Journal.new()
var visor_boot_timer: float = 0.0
var sino_font: Font = null

var _medal_id: String = ""
var _medal_title: String = ""
var _medal_desc: String = ""
var _medal_ttl: float = 0.0
var _glass_rng := RandomNumberGenerator.new()

var _view: HudView = null
var _avatar_cache: Dictionary = {}
var _portraits := {}
var _downloads := 0
var _quote_speaker: String = ""
var _quote_text: String = ""
var _quote_ttl: float = 0.0
var _chat_messages: Array[Dictionary] = []
var interaction_hint := "":
	set(value):
		interaction_hint = phrase(value)
var touch_mode := false
var touch_bottom := 0.0
var _words := preload("res://scripts/touch_words.gd").new()
var _notice_title: String = ""
var _notice_text: String = ""
var _notice_ttl: float = 0.0
var _redraw_accum: float = 0.0
var token_gain := 0.0
var _gain_time := 0.0
var _pending := 0.0
var _anim_time: float = 0.0


class HudView:
	extends Control

	var hud: HudController = null
	var _hint_width := -1.0
	var _hint_points := 12
	var _hint_span := 0.0
	var body_font: Font = null
	var display_font: Font = null

	func _ready() -> void:
		body_font = ThemeDB.fallback_font
		display_font = hud.sino_font if (hud != null and hud.sino_font != null) else body_font

	func _draw() -> void:
		if hud == null or hud.truck == null or hud.economy == null:
			return
		if display_font == null:
			display_font = hud.sino_font if hud.sino_font != null else body_font
		_draw_windshield()
		if hud.vr_visor_enabled:
			var boot_prog := 1.0 - clampf(hud.visor_boot_timer / BOOT_DURATION, 0.0, 1.0)
			_draw_ar_world_markers(boot_prog)
			_draw_visor_optics(boot_prog)
			_draw_ar_compass(boot_prog)
			_draw_top_left()
			_draw_minimap()
			_draw_bottom_left_vr()
			_draw_notice()
			if hud.visor_boot_timer > 0.0:
				_draw_boot_sequence(boot_prog)
		else:
			_draw_visor_off_badge()
		if hud.webcam:
			_draw_webcam_slot()
		_draw_subtitle()
		_draw_chat_feed()
		_draw_journal_badge()
		if not hud.touch_mode:
			_draw_controls_hint()
		_draw_interaction()
		if hud._medal_ttl > 0.0:
			_banner(medal_rect(), "★ МЕДАЛЬ СОЮЗА · " + hud._medal_title, "— " + hud._medal_desc, GOLD, Color("381410"), UiArt.medal_texture(hud._medal_id))
		if hud.vr_visor_enabled and hud.scam != null and hud.scam.duel != null:
			var scam_panel := ScamPanel.new(self, hud.scam.duel)
			if hud.scammer_is_quiet():
				scam_panel.draw_quiet()
			else:
				scam_panel.draw()

	func _draw_glass_mist(rect: Rect2, fade_dir: int = 0, alpha: float = 1.0) -> void:
		# Hardware GPU vertex-color gradient mist: silky-smooth zero-seam fade, zero border frame!
		# fade_dir: 0 = soft center-weighted band, 1 = left-to-right fade, -1 = right-to-left fade.
		var x0 := rect.position.x
		var y0 := rect.position.y
		var x1 := rect.end.x
		var y1 := rect.end.y
		var mid_x := (x0 + x1) * 0.5
		var c_solid := Color(0.030, 0.042, 0.028, 0.44 * alpha)
		var c_zero := Color(0.030, 0.042, 0.028, 0.0)
		if fade_dir == 0:
			draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(mid_x, y0), Vector2(mid_x, y1), Vector2(x0, y1)]), PackedColorArray([c_zero, c_solid, c_solid, c_zero]))
			draw_polygon(PackedVector2Array([Vector2(mid_x, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(mid_x, y1)]), PackedColorArray([c_solid, c_zero, c_zero, c_solid]))
		elif fade_dir > 0:
			draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([c_solid, c_zero, c_zero, c_solid]))
		else:
			draw_polygon(PackedVector2Array([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]), PackedColorArray([c_zero, c_solid, c_solid, c_zero]))

	func _draw_red_chop(pos: Vector2, hanzi: String, w: float = 32.0, h: float = 18.0, alpha: float = 1.0) -> void:
		# Clean borderless Chinese export chop stamp (印章) embedded directly on optical glass.
		var r := Rect2(pos, Vector2(w, h))
		draw_rect(r, Color(CRIMSON, 0.90 * alpha))
		_text_centered(Vector2(r.get_center().x, r.position.y + h - 4.0), hanzi, Color(CREAM, alpha), 12, display_font)

	func banner_rect(y: float) -> Rect2:
		var width := minf(760.0, size.x - 40.0)
		return Rect2((size.x - width) * 0.5, y, width, 66.0)

	func medal_rect() -> Rect2:
		return banner_rect(92.0)

	func scammer_rect() -> Rect2:
		var width := minf(640.0, centre_width())
		return Rect2((size.x - width) * 0.5, size.y - 285.0, width, 100.0)

	func scammer_corner_rect() -> Rect2:
		var width := minf(340.0, size.x - 40.0)
		return Rect2(size.x - width - 18.0, 302.0, width, 50.0)

	func chat_width() -> float:
		return minf(402.0, size.x * 0.32)

	func centre_width() -> float:
		return size.x - (chat_width() + 26.0) * 2.0

	func chat_row(message: Dictionary) -> float:
		var spare := RADIO.get_multiline_string_size(String(message.text), HORIZONTAL_ALIGNMENT_LEFT, chat_width() - 68.0, 13, 4).y - RADIO.get_height(13) * 2.0
		return 54.0 + (maxf(0.0, spare) if hud.touch_mode else 0.0)

	func chat_rect() -> Rect2:
		var height := 24.0
		for message in hud._chat_messages:
			height += chat_row(message) + 6.0
		var bottom := Touch.LIFT + Touch.ROW + hud.touch_bottom if hud.touch_mode else 36.0
		return Rect2(size.x - chat_width() - 18.0, size.y - bottom - height, chat_width(), height)

	func webcam_rect() -> Rect2:
		return WebcamSlot.new().frame(size, telemetry_rect(telemetry_lines()), speedometer_rect().grow_side(SIDE_TOP, Touch.ROW if hud.touch_mode else 0.0), scammer_rect())

	func _draw_webcam_slot() -> void:
		var slot := webcam_rect()
		for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.DOWN, Vector2.ONE]:
			var at := slot.position + slot.size * corner
			var inward := Vector2.ONE - corner * 2.0
			draw_line(at, at + Vector2(inward.x * 18.0, 0.0), Color(CREAM, 0.7), 1.5)
			draw_line(at, at + Vector2(0.0, inward.y * 18.0), Color(CREAM, 0.7), 1.5)
		_text(slot.position + Vector2(8.0, 18.0), "ВЕБКА", Color(CREAM, 0.7), 12, display_font)

	func _banner(box: Rect2, title: String, detail: String, accent: Color, _fill: Color, icon: Texture2D = null) -> void:
		_draw_glass_mist(box, 0, 1.35)
		draw_line(Vector2(box.position.x + 40.0, box.position.y), Vector2(box.end.x - 40.0, box.position.y), Color(CRIMSON, 0.92), 2.2)
		draw_line(Vector2(box.position.x + 80.0, box.end.y), Vector2(box.end.x - 80.0, box.end.y), Color(accent, 0.45), 1.0)
		var pad_l := 14.0
		if icon != null:
			var icon_rect := Rect2(box.position.x + 22.0, box.position.y + 6.0, 54.0, 54.0)
			draw_texture_rect(icon, icon_rect, false)
			pad_l = 86.0
		draw_multiline_string(display_font, box.position + Vector2(pad_l, 24), title, HORIZONTAL_ALIGNMENT_CENTER, box.size.x - pad_l - 14.0, 17, 2, accent)
		_text_centered(Vector2(box.position.x + pad_l + (box.size.x - pad_l - 14.0) * 0.5, box.position.y + 56), detail, CREAM, 14, body_font)

	func _draw_visor_off_badge() -> void:
		var box := Rect2(14.0, 14.0, 270.0, 28.0)
		_draw_glass_mist(box, 1, 0.85)
		draw_line(Vector2(18.0, 18.0), Vector2(18.0, 38.0), Color(CRIMSON, 0.85), 2.5)
		_text(Vector2(28.0, 33.0), "★ ВИЗОР СНЯТ" if hud.touch_mode else "★ ВИЗОР СНЯТ  ·  [X] НАДЕТЬ", CREAM, 14, display_font)

	func _draw_windshield() -> void:
		if hud.frost_level > 0.05:
			for i in 24:
				var depth := size.y * 0.005
				var ice := Color(0.84, 0.92, 0.96, hud.frost_level * 0.65 * pow(1.0 - i / 24.0, 2))
				draw_rect(Rect2(Vector2.ZERO, size).grow(-depth * i), ice, false, depth + 0.5)
		for card in hud.rose_postcards:
			draw_set_transform(size * Vector2(card.x, card.y), card.rot)
			_draw_postcard(card)
			draw_set_transform(Vector2.ZERO)
		if hud.wiper_timer > 0.0:
			var sweep := sin(PI * hud.wiper_timer / WIPER_DURATION)
			var direction := Vector2.RIGHT.rotated(-0.1 - 2.05 * sweep)
			var reach := minf(size.x * 0.44, size.y * 0.81)
			for x in [0.20, 0.55]:
				var pivot := Vector2(size.x * x, size.y)
				var joint := pivot + direction * reach * 0.64
				draw_line(pivot, joint, Color("252a31"), 8.0, true)
				draw_line(joint - direction * reach * 0.36, pivot + direction * reach, Color("101317"), 13.0, true)
				draw_circle(joint, 5.0, Color("545965"))

	func _draw_postcard(card: Dictionary) -> void:
		var tex := UiArt.postcard_texture(int(card.get("variant", 0)))
		if tex != null:
			var rect := Rect2(-120.0, -61.5, 240.0, 123.0)
			draw_rect(Rect2(rect.position + Vector2(0.0, 1.0), rect.size + Vector2(6.0, 6.0)), Color(0.0, 0.0, 0.0, 0.34))
			draw_texture_rect(tex, rect, false, Color(0.96, 0.95, 0.92, 0.97))
			return
		var paper := Rect2(-111, -54, 222, 108)
		var ink := Color("9b2448")
		draw_rect(paper.grow(3), Color(0, 0, 0, 0.25))
		draw_rect(paper, Color("fff0d4"))
		draw_rect(paper.grow(-5), ink, false, 2)
		draw_rect(paper.grow(-9), Color("dc8290"), false, 1)
		var bud := Vector2(0, -25)
		for side in [-1, 1]:
			draw_line(bud, bud + Vector2(22 * side, 6), Color("51855a"), 7, true)
		for i in 6:
			draw_circle(bud + Vector2.RIGHT.rotated(i * TAU / 6) * 7, 7, Color("f16891"))
		draw_circle(bud, 8, ink)
		draw_arc(bud, 5, 0, 4.8, 16, Color("ffacc2"), 2, true)
		_text_centered(Vector2(0, 12), "С 8 МАРТА!", ink, 20, body_font)
		_text_centered(Vector2(0, 33), "ПРИВЕТ ИЗ ФИЛИАЛА АДА", ink, 13, body_font)

	func _draw_visor_optics(alpha_mult: float) -> void:
		var w := size.x
		var h := size.y
		# Frameless optical waveguide: NO heavy helmet border wedges — only whisper-light curved lateral focus arcs!
		var l_center := Vector2(w * 0.5 + w * 0.14, h * 0.5)
		var r_center := Vector2(w * 0.5 - w * 0.14, h * 0.5)
		var arc_r := w * 0.595
		draw_arc(l_center, arc_r, deg_to_rad(168.0), deg_to_rad(192.0), 24, Color(PHOSPHOR, 0.18 * alpha_mult), 1.3, true)
		draw_arc(r_center, arc_r, deg_to_rad(-12.0), deg_to_rad(12.0), 24, Color(PHOSPHOR, 0.18 * alpha_mult), 1.3, true)
		for k in range(-2, 3):
			var ang_off := deg_to_rad(float(k) * 4.5)
			var tlen := 10.0 if k == 0 else 5.0
			var tcol := Color(CRIMSON if k == 0 else BRASS, (0.65 if k == 0 else 0.34) * alpha_mult)
			var lp0 := l_center + Vector2(cos(PI + ang_off), sin(PI + ang_off)) * arc_r
			var lp1 := l_center + Vector2(cos(PI + ang_off), sin(PI + ang_off)) * (arc_r - tlen)
			draw_line(lp0, lp1, tcol, 1.6 if k == 0 else 1.1)
			var rp0 := r_center + Vector2(cos(ang_off), sin(ang_off)) * arc_r
			var rp1 := r_center + Vector2(cos(ang_off), sin(ang_off)) * (arc_r - tlen)
			draw_line(rp0, rp1, tcol, 1.6 if k == 0 else 1.1)

		if hud.rf_jammed:
			for i in 12:
				var gy := hud._glass_rng.randf_range(40.0, h - 60.0)
				var gx := hud._glass_rng.randf_range(0.0, w * 0.7)
				var gw := hud._glass_rng.randf_range(80.0, 260.0)
				draw_line(Vector2(gx, gy), Vector2(gx + gw, gy), Color(PHOSPHOR, 0.26), 2.0)
				draw_line(Vector2(gx + 5.0, gy + 2.0), Vector2(gx + gw + 5.0, gy + 2.0), Color(CRIMSON, 0.22), 1.5)

	func _draw_boot_sequence(prog: float) -> void:
		var h := size.y
		var w := size.x
		var curtain := (1.0 - smoothstep(0.0, 0.72, prog)) * (h * 0.48)
		if curtain > 1.0:
			draw_rect(Rect2(0.0, 0.0, w, curtain), Color(0.035, 0.045, 0.03, 0.94))
			draw_rect(Rect2(0.0, h - curtain, w, curtain), Color(0.035, 0.045, 0.03, 0.94))
			draw_line(Vector2(0.0, curtain), Vector2(w, curtain), CRIMSON, 2.5)
			draw_line(Vector2(0.0, h - curtain), Vector2(w, h - curtain), CRIMSON, 2.5)
		var scan_y := lerpf(0.0, h, prog)
		draw_line(Vector2(0.0, scan_y), Vector2(w, scan_y), Color(PHOSPHOR, 0.65 * (1.0 - prog)), 2.5)
		var box := Rect2(w * 0.5 - 330.0, h * 0.43, 660.0, 62.0)
		var alpha := clampf((1.0 - prog) * 2.2, 0.0, 1.0)
		_draw_glass_mist(box, 0, alpha * 1.4)
		draw_line(Vector2(box.position.x + 60.0, box.position.y), Vector2(box.end.x - 60.0, box.position.y), Color(CRIMSON, 0.92 * alpha), 2.2)
		_text_centered(Vector2(w * 0.5, box.position.y + 22.0), "★ ОРБИТА-ВР «БУРАН-33» // 光学 固件 v4.2", Color(CREAM, alpha), 16, display_font)
		_text_centered(Vector2(w * 0.5, box.position.y + 48.0), "ВОЛНОВОД ВЛИ АКТИВЕН · ИЛС КАЛИБРОВКА · ОБОРБОТ СИНХР... ГОТОВ", Color(PHOSPHOR, alpha), 13, display_font)

	func _draw_ar_compass(alpha_mult: float) -> void:
		var comp_w := minf(490.0, size.x * 0.34)
		var rect := Rect2((size.x - comp_w) * 0.5, 14.0, comp_w, 34.0)
		_draw_glass_mist(rect, 0, alpha_mult * 0.9)
		# Single sleek floating optical horizon tape line (zero surrounding rectangle!)
		draw_line(Vector2(rect.position.x + 44.0, rect.position.y + 6.0), Vector2(rect.end.x - 48.0, rect.position.y + 6.0), Color(BRASS, 0.48 * alpha_mult), 1.0)
		_draw_red_chop(rect.position + Vector2(6.0, 8.0), "导航", 32.0, 18.0, alpha_mult)
		var cx := rect.get_center().x + 4.0
		var fwd := -hud.truck.global_transform.basis.z
		var heading_deg := fposmod(rad_to_deg(atan2(fwd.x, -fwd.z)), 360.0)
		var px_per_deg := (comp_w - 104.0) / 130.0
		var cardinals := {0: "С", 45: "СВ", 90: "В", 135: "ЮВ", 180: "Ю", 225: "ЮЗ", 270: "З", 315: "СЗ"}
		for deg_i in range(0, 360, 15):
			var delta := wrapf(float(deg_i) - heading_deg, -180.0, 180.0)
			if absf(delta) > 60.0:
				continue
			var x := cx + delta * px_per_deg
			var edge_fade := clampf(1.0 - absf(delta) / 60.0, 0.16, 1.0) * alpha_mult
			if cardinals.has(deg_i):
				draw_line(Vector2(x, rect.position.y + 2.0), Vector2(x, rect.position.y + 10.0), Color(CRIMSON if deg_i == 0 else PHOSPHOR, 0.92 * edge_fade), 1.8)
				_text_centered(Vector2(x, rect.position.y + 25.0), String(cardinals[deg_i]), Color(CRIMSON_GLOW if deg_i == 0 else CREAM, edge_fade), 14, display_font)
			else:
				draw_line(Vector2(x, rect.position.y + 4.0), Vector2(x, rect.position.y + 10.0), Color(BRASS, 0.42 * edge_fade), 1.1)

		var p_pos := hud.truck.global_position
		if hud.map_overlay != null:
			if hud.map_overlay.has_target:
				_draw_compass_pin(rect, cx, heading_deg, px_per_deg, p_pos, hud.map_overlay.target_pos, PHOSPHOR)
			if hud.map_overlay.has_waypoint:
				_draw_compass_pin(rect, cx, heading_deg, px_per_deg, p_pos, hud.map_overlay.waypoint_pos, AMBER)
		if hud.rivals != null:
			var sos := hud.rivals.get_active_sos_info()
			if not sos.is_empty():
				_draw_compass_pin(rect, cx, heading_deg, px_per_deg, p_pos, sos.pos as Vector3, DANGER)

		draw_colored_polygon(PackedVector2Array([Vector2(cx, rect.end.y - 2.0), Vector2(cx - 5.0, rect.end.y + 6.0), Vector2(cx + 5.0, rect.end.y + 6.0)]), CRIMSON_GLOW)
		_text(Vector2(rect.end.x - 42.0, rect.position.y + 22.0), "%03d°" % (int(round(heading_deg)) % 360), Color(AMBER, 0.96 * alpha_mult), 12, display_font)

	func _draw_compass_pin(rect: Rect2, cx: float, heading_deg: float, px_per_deg: float, origin: Vector3, target: Vector3, col: Color) -> void:
		var rel := Vector2(target.x - origin.x, target.z - origin.z)
		if rel.length_squared() < 16.0:
			return
		var bearing := fposmod(rad_to_deg(atan2(rel.x, -rel.y)), 360.0)
		var delta := clampf(wrapf(bearing - heading_deg, -180.0, 180.0), -58.0, 58.0)
		var x := cx + delta * px_per_deg
		var y := rect.end.y - 6.0
		draw_colored_polygon(PackedVector2Array([Vector2(x, y - 5.5), Vector2(x + 4.5, y), Vector2(x, y + 4.5), Vector2(x - 4.5, y)]), col)

	func _draw_ar_world_markers(alpha_mult: float) -> void:
		var vp := get_viewport()
		if vp == null:
			return
		var cam := vp.get_camera_3d()
		if cam == null:
			return
		var p_pos := hud.truck.global_position
		if hud.map_overlay != null and hud.map_overlay.has_target:
			var tpos := hud.map_overlay.target_pos
			var dist := Vector2(tpos.x - p_pos.x, tpos.z - p_pos.z).length()
			if dist >= 16.0 and dist <= 4500.0:
				var title := hud.map_overlay.target_label if not hud.map_overlay.target_label.is_empty() else "ЦЕЛЬ"
				_draw_world_ar_beacon(cam, hud.world.above_ground(tpos, 5.5), "★ " + title, dist, PHOSPHOR, alpha_mult)
		if hud.map_overlay != null and hud.map_overlay.has_waypoint:
			var wpos := hud.map_overlay.waypoint_pos
			var wdist := Vector2(wpos.x - p_pos.x, wpos.z - p_pos.z).length()
			if wdist >= 18.0 and wdist <= 6000.0:
				_draw_world_ar_beacon(cam, hud.world.above_ground(wpos, 5.0), "导航 МЕТКА", wdist, AMBER, alpha_mult)
		if hud.rivals != null:
			var sos := hud.rivals.get_active_sos_info()
			if not sos.is_empty():
				var spos: Vector3 = sos.pos
				var sdist := Vector2(spos.x - p_pos.x, spos.z - p_pos.z).length()
				if sdist <= SOS_WORLD_RANGE_M:
					_draw_sos_world_marker(cam, hud.world.above_ground(spos, 3.2), sdist, DANGER, alpha_mult)

	func sos_world_alpha(dist_m: float, alpha_mult: float = 1.0) -> float:
		if dist_m > SOS_WORLD_RANGE_M:
			return 0.0
		return alpha_mult * smoothstep(0.0, SOS_FADE_M, dist_m)

	func _draw_sos_world_marker(cam: Camera3D, world_pt: Vector3, dist_m: float, col: Color, alpha_mult: float) -> void:
		if cam.is_position_behind(world_pt):
			return
		var alpha := sos_world_alpha(dist_m, alpha_mult)
		if alpha <= 0.01:
			return
		var sp := cam.unproject_position(world_pt)
		if hud.webcam and webcam_rect().has_point(sp):
			return
		if sp.x < 64.0 or sp.x > size.x - 64.0 or sp.y < 76.0 or sp.y > size.y - 120.0:
			return
		var c := Color(col, 0.9 * alpha)
		draw_colored_polygon(PackedVector2Array([sp + Vector2(0, -4), sp + Vector2(4, 0), sp + Vector2(0, 4), sp + Vector2(-4, 0)]), c)
		var d_txt := ("%.1f КМ" % (dist_m / 1000.0)) if dist_m >= 1000.0 else ("%d М" % int(round(dist_m)))
		_text(sp + Vector2(8.0, 4.0), d_txt, Color(CREAM, alpha), 11, display_font)

	func _draw_world_ar_beacon(cam: Camera3D, world_pt: Vector3, label: String, dist_m: float, col: Color, alpha_mult: float) -> void:
		if cam.is_position_behind(world_pt):
			return
		var sp := cam.unproject_position(world_pt)
		if hud.webcam and webcam_rect().has_point(sp):
			return
		if sp.x < 64.0 or sp.x > size.x - 64.0 or sp.y < 76.0 or sp.y > size.y - 120.0:
			return
		var pulse := 0.78 + 0.22 * sin(hud._anim_time * 4.2)
		var c := Color(col, 0.94 * alpha_mult * pulse)
		# Holographic vertical laser beacon beam + rotating optical ring + leader callout
		draw_line(sp + Vector2(0, -48.0), sp + Vector2(0, 12.0), Color(col, 0.28 * alpha_mult), 1.5)
		var spin := hud._anim_time * 1.4
		for seg in 4:
			var a0 := spin + float(seg) * (PI * 0.5) + 0.22
			var a1 := spin + float(seg) * (PI * 0.5) + 1.12
			draw_arc(sp, 15.0, a0, a1, 8, c, 1.8, true)
		draw_circle(sp, 3.0, c)
		# Angled holographic leader line up-right to frameless floating underline callout
		var elbow := sp + Vector2(18.0, -24.0)
		draw_line(sp + Vector2(10.0, -10.0), elbow, c, 1.4, true)
		var d_txt := ("%.1f КМ" % (dist_m / 1000.0)) if dist_m >= 1000.0 else ("%d М" % int(round(dist_m)))
		var tag := "%s · %s" % [label, d_txt]
		var tw := display_font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13).x + 12.0
		var tx := elbow.x
		if tx + tw > size.x - 24.0:
			tx = sp.x - 18.0 - tw
		_draw_glass_mist(Rect2(tx - 2.0, elbow.y - 15.0, tw + 4.0, 18.0), 1, alpha_mult * 0.78)
		draw_line(Vector2(tx, elbow.y + 3.0), Vector2(tx + tw, elbow.y + 3.0), Color(col, 0.85 * alpha_mult), 1.5, true)
		_text(Vector2(tx + 4.0, elbow.y - 1.0), tag, Color(col, alpha_mult), 13, display_font)

	func telemetry_lines() -> Array[Dictionary]:
		var lines: Array[Dictionary] = []
		var weather_str := hud.weather.state_name if hud.weather != null else "ЯСНЫЙ МОРОЗ · −9°C"
		lines.append({"txt": hud.truck.vehicle_name + " · " + hud.truck.drive_label, "col": CREAM, "sz": 20, "f": display_font})
		lines.append({"txt": hud.truck.surface_badge() + "  ·  " + weather_str, "col": PHOSPHOR, "sz": 13, "f": display_font})
		lines.append({"txt": _clock_text() + " · " + _tariff_text() + "  ·  " + _rubles_text(), "col": AMBER, "sz": 15, "f": display_font})
		if hud.career != null:
			lines.append({"txt": hud.career.zsd_pass_label(), "col": PHOSPHOR if hud.career.can_use_zsd() else AMBER, "sz": 12, "f": display_font})
		if hud.drift_scorer != null:
			if hud.drift_scorer.oborbot_online:
				var bonus_tag := " · +15%" if hud.drift_scorer.stream_mode_bonus else ""
				var score_tag := " · Хайп %d" % hud.drift_scorer.total_points if hud.drift_scorer.total_points > 0 else ""
				lines.append({"txt": "● ЭФИР %d ПЛОЩАДОК · %d ЗРИТ.%s%s" % [hud.drift_scorer.active_platforms, hud.drift_scorer.viewers, bonus_tag, score_tag], "col": PHOSPHOR, "sz": 12, "f": display_font})
			else:
				lines.append({"txt": "○ ЭФИР ОФФЛАЙН (ОБОРБОТ ВЫКЛ)", "col": DIM, "sz": 12, "f": display_font})
		if hud.oborbot != null and hud.oborbot.stream_mode:
			lines.append({"txt": "模式 · СТРИМ-РЕЖИМ (+15% ДОНАТ)", "col": PHOSPHOR, "sz": 13, "f": display_font})
		if hud.oborbot != null and hud.oborbot.quiet:
			lines.append({"txt": hud.phrase("○ ТИХИЙ РЕЖИМ [9]"), "col": DIM, "sz": 12, "f": display_font})
		if hud.scam != null and hud.scam.silence:
			lines.append({"txt": "○ РЕЖИМ ТИШИНЫ [СКАММЕРЫ]", "col": DIM, "sz": 12, "f": display_font})
		if hud.truck.trailer_coupled:
			lines.append({"txt": "车载 · ПОЛУПРИЦЕП СЦЕПЛЕН", "col": PHOSPHOR, "sz": 13, "f": display_font})
		if hud.truck.winch_active:
			lines.append({"txt": hud.phrase("ЛЕБЁДКА: %.1f М [V ТЯНУТЬ]" % hud.truck.winch_dist_m), "col": AMBER, "sz": 13, "f": display_font})
		if hud.story != null:
			var s_line := hud.story.hud_status_line(hud.truck.global_position, hud.world)
			if not s_line.is_empty():
				lines.append({"txt": s_line, "col": CREAM, "sz": 13, "f": body_font})
		if hud.career != null:
			if not hud.career.active_contract.is_empty():
				var c: Dictionary = hud.career.active_contract
				var target_id: String = hud.career.active_target_poi()
				var dest: Vector3 = hud.world.poi_position(target_id)
				var dist_m := int(Vector2(dest.x - hud.truck.global_position.x, dest.z - hud.truck.global_position.z).length())
				if hud.career.contract_stage == "PICKUP":
					lines.append({"txt": "ПОГРУЗКА: %s · %d м (< 15 км/ч)" % [String(c.title), dist_m], "col": AMBER, "sz": 13, "f": body_font})
				else:
					lines.append({"txt": "ДОСТАВКА: %s · %d м · Груз %d%%" % [String(c.title), dist_m, int(hud.career.cargo_integrity)], "col": PHOSPHOR, "sz": 13, "f": body_font})
			lines.append({"txt": "Сводка Мэрии: место %d/5 · Шины %d%%" % [hud.career.get_player_rank(), int(hud.career.tire_health_pct)], "col": Color("ccd2bc"), "sz": 12, "f": body_font})
		if hud.rivals != null:
			var sos := hud.rivals.get_active_sos_info()
			if not sos.is_empty():
				var sp: Vector3 = sos.pos
				var sd := int(Vector2(sp.x - hud.truck.global_position.x, sp.z - hud.truck.global_position.z).length())
				lines.append({"txt": hud.phrase("警报 SOS · %s (%d м) · жми E" % [String(sos.driver), sd]), "col": DANGER, "sz": 13, "f": display_font})
		if hud.weather != null and hud.weather.thin_ice_sink_depth > 0.15:
			lines.append({"txt": hud.phrase("警报 ПРОБОЙ ЛЬДА %.0f%% · G/V или H" % (hud.weather.thin_ice_sink_depth * 100.0)), "col": DANGER, "sz": 13, "f": display_font})
		if hud.economy != null and hud.economy.fuel_pct <= 5.0:
			var empty_label := "БАТАРЕЯ СЕЛА" if hud.truck.is_electric else "БАК ПУСТ"
			lines.append({"txt": hud.phrase("警报 %s · ЖМИ [H] ПОДВОЗ" % empty_label), "col": DANGER, "sz": 13, "f": display_font})
		return lines

	func telemetry_rect(lines: Array[Dictionary]) -> Rect2:
		var total_h := 40.0
		var max_w := 356.0
		for item in lines:
			var sz: int = item.sz
			var f: Font = item.f
			total_h += float(sz) + 6.5
			var lw := f.get_string_size(String(item.txt), HORIZONTAL_ALIGNMENT_LEFT, -1.0, sz).x + 28.0
			max_w = maxf(max_w, minf(lw, size.x * 0.36))
		return Rect2(14.0, 14.0, max_w + 14.0, total_h)

	func _draw_top_left() -> void:
		var lines := telemetry_lines()
		var header_h := 26.0
		var panel := telemetry_rect(lines)
		var max_w := panel.size.x - 14.0
		# Frameless floating top-left telemetry: soft left-to-right mist + single glowing crimson vertical rail!
		_draw_glass_mist(panel, 1, 1.05)
		draw_line(Vector2(18.0, panel.position.y + 3.0), Vector2(18.0, panel.end.y - 6.0), Color(CRIMSON, 0.90), 2.6)
		draw_line(Vector2(18.0, panel.position.y + header_h), Vector2(panel.position.x + max_w * 0.86, panel.position.y + header_h), Color(BRASS, 0.45), 1.0)
		var live_pulse := 0.55 + 0.45 * sin(hud._anim_time * 5.0)
		draw_circle(panel.position + Vector2(14.0, 13.0), 3.4, Color(PHOSPHOR, live_pulse))
		_text(Vector2(panel.position.x + 24.0, panel.position.y + 18.0), "★ ОРБИТА-ВР «БУРАН-33»" if hud.touch_mode else "★ ОРБИТА-ВР «БУРАН-33» [X]", CREAM, 13, display_font)
		_draw_red_chop(Vector2(panel.position.x + 236.0, panel.position.y + 4.0), "光学", 32.0, 18.0, 1.0)

		var y := panel.position.y + header_h + 22.0
		for item in lines:
			var sz: int = item.sz
			_text(Vector2(28.0, y), String(item.txt), item.col as Color, sz, item.f as Font)
			y += float(sz) + 6.5

	func speedometer_rect() -> Rect2:
		var height := _gauge_height()
		var bottom := Touch.LIFT + hud.touch_bottom if hud.touch_mode else 38.0
		return Rect2(14.0, size.y - bottom - height, 412.0, height)

	func gauge_rows() -> Dictionary:
		return _gauge_layout(speedometer_rect())

	func _gauge_font() -> Font:
		if display_font != null:
			return display_font
		return hud.sino_font if (hud != null and hud.sino_font != null) else ThemeDB.fallback_font

	func _gauge_text_height(font: Font, points: int) -> float:
		return ceilf(font.get_ascent(points) + font.get_descent(points)) + 4.0

	func _gauge_text_width(font: Font, text: String, points: int) -> float:
		return ceilf(font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x) + 2.0

	func _gauge_bar_height(font: Font, bar: float) -> float:
		return maxf(bar, _gauge_text_height(font, 12))

	func _gauge_height() -> float:
		var font := _gauge_font()
		var rows := maxf(_gauge_text_height(font, 17), 24.0) + _gauge_text_height(font, 15) + _gauge_text_height(font, 14) + 5.0 + _gauge_bar_height(font, 8.0) + _gauge_bar_height(font, 10.0) + _gauge_bar_height(font, 9.0)
		return 24.0 + rows + 20.0 + 4.0

	func _gauge_fit_size(font: Font, text: String, points: int, max_width: float) -> int:
		var size := points
		while size > 8 and _gauge_text_width(font, text, size) > max_width:
			size -= 1
		return size

	func _drift_row() -> Dictionary:
		var scorer := hud.drift_scorer if hud != null else null
		var live := int(round(scorer.live_points)) if scorer != null else 0
		if hud != null and hud.truck != null and (hud.truck.is_drifting or live >= 20):
			var angle := int(round(absf(hud.truck.drift_angle_deg)))
			var title := scorer.live_mode_label if (scorer != null and not scorer.live_mode_label.is_empty()) else ("ДРИФТ %d°" % angle)
			var combo := " +%d (×%.1f)" % [live, scorer.combo_mult] if (scorer != null and live > 0) else ""
			var color := CRIMSON_GLOW if (angle >= 28 or (scorer != null and scorer.combo_mult >= 2.0)) else AMBER
			var chain := scorer != null and scorer.chain_ttl > 0.0 and live > 0
			var ratio := clampf(scorer.chain_ttl / DriftScorer.CHAIN_GRACE_S, 0.0, 1.0) if scorer != null else 0.0
			return {"text": title + combo, "color": color, "size": 14, "chain": chain, "ratio": ratio, "drift": true}
		if scorer != null and scorer.last_event_ttl > 0.0:
			return {"text": scorer.last_event_text, "color": PHOSPHOR if scorer.last_event_positive else DANGER, "size": 12, "chain": false, "ratio": 0.0, "drift": false}
		return {"text": "", "color": AMBER, "size": 14, "chain": false, "ratio": 0.0, "drift": false}

	func _turbo_label() -> String:
		return "ТУРБО %d%%" % roundi(clampf(hud.truck.turbo_heat_pct, 0.0, 100.0))

	func _tokens_label() -> String:
		return ("ТОК %.1f%%" % hud.economy.tokens_pct).replace(".", ",")

	func _draw_tokens(row: Rect2) -> void:
		var pos := Vector2(row.position.x, row.get_center().y)
		var tip := hud.token_level() * 1.48
		var alpha := smoothstep(0.0, 0.55, hud._gain_time)
		var start := maxf(0.0, (hud.economy.tokens_pct - hud.token_gain) * 1.48)
		for index in 16:
			var x := index * 9.35
			var cell := Rect2(pos.x + x, pos.y - 3.5, 7.6, 7)
			draw_rect(cell, Color(PHOSPHOR, 0.16))
			cell.size.x = clampf(tip - x, 0.0, 7.6)
			if cell.size.x > 0.0:
				draw_rect(cell, PHOSPHOR)
		var label := pos + Vector2(156, 4)
		_text(label, _tokens_label(), PHOSPHOR, 12, display_font)
		if hud.token_gain > 0.0:
			var pulse := smoothstep(2.15, 3.0, hud._gain_time)
			var point := pos + Vector2(tip * (1.0 - pulse), 0)
			draw_rect(Rect2(pos.x + start, pos.y - 3.5, maxf(0.0, tip - start), 7), Color(GOLD, alpha))
			draw_circle(point, 8.0, Color(GOLD, 0.22 * alpha))
			draw_line(point - Vector2(0, 5), point + Vector2(0, 5), Color(CREAM, alpha), 2.0)
			_text(label + Vector2(73, pulse * 4), hud.economy.bonus(hud.token_gain), Color(GOLD, alpha), 13, RADIO)
		elif hud.oborbot != null:
			_text(label + Vector2(73, 0), hud.oborbot.status_text(), PHOSPHOR, 11, display_font)

	func _gauge_bar_row(font: Font, x: float, y: float, bar_width: float, bar_height: float, label: String) -> Rect2:
		return Rect2(x, y, bar_width + 8.0 + _gauge_text_width(font, label, 12), _gauge_bar_height(font, bar_height))

	func _gauge_layout(panel: Rect2) -> Dictionary:
		var font := _gauge_font()
		var rows := {}
		var x := panel.position.x + 115.0
		var y := panel.position.y + 24.0
		var gear_h := maxf(_gauge_text_height(font, 17), 24.0)
		var gear_text := "КПП · " + hud.truck.gear_label()
		rows["gear"] = Rect2(x, y, maxf(_gauge_text_width(font, gear_text, 17), 84.0), gear_h)
		rows["oscilloscope"] = Rect2(panel.position.x + 218.0, y + (gear_h - 20.0) * 0.5, 146.0, 20.0)
		y += gear_h + 4.0
		var brake_h := _gauge_text_height(font, 15)
		rows["handbrake"] = Rect2(x, y, _gauge_text_width(font, hud.phrase("РУЧНИК · ПРОБЕЛ"), 15), brake_h)
		y += brake_h + 4.0
		var drift := _drift_row()
		var drift_h := _gauge_text_height(font, 14) + 5.0
		var drift_width := 250.0
		var drift_size := _gauge_fit_size(font, String(drift.text), int(drift.size), panel.end.x - 2.0 - x)
		if not String(drift.text).is_empty():
			drift_width = maxf(drift_width, _gauge_text_width(font, String(drift.text), drift_size))
		rows["drift"] = Rect2(x, y, drift_width, drift_h)
		y += drift_h + 4.0
		var turbo := _gauge_bar_row(font, x, y, 148.0, 8.0, _turbo_label())
		rows["turbo"] = turbo
		y += turbo.size.y + 4.0
		var fuel := _gauge_bar_row(font, x, y, 148.0, 10.0, _fuel_label())
		rows["fuel"] = fuel
		y += fuel.size.y + 4.0
		var tokens := _gauge_bar_row(font, x, y, 148.0, 9.0, _tokens_label())
		rows["tokens"] = tokens
		var center := Vector2(panel.position.x + 62.0, panel.end.y - 54.0)
		rows["arc"] = Rect2(center - Vector2(50.0, 50.0), Vector2(100.0, 100.0))
		return rows

	func _draw_bottom_left_vr() -> void:
		var panel := speedometer_rect()
		var rows := gauge_rows()
		var font := _gauge_font()
		_draw_glass_mist(panel, 1, 1.05)
		draw_line(Vector2(18.0, panel.position.y + 22.0), Vector2(panel.position.x + 365.0, panel.position.y + 22.0), Color(BRASS, 0.42), 1.0)
		draw_line(Vector2(18.0, panel.position.y + 4.0), Vector2(18.0, panel.position.y + 22.0), Color(CRIMSON, 0.90), 2.6)
		_text(Vector2(panel.position.x + 12.0, panel.position.y + 16.0), "ИЛС-ВЛИ · 固件 v4.2 · КРЕН %+.1f°" % hud.truck.body_roll_deg, AMBER, 11, font)
		_draw_red_chop(Vector2(panel.position.x + 278.0, panel.position.y + 2.0), "速度", 32.0, 17.0, 1.0)
		var arc := rows["arc"] as Rect2
		var arc_center := arc.get_center()
		var outer_r := 46.0
		var inner_r := 36.0
		var start_a := deg_to_rad(138.0)
		var end_a := deg_to_rad(402.0)
		var speed_frac := clampf(hud.truck.speed_kmh / 130.0, 0.0, 1.0)
		var throttle_frac := clampf(hud.truck.throttle_load, 0.0, 1.0)
		draw_circle(arc_center, outer_r + 2.0, Color(0.025, 0.038, 0.024, 0.48))
		var segs := 18
		for si in segs:
			var f0 := float(si) / float(segs)
			var f1 := (float(si) + 0.72) / float(segs)
			var a0 := lerpf(start_a, end_a, f0)
			var a1 := lerpf(start_a, end_a, f1)
			var is_red := si >= 12
			var lit := speed_frac >= f0 + 0.015
			var scol := (CRIMSON_GLOW if is_red else PHOSPHOR) if lit else Color(CRIMSON if is_red else OLIVE_LINE, 0.34)
			draw_arc(arc_center, outer_r - 2.0, a0, a1, 4, scol, 5.5, true)
		draw_arc(arc_center, inner_r, start_a, end_a, 24, Color(AMBER, 0.16), 2.5, true)
		if throttle_frac > 0.02:
			draw_arc(arc_center, inner_r, start_a, lerpf(start_a, end_a, throttle_frac), 20, AMBER, 3.0, true)
		var needle_a := lerpf(start_a, end_a, speed_frac)
		var np0 := arc_center + Vector2(cos(needle_a), sin(needle_a)) * (inner_r - 4.0)
		var np1 := arc_center + Vector2(cos(needle_a), sin(needle_a)) * (outer_r + 2.0)
		draw_line(np0, np1, CRIMSON_GLOW, 2.2, true)
		_text_centered(arc_center + Vector2(0.0, 7.0), "%d" % int(hud.truck.speed_kmh), PHOSPHOR if hud.truck.speed_kmh < 90.0 else CRIMSON_GLOW, 28, DIGITS)
		_text_centered(arc_center + Vector2(0.0, 22.0), "КМ/Ч", CREAM, 10, font)
		var gear := rows["gear"] as Rect2
		_text(Vector2(gear.position.x, gear.position.y + 2.0 + font.get_ascent(17)), "КПП · " + hud.truck.gear_label(), AMBER, 17, font)
		draw_line(Vector2(gear.position.x, gear.end.y - 2.0), Vector2(gear.position.x + 82.0, gear.end.y - 2.0), Color(AMBER, 0.55), 1.4)
		if hud.truck.is_handbraking:
			var brake := rows["handbrake"] as Rect2
			_text(Vector2(brake.position.x, brake.position.y + 2.0 + font.get_ascent(15)), hud.phrase("РУЧНИК · ПРОБЕЛ"), CRIMSON_GLOW, 15, font)
		var osc := rows["oscilloscope"] as Rect2
		draw_line(Vector2(osc.position.x, osc.get_center().y), Vector2(osc.end.x, osc.get_center().y), Color(PHOSPHOR, 0.16), 1.0)
		var ob_on := hud.oborbot != null and hud.oborbot.is_powered
		var wave_pts := PackedVector2Array()
		var amp := (7.5 if (hud._quote_ttl > 0.0 or hud.truck.is_drifting) else 4.2) if ob_on else 0.0
		for wi in 28:
			var wt := float(wi) / 27.0
			var wx := lerpf(osc.position.x + 2.0, osc.end.x - 2.0, wt)
			var wy := osc.get_center().y + sin(wt * TAU * 3.0 + hud._anim_time * 9.0) * amp * sin(wt * PI)
			wave_pts.append(Vector2(wx, wy))
		draw_polyline(wave_pts, PHOSPHOR if ob_on else CRIMSON, 1.8, true)
		if hud.truck.has_dflash_turbo:
			var turbo := rows["turbo"] as Rect2
			var heat := hud.truck.turbo_heat_pct / 100.0
			_bar(Vector2(turbo.position.x, turbo.position.y + (turbo.size.y - 8.0) * 0.5), Vector2(148.0, 8.0), heat, _turbo_label(), AMBER if heat < 0.75 else CRIMSON_GLOW)
		var drift := _drift_row()
		if not String(drift.text).is_empty():
			var rect := rows["drift"] as Rect2
			var size := _gauge_fit_size(font, String(drift.text), int(drift.size), panel.end.x - 2.0 - rect.position.x)
			_text(Vector2(rect.position.x, rect.position.y + 2.0 + font.get_ascent(size)), String(drift.text), drift.color as Color, size, font)
			if bool(drift.chain):
				draw_rect(Rect2(rect.position.x, rect.end.y - 3.0, 250.0 * float(drift.ratio), 3.0), drift.color as Color)
		var fuel := rows["fuel"] as Rect2
		_bar(Vector2(fuel.position.x, fuel.position.y + (fuel.size.y - 10.0) * 0.5), Vector2(148.0, 10.0), hud.economy.fuel_pct / 100.0, _fuel_label(), AMBER)
		var tokens := rows["tokens"] as Rect2
		_draw_tokens(tokens)

	func minimap_rect() -> Rect2:
		return Rect2(size.x - 232.0, 38.0, 214.0, 214.0)

	func _draw_minimap() -> void:
		# Frameless Soviet holographic radar projection with rotating VFD phosphor sweep (zero rectangular frame!)
		var map_size := 214.0
		var rect := minimap_rect()
		var center := rect.get_center()
		var hdr := Rect2(rect.position.x, rect.position.y - 24.0, map_size, 22.0)
		_draw_glass_mist(hdr, -1, 0.9)
		draw_line(Vector2(hdr.position.x, hdr.end.y), Vector2(hdr.end.x, hdr.end.y), Color(CRIMSON, 0.85), 1.6)
		_draw_red_chop(hdr.position + Vector2(2.0, 2.0), "导航", 30.0, 17.0, 1.0)
		_text(Vector2(hdr.position.x + 38.0, hdr.position.y + 15.0), "ЛОКАТОР-33 С↑", CREAM, 12, display_font)
		if not hud.touch_mode:
			_text(Vector2(hdr.end.x - 42.0, hdr.position.y + 15.0), "[TAB]", GOLD, 11, display_font)

		draw_rect(rect, Color(0.03, 0.045, 0.03, 0.62))
		if hud.rf_jammed:
			_draw_interference(rect)
			return
		if hud.gnss_outage:
			_draw_interference(rect, "警报 НЕТ СИГНАЛА ГЛОНАСС", "СИГНАЛ ВЕРНЁТСЯ САМ")
			return
		if hud.oborbot != null and not hud.oborbot.is_powered:
			_draw_radar_noise(center, map_size * 0.44)
			_text_centered(Vector2(center.x, rect.end.y + 16.0), "ОБОРБОТ ОТКЛЮЧЁН", AMBER, 13, display_font)
			return
		var tex: ImageTexture = hud.map_overlay.get_baked_texture() if hud.map_overlay != null else null
		var player_pos := hud.truck.global_position
		var x_min := hud.world.terrain_x_min
		var z_min := hud.world.terrain_z_min
		var x_span := maxf(1.0, hud.world.terrain_x_max - x_min)
		var z_span := maxf(1.0, hud.world.terrain_z_max - z_min)
		if tex != null:
			var tw := float(tex.get_width())
			var th := float(tex.get_height())
			var px_c := (player_pos.x - x_min) / x_span * tw
			var py_c := (player_pos.z - z_min) / z_span * th
			var half_u := (MINIMAP_HALF_SPAN_M / x_span) * tw
			var half_v := (MINIMAP_HALF_SPAN_M / z_span) * th
			var src := Rect2(px_c - half_u, py_c - half_v, half_u * 2.0, half_v * 2.0)
			var clamped_src := src.intersection(Rect2(0.0, 0.0, tw, th))
			if clamped_src.size.x > 1.0 and clamped_src.size.y > 1.0:
				var sx0 := (clamped_src.position.x - src.position.x) / src.size.x
				var sy0 := (clamped_src.position.y - src.position.y) / src.size.y
				var sx1 := (clamped_src.end.x - src.position.x) / src.size.x
				var sy1 := (clamped_src.end.y - src.position.y) / src.size.y
				var dst := Rect2(
					rect.position.x + sx0 * rect.size.x,
					rect.position.y + sy0 * rect.size.y,
					(sx1 - sx0) * rect.size.x,
					(sy1 - sy0) * rect.size.y
				)
				draw_texture_rect_region(tex, dst, clamped_src)

		# Live rotating Soviet VFD phosphor radar sweep wedge + range rings!
		var sweep_a := fposmod(hud._anim_time * 1.15, TAU)
		var sweep_r := map_size * 0.46
		var wedge := PackedVector2Array([center])
		for wi in 8:
			var wa := sweep_a - float(wi) * 0.075
			wedge.append(center + Vector2(cos(wa), sin(wa)) * sweep_r)
		draw_colored_polygon(wedge, Color(PHOSPHOR, 0.09))
		draw_line(center, center + Vector2(cos(sweep_a), sin(sweep_a)) * sweep_r, Color(PHOSPHOR, 0.52), 1.4, true)
		draw_arc(center, map_size * 0.24, 0.0, TAU, 32, Color(PHOSPHOR, 0.22), 1.0, true)
		draw_arc(center, map_size * 0.45, 0.0, TAU, 40, Color(PHOSPHOR, 0.24), 1.1, true)
		draw_line(Vector2(center.x, rect.position.y), Vector2(center.x, rect.end.y), Color(PHOSPHOR, 0.16), 1.0)
		draw_line(Vector2(rect.position.x, center.y), Vector2(rect.end.x, center.y), Color(PHOSPHOR, 0.16), 1.0)

		var px_per_m := (map_size * 0.5) / MINIMAP_HALF_SPAN_M
		var overlay := hud.map_overlay
		var origin := center - Vector2(player_pos.x, player_pos.z) * px_per_m
		if hud.gnss_glitch > 0.0:
			origin += Vector2(hud._glass_rng.randf_range(-1.0, 1.0), hud._glass_rng.randf_range(-1.0, 1.0)) * 8.0 * hud.gnss_glitch
		if overlay != null:
			overlay.draw_routes(self, rect, origin, Vector2.ONE * px_per_m, true)
		if hud.traffic != null:
			for tp: Vector3 in hud.traffic.get_vehicle_positions():
				var p := center + Vector2(tp.x - player_pos.x, tp.z - player_pos.z) * px_per_m
				if rect.has_point(p):
					draw_circle(p, 2.2, Color(1.0, 0.88, 0.44, 0.9))
		if hud.rivals != null:
			for m: Dictionary in hud.rivals.get_rival_markers():
				var rp: Vector3 = m.pos
				var p := center + Vector2(rp.x - player_pos.x, rp.z - player_pos.z) * px_per_m
				if bool(m.is_sos):
					var clamped := center + (p - center).limit_length(map_size * 0.46)
					draw_circle(clamped, 4.0, DANGER)
					draw_arc(clamped, 8.0, 0.0, TAU, 16, DANGER, 1.8)
				elif rect.has_point(p):
					draw_circle(p, 3.6, m.color as Color)
		var label_bounds := Rect2(rect.position.x + 4.0, rect.position.y + 12.0, rect.size.x - 44.0, rect.size.y - 16.0)
		for pid in MINI_POIS:
			if not hud.world.pois.has(pid):
				continue
			var pos := hud.world.poi_position(pid)
			var p := center + Vector2(pos.x - player_pos.x, pos.z - player_pos.z) * px_per_m
			if rect.has_point(p):
				var col: Color = MINI_POIS[pid][1]
				draw_circle(p, 3.0, col)
				if label_bounds.has_point(p):
					_text(p + Vector2(4.0, 3.0), String(MINI_POIS[pid][0]), col, 10, display_font)
		if overlay != null:
			var row := Vector2(rect.position.x, rect.end.y + 4.0)
			if overlay.has_target:
				_route_marker(rect, origin, px_per_m, overlay.target_pos, PHOSPHOR)
				_route_row(row, "★ ЦЕЛЬ: %.1f КМ" % overlay.target_km(), PHOSPHOR)
				row.y += 20.0
			if overlay.has_waypoint:
				_route_marker(rect, origin, px_per_m, overlay.waypoint_pos, AMBER)
				_route_row(row, "导航 МЕТКА: %.1f КМ" % overlay.selected_km(), AMBER)

		var heading := hud.truck.global_rotation.y
		var fwd := Vector2(-sin(heading), -cos(heading)).normalized()
		var side := Vector2(-fwd.y, fwd.x)
		var tip := center + fwd * 9.0
		var left := center - fwd * 5.0 + side * 5.5
		var right := center - fwd * 5.0 - side * 5.5
		draw_colored_polygon(PackedVector2Array([tip, left, right]), CREAM)
		draw_polyline(PackedVector2Array([tip, left, right, tip]), CRIMSON_GLOW, 1.6)
		# Delicate bottom laser hairline only (zero enclosing square box!)
		draw_line(Vector2(rect.position.x, rect.end.y), Vector2(rect.end.x, rect.end.y), Color(PHOSPHOR, 0.38), 1.2)

	func _draw_interference(rect: Rect2, title: String = "警报 ПОМЕХИ С-1/БРОНКА", subtitle: String = "НУЖЕН ФИЛЬТР НИКИТЫ") -> void:
		var snow := PackedVector2Array()
		for i in 420:
			var p := rect.position + Vector2(hud._glass_rng.randf_range(0, rect.size.x - 8), hud._glass_rng.randf() * rect.size.y)
			snow.append(p)
			snow.append(p + Vector2(hud._glass_rng.randf_range(1, 8), 0))
		draw_multiline(snow, Color(0.75, 0.92, 0.72, 0.55), 2)
		draw_rect(rect, CRIMSON, false, 2)
		var center := rect.get_center()
		draw_rect(Rect2(rect.position.x, center.y - 28, rect.size.x, 56), Color("2c120d"))
		_text_centered(center + Vector2(0, -4), title, AMBER, 14, display_font)
		_text_centered(center + Vector2(0, 17), subtitle, CREAM, 12, display_font)

	func _route_marker(rect: Rect2, origin: Vector2, px_per_m: float, pos: Vector3, color: Color) -> void:
		var offset := origin + Vector2(pos.x, pos.z) * px_per_m - rect.get_center()
		var extent := maxf(absf(offset.x), absf(offset.y))
		var limit := rect.size.x * 0.5 - 10.0
		if extent > limit:
			offset *= limit / extent
		var marker := rect.get_center() + offset
		draw_circle(marker, 4.0, color)
		draw_arc(marker, 7.0, 0.0, TAU, 20, color, 1.5, true)

	func _route_row(pos: Vector2, caption: String, color: Color) -> void:
		var r := Rect2(pos, Vector2(214.0, 18.0))
		_draw_glass_mist(r, -1, 0.85)
		_text(pos + Vector2(6.0, 13.0), caption, color, 12, display_font)

	func _notice_avatar() -> Texture2D:
		var hay := (hud._notice_title + " " + hud._notice_text).to_lower()
		if "дпс" in hay or "штраф" in hay or "досмотр" in hay or "мэри" in hay:
			return hud.get_speaker_avatar("дпс")
		if "боря" in hay or "призрак" in hay:
			return hud.get_speaker_avatar("боря")
		if "скаммер" in hay or "анти-скам" in hay:
			return hud.get_speaker_avatar("скаммер")
		if "дед" in hay or "chevrolet" in hay:
			return hud.get_speaker_avatar("американский дед")
		return null

	func notice_rect() -> Rect2:
		var extra := 32.0 if _notice_avatar() != null else 0.0
		var w := clampf(display_font.get_string_size(_notice_line(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x + 48.0 + extra, 320.0, size.x - 500.0)
		return Rect2((size.x - w) * 0.5, 56.0, w, 30.0)

	func _notice_line() -> String:
		return "★ " + hud._notice_title + "  ·  " + hud._notice_text

	func _draw_notice() -> void:
		if hud._notice_ttl <= 0.0 or hud._notice_text.is_empty():
			return
		var line := _notice_line()
		var box := notice_rect()
		var alpha := clampf(hud._notice_ttl, 0.0, 1.0)
		_draw_glass_mist(box, 0, alpha * 1.1)
		draw_line(Vector2(box.position.x + 36.0, box.end.y), Vector2(box.end.x - 36.0, box.end.y), Color(PHOSPHOR, 0.65 * alpha), 1.4)
		var pic_tex := _notice_avatar()
		var text_cx := size.x * 0.5
		if pic_tex != null:
			var pic := Rect2(box.position.x + 14.0, box.position.y + 2.0, 26.0, 26.0)
			draw_texture_rect(pic_tex, pic, false, Color(1.0, 1.0, 1.0, alpha))
			draw_rect(pic, Color(AMBER, 0.7 * alpha), false, 1.0)
			text_cx = box.position.x + 44.0 + (box.size.x - 52.0) * 0.5
		_text_centered(Vector2(text_cx, box.position.y + 21.0), line, Color(PHOSPHOR, alpha), 15, display_font)

	func subtitle_rect() -> Rect2:
		var text_w := body_font.get_string_size(hud._quote_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 15).x
		var box_w := clampf(text_w + _avatar_pad() + 32.0, 380.0, clampf(size.x - 840.0, 380.0, 540.0))
		return Rect2((size.x - box_w) * 0.5, size.y - 110.0, box_w, 68.0)

	func _avatar_pad() -> float:
		return 74.0 if hud.get_speaker_avatar(hud._quote_speaker) != null else 14.0

	func _draw_subtitle() -> void:
		if hud._quote_ttl <= 0.0 or hud._quote_text.is_empty():
			return
		var avatar: Texture2D = hud.get_speaker_avatar(hud._quote_speaker)
		var avatar_pad := _avatar_pad()
		var box := subtitle_rect()
		var box_w := box.size.x
		var alpha := clampf(hud._quote_ttl, 0.0, 1.0)
		_draw_glass_mist(box, 0, alpha * 1.25)
		draw_line(Vector2(box.position.x + 12.0, box.position.y), Vector2(box.end.x - 12.0, box.position.y), Color(CRIMSON, 0.88 * alpha), 2.2)
		if avatar != null:
			var pic_rect := Rect2(box.position.x + 8.0, box.position.y + 6.0, 56.0, 56.0)
			draw_texture_rect(avatar, pic_rect, false, Color(1.0, 1.0, 1.0, alpha))
		_text(Vector2(box.position.x + avatar_pad, box.position.y + 22.0), hud._quote_speaker + ":", Color(AMBER, alpha), 15, display_font)
		draw_multiline_string(body_font, Vector2(box.position.x + avatar_pad + 1.2, box.position.y + 43.2), hud._quote_text, HORIZONTAL_ALIGNMENT_LEFT, box_w - avatar_pad - 14.0, 14, 2, Color(0.0, 0.0, 0.0, 0.72 * alpha))
		draw_multiline_string(body_font, Vector2(box.position.x + avatar_pad, box.position.y + 42.0), hud._quote_text, HORIZONTAL_ALIGNMENT_LEFT, box_w - avatar_pad - 14.0, 14, 2, Color(CREAM, alpha))

	func _draw_chat_feed() -> void:
		if hud._chat_messages.is_empty():
			return
		var chat_w := chat_width()
		var x0 := chat_rect().position.x
		var gap := 6.0
		var bottom_y := chat_rect().end.y
		var count := hud._chat_messages.size()
		var header_y := chat_rect().position.y
		var y := bottom_y + gap
		var hdr := Rect2(x0, header_y, chat_w, 22.0)
		_draw_glass_mist(hdr, -1, 0.9)
		draw_line(Vector2(x0 + 28.0, hdr.end.y), Vector2(hdr.end.x, hdr.end.y), Color(BRASS, 0.45), 1.0)
		_draw_red_chop(hdr.position + Vector2(2.0, 2.0), "信号", 30.0, 17.0, 1.0)
		_text(Vector2(x0 + 38.0, header_y + 15.0), "РАЦИЯ «ЛЁН-33» · КАНАЛ 15", AMBER, 12, RADIO)
		for bi in 5:
			var bh := 4.0 + float(bi) * 2.4 + sin(hud._anim_time * 6.0 + float(bi) * 1.1) * 1.4
			var bx := hdr.end.x - 34.0 + float(bi) * 6.0
			draw_rect(Rect2(bx, hdr.end.y - 4.0 - bh, 3.5, bh), PHOSPHOR if not hud.rf_jammed else CRIMSON_GLOW)
		for i in count:
			var msg: Dictionary = hud._chat_messages[count - 1 - i]
			var alpha := clampf(float(msg.ttl) / 1.5, 0.0, 1.0)
			var accent: Color = msg.color
			var row_h := chat_row(msg)
			y -= row_h + gap
			var card := Rect2(x0, y, chat_w, row_h)
			_draw_glass_mist(card, -1, alpha * 0.95)
			draw_line(Vector2(x0 + 2.0, y + 6.0), Vector2(x0 + 2.0, y + row_h - 6.0), Color(accent, 0.92 * alpha), 2.5)
			var speaker := String(msg.speaker)
			var avatar: Texture2D = msg.get("photo", {}).get("texture") if msg.get("stream", false) else hud.get_speaker_avatar(speaker)
			var pad_x := 12.0
			if avatar != null:
				var pic := Rect2(x0 + 9.0, y + 5.0, 44.0, 44.0)
				draw_texture_rect(avatar, pic, false, Color(1.0, 1.0, 1.0, alpha))
				pad_x = 60.0
			elif msg.get("stream", false):
				draw_circle(Vector2(x0 + 31, y + 27), 21, Color(0.10, 0.26, 0.26, alpha))
				draw_string(RADIO, Vector2(x0 + 10, y + 34), speaker.get_slice(" · ", speaker.count(" · ")).left(1).to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 42, 20, Color(accent, alpha))
				pad_x = 60.0
			_text(Vector2(x0 + pad_x, y + 17.0), speaker, Color(accent, alpha), 13, RADIO)
			draw_multiline_string(RADIO, Vector2(x0 + pad_x + 1.1, y + 34.1), String(msg.text), HORIZONTAL_ALIGNMENT_LEFT, chat_w - pad_x - 8.0, 13, 4 if hud.touch_mode else 2, Color(0.0, 0.0, 0.0, 0.72 * alpha))
			draw_multiline_string(RADIO, Vector2(x0 + pad_x, y + 33.0), String(msg.text), HORIZONTAL_ALIGNMENT_LEFT, chat_w - pad_x - 8.0, 13, 4 if hud.touch_mode else 2, Color(CREAM, alpha))

	func interaction_rect() -> Rect2:
		var w := body_font.get_string_size(hud.interaction_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, _interaction_size()).x + 44.0
		return Rect2((size.x - w) * 0.5, size.y - 177.0, w, 44.0)

	func _interaction_size() -> int:
		var points := 19
		while points > 12 and body_font.get_string_size(hud.interaction_hint, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x + 44.0 > centre_width():
			points -= 1
		return points

	func _draw_interaction() -> void:
		var hint := hud.interaction_hint
		if hint.is_empty():
			return
		var box := interaction_rect()
		draw_rect(box, Color(0.024, 0.062, 0.050, 0.94))
		draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), AMBER)
		_text_centered(box.get_center() + Vector2(0, 7), hint, AMBER, _interaction_size(), body_font)

	func journal_badge_text() -> String:
		var count := hud.journal.unread if hud != null and hud.journal != null else 0
		return ("ЖУРНАЛ · %d" if hud.touch_mode else "[8] ЖУРНАЛ · %d") % count

	func journal_badge_visible() -> bool:
		return hud != null and hud.journal != null and hud.journal.unread > 0

	func journal_badge_rect() -> Rect2:
		var font := _gauge_font()
		var width := font.get_string_size(journal_badge_text(), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 12).x + 20.0
		return Rect2(size.x - 242.0 - width, 14.0, width, 22.0)

	func _draw_journal_badge() -> void:
		if not journal_badge_visible():
			return
		var box := journal_badge_rect()
		_draw_glass_mist(box, -1, 1.0)
		draw_line(Vector2(box.position.x, box.end.y), Vector2(box.end.x, box.end.y), Color(AMBER, 0.85), 1.5)
		_text_centered(Vector2(box.get_center().x, box.position.y + 15.0), journal_badge_text(), GOLD, 12, _gauge_font())

	func controls_hint_size() -> int:
		if _hint_width != size.x:
			_hint_width = size.x
			for points in range(12, 7, -1):
				_hint_points = points
				_hint_span = body_font.get_string_size(CONTROLS_HINT, HORIZONTAL_ALIGNMENT_LEFT, -1.0, points).x + 48.0
				if _hint_span <= size.x - 24.0:
					break
		return _hint_points

	func controls_hint_rect() -> Rect2:
		controls_hint_size()
		return Rect2((size.x - _hint_span) * 0.5, size.y - 25.0, _hint_span, 20.0)

	func _draw_controls_hint() -> void:
		var box := controls_hint_rect()
		_draw_glass_mist(box, 0, 0.85)
		_text(Vector2(box.position.x + 24.0, size.y - 11.0), CONTROLS_HINT, Color(CREAM, 0.88), _hint_points, body_font)

	func _draw_radar_noise(center: Vector2, radius: float) -> void:
		var t := Time.get_ticks_msec() / 40
		for i in 60:
			var a := float((i * 137 + t * 3) % 360) * PI / 180.0
			var r1 := float((i * 53 + t) % int(radius))
			var r2 := r1 + 4.0
			draw_line(center + Vector2(cos(a), sin(a)) * r1, center + Vector2(cos(a), sin(a)) * r2, Color(AMBER, 0.28), 1.0)

	func _bar(pos: Vector2, bar_size: Vector2, fraction: float, label: String, color: Color, label_above: bool = false) -> void:
		# Frameless floating VFD LED cells (zero outer border box!)
		var cells := 16
		var cell_w := (bar_size.x - float(cells - 1) * 1.8) / float(cells)
		var lit_cells := int(round(clampf(fraction, 0.0, 1.0) * float(cells)))
		for ci in cells:
			var cx := pos.x + float(ci) * (cell_w + 1.8)
			var ccol := color if ci < lit_cells else Color(color, 0.16)
			draw_rect(Rect2(cx, pos.y + 1.0, cell_w, bar_size.y - 2.0), ccol)
		if label_above:
			_text(Vector2(pos.x, pos.y - 3.0), label, color, 11, display_font)
		else:
			_text(Vector2(pos.x + bar_size.x + 8.0, pos.y + bar_size.y), label, color, 12, display_font)

	func _text(pos: Vector2, text: String, color: Color, font_size: int, f: Font = null) -> void:
		var use_f := f if f != null else body_font
		draw_string(use_f, pos + Vector2(1.2, 1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, 0.72 * color.a))
		draw_string(use_f, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

	func _text_centered(pos: Vector2, text: String, color: Color, font_size: int, f: Font = null) -> void:
		var use_f := f if f != null else body_font
		var width := use_f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x
		draw_string(use_f, Vector2(pos.x - width * 0.5 + 1.2, pos.y + 1.2), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, Color(0.0, 0.0, 0.0, 0.72 * color.a))
		draw_string(use_f, Vector2(pos.x - width * 0.5, pos.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size, color)

	func _clock_text() -> String:
		var hour := int(floor(hud.economy.hour))
		var minute := int(floor((hud.economy.hour - floor(hud.economy.hour)) * 60.0))
		return "%02d:%02d" % [hour, minute]

	func _tariff_text() -> String:
		var rate := "%.2f" % hud.economy.get_tariff_rate()
		var daypart := "НОЧЬ" if hud.economy.is_night_tariff() else "ДЕНЬ"
		return rate + " ₽ " + daypart

	func _rubles_text() -> String:
		return "%d ₽" % int(hud.economy.rubles)

	func _fuel_label() -> String:
		var kind := "ЗАРЯД" if hud.truck.is_electric else "БАК"
		return kind + " " + str(int(hud.economy.fuel_pct)) + "%"


func token_level() -> float:
	return maxf(0.0, economy.tokens_pct - _pending * smoothstep(2.2, 3.0, _gain_time))


func _credit(amount: float) -> void:
	_pending = amount + _pending * smoothstep(2.2, 3.0, _gain_time)
	token_gain += amount
	_gain_time = 3.0


func _ready() -> void:
	if economy != null:
		economy.tokens_added.connect(_credit)
	if ResourceLoader.exists(SINO_FONT_PATH):
		sino_font = ResourceLoader.load(SINO_FONT_PATH) as Font
	_view = HudView.new()
	_view.hud = self
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	if truck != null:
		truck.vehicle_changed.connect(_bind_cab_navigation)
		_bind_cab_navigation(truck.current_vehicle_index)


func _bind_cab_navigation(_index: int) -> void:
	if truck._instruments != null and truck._instruments.navigation_display != null:
		CabNavigation.new().mount(truck._instruments.navigation_display, self)


func _process(delta: float) -> void:
	_anim_time += delta
	if _gain_time > 0.0:
		_gain_time = maxf(0.0, _gain_time - delta)
		if _gain_time == 0.0:
			token_gain = 0.0
	wiper_timer = maxf(0.0, wiper_timer - delta)
	visor_boot_timer = maxf(0.0, visor_boot_timer - delta)
	_medal_ttl = maxf(0.0, _medal_ttl - delta)
	if _quote_ttl > 0.0:
		_quote_ttl = maxf(0.0, _quote_ttl - delta)
	var keep_chat: Array[Dictionary] = []
	for msg in _chat_messages:
		msg.ttl = float(msg.ttl) - delta
		if float(msg.ttl) > 0.0:
			keep_chat.append(msg)
	_chat_messages = keep_chat
	if _notice_ttl > 0.0:
		_notice_ttl = maxf(0.0, _notice_ttl - delta)
	_redraw_accum += delta
	if _view != null and _redraw_accum >= 0.033:
		_redraw_accum = 0.0
		_view.queue_redraw()


func trigger_visor_boot() -> void:
	visor_boot_timer = BOOT_DURATION


func add_rose_postcard() -> void:
	if rose_postcards.size() >= 5:
		return
	rose_postcards.append({
		"x": _glass_rng.randf_range(0.18, 0.82),
		"y": _glass_rng.randf_range(0.14, 0.68),
		"rot": _glass_rng.randf_range(-0.28, 0.28),
		"variant": _glass_rng.randi_range(0, UiArt.POSTCARD_PATHS.size() - 1),
	})


func trigger_wipers() -> int:
	var wiped := rose_postcards.size()
	rose_postcards.clear()
	frost_level = 0.0
	wiper_timer = WIPER_DURATION
	return wiped


func show_medal(title: String, desc: String, medal_id: String = "") -> void:
	_medal_id = medal_id
	_medal_title = title
	_medal_desc = phrase(desc)
	_medal_ttl = 7.0


func _journal_time() -> float:
	return economy.hour if economy != null else 0.0


func log_message(kind: String, who: String, text: String) -> void:
	journal.push(kind, who, text, _journal_time())


func _is_voice_speaker(speaker: String) -> bool:
	var lower := speaker.strip_edges().to_lower()
	return lower == "миха" or lower.begins_with("михаил") or "оборбот" in lower


func show_quote(speaker: String, text: String, duration: float = 6.0) -> void:
	var clean_speaker := speaker.strip_edges()
	var lower := clean_speaker.to_lower()
	if lower == "миха" or lower.begins_with("михаил"):
		_quote_speaker = clean_speaker
		_quote_text = text
		_quote_ttl = duration
		journal.push(Journal.VOICE, clean_speaker, text, _journal_time())
	else:
		add_chat_message(clean_speaker, text)


func add_chat_message(speaker: String, text: String, duration: float = 18.0, kind: String = "", portrait := {}) -> void:
	if text.is_empty():
		return
	text = phrase(text)
	var entry_kind := kind if not kind.is_empty() else (Journal.VOICE if _is_voice_speaker(speaker) else Journal.RADIO)
	journal.push(entry_kind, speaker, text, _journal_time())
	if not _chat_messages.is_empty():
		var last: Dictionary = _chat_messages[_chat_messages.size() - 1]
		if String(last.speaker).to_lower() == speaker.to_lower() and String(last.text) == text and last.get("author", "") == portrait.get("author", ""):
			last.ttl = duration
			return
	var lower := speaker.to_lower()
	var stream := kind == Journal.VIEWERS and (not portrait.is_empty() or speaker.begins_with("RUTUBE · "))
	var col := AMBER
	if stream:
		col = Color("89cfc9")
	elif "оборбот" in lower:
		col = PHOSPHOR
	elif "шарынин" in lower:
		col = CREAM
	elif "карпыза" in lower:
		col = Color("e88464")
	elif "конкин" in lower or "никита" in lower:
		col = AMBER
	elif "галина" in lower:
		col = Color("e87872")
	elif "донат" in lower:
		col = GOLD
	if stream:
		var audience := _chat_messages.filter(func(item): return item.get("stream", false))
		if audience.size() >= 2 or (not audience.is_empty() and _chat_messages.size() >= 4):
			_chat_messages.erase(audience.front())
	_chat_messages.append({
		"stream": stream,
		"author": portrait.get("author", ""),
		"photo": _portrait(portrait.get("url", "")) if stream else {},
		"speaker": speaker,
		"text": text,
		"ttl": duration,
		"color": col,
	})
	while _chat_messages.size() > (3 if touch_mode else 4):
		_chat_messages.pop_front()


func _portrait(url: String) -> Dictionary:
	if url.is_empty() or url.length() > 512:
		return {}
	if _portraits.has(url):
		return _portraits[url]
	if _downloads >= 4 or not is_inside_tree():
		return {}
	var allowed := RegEx.create_from_string(r"^https://(?:pic[.]rtbcdn[.]ru/user/|static[.]rutubelist[.]ru/static/img/_thumb_default_)[a-zA-Z0-9_/-]+[.](?:png|jpe?g|webp)$")
	if not allowed.search(url):
		return {}
	var request := HTTPRequest.new()
	request.timeout = 6.0
	request.max_redirects = 0
	request.body_size_limit = 262144
	add_child(request)
	var photo := {}
	request.request_completed.connect(_downloaded.bind(request, photo, url))
	if request.request(url + "?size=s") != OK:
		request.queue_free()
		return {}
	_downloads += 1
	if _portraits.size() >= 64:
		_portraits.erase(_portraits.keys()[0])
	_portraits[url] = photo
	return photo


func _downloaded(result: int, code: int, _headers: PackedStringArray, data: PackedByteArray, request: HTTPRequest, photo: Dictionary, url: String) -> void:
	request.queue_free()
	_downloads -= 1
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_portraits.erase(url)
		return
	var image := Image.new()
	var error := ERR_INVALID_DATA
	if data.slice(0, 4).hex_encode() == "89504e47":
		error = image.load_png_from_buffer(data)
	elif data.slice(0, 2).hex_encode() == "ffd8":
		error = image.load_jpg_from_buffer(data)
	elif data.slice(8, 12).get_string_from_ascii() == "WEBP":
		error = image.load_webp_from_buffer(data)
	if error != OK or image.is_empty():
		_portraits.erase(url)
		return
	image.resize(88, 88, Image.INTERPOLATE_LANCZOS)
	photo.texture = ImageTexture.create_from_image(image)


func chat_message_count() -> int:
	return _chat_messages.size()


func scammer_is_quiet() -> bool:
	return scam != null and scam.silence and scam.duel != null and scam.duel.phase == ScamDuel.Phase.OFFER


func occupied() -> bool:
	return _notice_ttl > 0 or _quote_ttl > 0


func show_notice(title: String, text: String, duration: float = 5.5, kind: String = Journal.NOTICE) -> void:
	_notice_title = phrase(title)
	_notice_text = phrase(text)
	_notice_ttl = duration
	journal.push(kind, _notice_title, _notice_text, _journal_time())


func phrase(text: String) -> String:
	return _words.phrase(text) if touch_mode else text


func get_speaker_avatar(speaker: String) -> Texture2D:
	var key := speaker.strip_edges().to_lower()
	if "оборбот" in key:
		var mood := oborbot.current_mood if oborbot != null else "online"
		var mood_path := String(OBORBOT_MOOD_AVATARS.get(mood, SPEAKER_AVATARS["оборбот"]))
		var mood_tex := UiArt.load_texture(mood_path)
		if mood_tex != null:
			return mood_tex
	if _avatar_cache.has(key):
		return _avatar_cache[key] as Texture2D
	var path := String(SPEAKER_AVATARS.get(key, ""))
	if path.is_empty():
		for k in SPEAKER_AVATARS:
			if k in key:
				path = String(SPEAKER_AVATARS[k])
				break
	if path.is_empty():
		return null
	var tex := UiArt.load_texture(path)
	if tex != null:
		_avatar_cache[key] = tex
	return tex
