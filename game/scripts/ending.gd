extends Node
## Last choice of the campaign. The city offers Mikha a permanent pass, and the
## player either takes it and gives Oborbot away, or stays on the free ring.

signal chosen(kind: String)
signal told(clip: String)

const Fireworks := preload("res://scripts/fireworks.gd")
const UiArt := preload("res://scripts/ui_art.gd")
const DELAY_S := 11.0
const VIEW_FROM := Vector3(3150, 60, 4150)
const VIEW_TO := Vector3(4545, 150, 5109)
const FRIENDS := {"sharynin": "Дмитрий", "karpyza": "Максим", "konkin": "Никита", "galina": "Галина"}
const OFFER := "КПП «Лахта». За шлагбаумом сияет Петербург. Сотрудник мэрии протягивает Михе постоянный пропуск. Для въезда нужно перепрошить Оборбота. Он забудет Миху и все их рейсы."
const CITY := "Шлагбаум поднялся. Впереди тёплые окна, чистый асфальт и ни одного сугроба. На торпеде вежливый голос желает хорошей дороги и предлагает выбрать музыку. Как звали прежнего, он не помнит.\n\nМиха выключил радио и до самого утра ехал молча."
const RING := "Миха порвал пропуск пополам и отдал половинку Оборботу. «В логи не пиши», — сказал он. «Уже записал», — ответил Оборбот.\n\n%s Куранты слышно и отсюда, а огни города с Рифа даже красивее. Вольное кольцо Невской губы открыто."

var _menu: GameMenu
var _story: StoryDirector
var _world: WorldBuilder
var _hud: HudController
var _left := INF
var _view := Camera3D.new()
var _seat: Camera3D


func _init(menu: GameMenu, story: StoryDirector, world: WorldBuilder, hud: HudController) -> void:
	name = "Ending"
	_menu = menu
	_story = story
	_world = world
	_hud = hud


func _ready() -> void:
	_view.far = 9000.0
	_view.fov = 48.0
	add_child(_view)
	_view.look_at_from_position(VIEW_FROM, VIEW_TO)
	_menu.resumed.connect(_leave_the_view)
	_menu.resumed.connect(told.emit.bind(""))
	if _story.mission_stage == "TO_LAKHTA" and _story.ending_call_left > 0.0:
		_left = _story.ending_call_left
		_world.invitation = true


func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = INF
		_story.ending_call_left = 0.0
		if _story.mission_stage == "TO_LAKHTA":
			_story.announcement.emit("ending", "invitation", "Мэрия Санкт-Петербурга", "Миха, приём. Весь город слышал ваш эфир с Рифа. Подъезжайте к КПП «Лахта». Для вас есть предложение.")
	elif _left < INF:
		_story.ending_call_left = _left


func schedule() -> void:
	_left = DELAY_S
	_world.invitation = true
	_story.ending_call_left = DELAY_S


func pending() -> bool:
	return _left < INF


func offer() -> void:
	if not _story.choice_due():
		return
	_left = INF
	_story.ending_call_left = 0.0
	_leave_the_view()
	told.emit("offer")
	_menu.page("ПОСТОЯННЫЙ ПРОПУСК", OFFER, {
		"Взять пропуск и въехать в город": _enter_the_city,
		"Порвать пропуск и остаться на кольце": _stay_on_the_ring,
		"Решить позже (клавиша U)": _menu.close,
	}, GameMenu.INK.a, UiArt.ENDING_OFFER)


func _enter_the_city() -> void:
	_seat = get_viewport().get_camera_3d()
	_view.make_current()
	_hud.hide()
	chosen.emit("city")
	told.emit("city")
	_menu.page("ОГНИ ЗА ШЛАГБАУМОМ", CITY, {"Вернуться к развилке": offer}, 0.45, UiArt.ENDING_CITY)


func _stay_on_the_ring() -> void:
	_story.ending = "ring"
	_world.invitation = false
	var show := Fireworks.new()
	add_child(show)
	show.global_position = _world.poi_position("crystal_island") + Vector3(-11, 0, -22)
	chosen.emit("ring")
	told.emit(ring_clip())
	_menu.page("ВОЛЬНОЕ КОЛЬЦО", RING % _company(), {"Кататься дальше": _menu.close}, 0.55, UiArt.ENDING_RING)


func _company() -> String:
	var here := FRIENDS.keys().filter(_is_here)
	if here.is_empty():
		return "У кристалла больше никого, только двое в одной кабине."
	return "У кристалла греют чай свои: %s." % ", ".join(here.map(func(id: String) -> String: return FRIENDS[id]))


# Every set of guests at the crystal has a recording, numbered by the bits of its members.
func ring_clip() -> String:
	var guests := 0
	for index in FRIENDS.size():
		guests |= int(_is_here(FRIENDS.keys()[index])) << index
	return "ring_%d" % guests


func _is_here(id: String) -> bool:
	return _story.get_reputation(id) >= StoryDirector.FRIENDLY_REP


func _leave_the_view() -> void:
	if _view.current and is_instance_valid(_seat):
		_seat.make_current()
		_hud.show()
