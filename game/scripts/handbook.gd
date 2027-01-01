extends CenterContainer
## Справочник водителя и первые сообщения в кабине.

signal closed

const Words := preload("res://scripts/touch_words.gd")
const INTRO := [
	["Оборбот", "Миха, ящики уже в кузове. Везём на АЗС №14. W — газ, S — тормоз, A и D — руль."],
	["Шарынин", "Потерял дорогу? Tab откроет карту. Левой кнопкой ставь метку, правой снимай."],
	["Галина", "У цели притормози до остановки. Груз примут сами, а у колонки жми E."],
	["Оборбот", "У нас два запаса — горючее и мои токены. Сними визор на X, сэкономим."],
	["Конкин", "Завяз в снегу? Включи пониженную на L. Зацепи лебёдку на G и тяни на V."],
	["Галина", "После сдачи жми U за следующим рейсом. Копишь на машину? В J есть подработки."],
	["Карпыза", "Свободен от заказов? Найди старт на карте. Жми E у флага, покажу призы."],
	["Оборбот", "Всё записал. На 8 откроешь журнал, а в меню Esc найдёшь глоссарий."],
]
const SECTIONS := {
	"В дороге": [
		["Управление", "W A S D", "W — газ, S — тормоз и задний ход, A и D — руль. На уклоне удерживай пробел, чтобы машина не покатилась."],
		["Обзор и свет", "ПКМ / C / F / P", "Зажми правую кнопку мыши для обзора и отпусти — камера плавно вернётся за машину, в кабине — вперёд. Колесо — сброс и зум. C меняет вид, F включает фары, P запускает дворники."],
		["Карта и метки", "Tab  /  N", "Левая кнопка ставит метку, правая снимает её. Колесо меняет масштаб. В слоях можно скрыть лишние значки."],
		["Сюжетный рейс", "U", "Первый заказ уже принят. Остановись у точки погрузки или сдачи. После оплаты нажми U для следующего рейса."],
		["Дорожные камеры", "65 км/ч", "Превысишь порог у камеры — потеряешь до 250 ₽. Во время заезда камеры только фотографируют."],
		["Сохранение", "F5  /  Esc", "Сохранись вручную перед длинным рейсом. В меню паузы можно продолжить путь или начать заново."],
	],
	"Машина": [
		["Заправка", "E", "Остановись у колонки. Одним платежом пополняются топливо или заряд машины и токены. С полуночи до 7 утра тариф ниже."],
		["Снег и лёд", "L", "Пониженная передача помогает тянуть груз в сугробах. На льду добавляй газ плавно, избегай тёмных трещин."],
		["Лебёдка", "G  /  V", "Нажми G рядом с деревом, столбом или торосом, удерживай V и помогай газом. Повторное G освобождает трос."],
		["Помощь на дороге", "H", "При остатке топлива до 5% попроси канистру. Если топлива больше, вызовешь эвакуатор. Помощь может стоить денег."],
		["Гараж и ремонт", "J", "У мастерской открой «Гараж и автопарк». Покупай, ремонтируй и меняй машины там, где они припаркованы. Клавиши 1–7 выбирают первые модели."],
		["Полуприцеп", "T", "Тягач возит груз только с полуприцепом. Остановись для сцепки. Проверь грузоподъёмность до принятия заказа."],
	],
	"Оборбот": [
		["Токены и Q4", "X  /  O", "Токены питают бортовой компьютер. Когда их мало, Оборбот ошибается. X поднимает визор, O выключает питание на время."],
		["Память", "+8 ГБ", "Планка памяти снижает расход токенов и отодвигает переход в Q4 до 5%. Найдёшь её в гараже."],
		["Автопилот", "0", "После покупки ведёт к метке, а без неё — к цели рейса. Сам ищет заправку. Нажми 0 ещё раз, чтобы забрать руль."],
		["Быстрая поездка", "F на карте", "После покупки автопилота можно выбрать город на карте и оплатить поездку. Сначала заверши заказ, сдай груз и выйди из гонки."],
		["Помехи", "Бронка", "Глушилки мешают навигации. Купи фильтр GPS/ГЛОНАСС у Никиты в Бронке, чтобы маршрут оставался на карте."],
		["Эфир и журнал", "8  /  9  /  M", "8 открывает журнал сообщений. 9 убирает разговоры в кабине, M включает реплики без мата. На I меняется радиостанция."],
	],
	"Заработок": [
		["Биржа грузов", "J → Заказы", "Между сюжетными рейсами бери подработки. За целый груз заплатят больше. Смотри надбавки за скорость, ночь и открытый лёд."],
		["Классы машин", "J → Гараж", "Для рейса №10 годится стартовый ЗиЛ. На №11 понадобится лёгкая машина, на №12 — тяжёлая с запасом под 7,6 т."],
		["Гонка", "E у старта", "Приезжай без груза, заказа и полуприцепа. Проверь взнос и призовые. В заезде R вернёт к воротам со штрафом по времени."],
		["Призовые кейсы", "1-е место", "За первую победу на трассе выбирай один из трёх кейсов. Внутри машина, деньги или деталь. Реванш за документы требует доплаты."],
		["Рейтинг и ЗСД", "18:00", "Рейсы и гонки повышают рейтинг компании. Вечером по месту в таблице решается, дадут ли пропуск на ЗСД и сколько стоит проезд."],
		["Повтор рейса", "J → Заказы", "Пройденный рейс можно повторить между заказами. Награду, репутацию и рейтинг за повтор не начислят."],
	],
	"Связь": [
		["Шарынин", "Топливо", "Помогай компании Шарынина. При репутации от 20 заправка и пополнение токенов обходятся на 15% дешевле."],
		["Галина", "Мастерская", "За хорошую репутацию у Галины получишь скидку на ремонт и тюнинг. Если поссоритесь, обслуживание подорожает."],
		["Карпыза", "Соперники", "В некоторых контрактах груз ждут наперегонки. Обгони соперника, чтобы получить надбавку. Дружба с Карпызой её увеличит."],
		["Конкин", "Навигация", "Никита разбирается в радиопомехах. В Бронке ищи усилитель для навигации и оборудование против мошенников."],
		["Сигнал SOS", "E", "Подъедь к застрявшему коллеге и остановись. Для передачи топлива нужно хотя бы 10% в баке, на помощь уйдёт 5%."],
		["Мошенники", "Y  /  Z", "Y принимает вызов по рации, Z отклоняет его. С антискамером можно поймать сигнал в мини-игре."],
	],
}
const GOLD := Color("f5cf6b")
const PAPER := Color("efe4c6")
const MINT := Color("a6e2bb")
var _tabs := HBoxContainer.new()
var _rows := VBoxContainer.new()
var touch_mode := false
var _scroll: ScrollContainer


func _ready() -> void:
	name = "Handbook"
	hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 1100
	var style := StyleBoxFlat.new()
	style.bg_color = Color("101913")
	style.set_content_margin_all(30)
	style.border_width_top = 3
	style.border_color = GOLD
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var bar := HBoxContainer.new()
	column.add_child(bar)
	_label(bar, "ГЛОССАРИЙ   /   ПАМЯТКА ВОДИТЕЛЯ", 26, GOLD, 0)
	_button(bar, "Назад" if touch_mode else "Назад   Esc", closed.emit)
	column.add_child(_tabs)
	var group := ButtonGroup.new()
	for topic: String in SECTIONS:
		var tab := _button(_tabs, topic, _select.bind(topic))
		tab.toggle_mode = true
		tab.button_group = group
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if touch_mode:
		_scroll = ScrollContainer.new()
		_scroll.custom_minimum_size.y = 590.0
		_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		column.add_child(_scroll)
		_rows.size_flags_horizontal = SIZE_EXPAND_FILL
		_scroll.add_child(_rows)
	else:
		column.add_child(_rows)


func open() -> void:
	show()
	var first := _tabs.get_child(0) as Button
	first.button_pressed = true
	first.grab_focus()
	_select(first.text)


func _select(topic: String) -> void:
	if _scroll != null:
		_scroll.scroll_vertical = 0
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for lesson: Array in SECTIONS[topic]:
		var item: Array = Words.new().lesson(lesson) if touch_mode else lesson
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 76
		row.add_theme_constant_override("separation", 16)
		_rows.add_child(row)
		_label(row, item[0], 19, PAPER, 225)
		_label(row, item[1], 17, MINT, 150)
		_label(row, item[2], 18, PAPER, 0)
		if _rows.get_child_count() < SECTIONS[topic].size() * 2 - 1:
			_rows.add_child(HSeparator.new())


func _label(parent: Control, caption: String, points: int, color: Color, width: float) -> void:
	var label := Label.new()
	label.text = caption
	label.custom_minimum_size.x = width
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if width == 0:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if points == 26:
		label.add_theme_font_override("font", preload("res://assets/fonts/digits.tres"))
	label.add_theme_font_size_override("font_size", points)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)


func _button(parent: Control, caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(150, 60 if touch_mode else 48)
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_color_override("font_pressed_color", GOLD)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	parent.add_child(button)
	return button
