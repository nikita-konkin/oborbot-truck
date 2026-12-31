extends SceneTree
## Проверяет фильтр чата: брань и мусор не проходят, обычные слова проходят.

const RUDE: Array[String] = [
	"ты хуй", "охуеть", "ахуенно", "ХУЙ", "х у й", "х.у.й", "х-у-й", "хуууууй", "xyй", "х*й", "ху й", "нахуй иди", "иди на х у й",
	"пиздец", "пи3дец", "п1зда", "пизд@", "ёбаный", "ебаный", "заебись", "уебал", "съебись", "е6аный", "наебал",
	"бля", "блять", "бл*дь", "6ля", "б л я", "бляяяя", "cyka blyat", "сукa", "с у к а", "ссука",
	"мудак", "мудила", "пидор", "пидорас", "гандон", "залупа", "3алупа", "шлюха", "дрочить", "говно",
	"fuck you", "f u c k", "fuсk", "fuuuuck", "sh1t", "bitch", "a$$hole", "n1gger", "pidor", "huy tebe", "ПиЗдА", "х\u200bуй",
]
const INNOCENT: Array[String] = [
	"Дал три рубля", "Это не оскорбление", "Купи хлеб", "Наша команда тут", "Корабля не видно", "Сабля деда",
	"Я употребляю чай", "Застрахуй груз", "Хулиган на дамбе", "Не бойся себя", "Тебе и мне", "Небо над заливом",
	"Ребята, привет", "Учёба и работа", "Мандарины на новый год", "Мандат депутата", "Педикюр подождёт",
	"Сук на дереве", "Суккулент на окне", "Психую от метели", "Художник рисует дамбу", "Мебель везём",
	"Серебро и лебёдка", "Шестой класс", "Жидкость в бачке", "Мудрый дед", "Бляшки в сосудах", "Дебаты в эфире",
	"Вебка стримера", "Ass we can, assistant class", "eBay не работает", "Обед в 3 часа, 100 рублей",
]

var failures := 0


func _init() -> void:
	var filter := ChatFilter.new()
	_check(RUDE.filter(func(text: String) -> bool: return not filter.clean(text).is_empty()), "Rude lines were not dropped")
	_check(INNOCENT.filter(func(text: String) -> bool: return filter.clean(text).is_empty()), "Innocent lines were not kept")
	_same(filter.clean("Смотри https://evil.example/x тут"), "Смотри тут", "Link was not stripped")
	_same(filter.clean("Пиши t.me/spam и www.casino.ru сейчас"), "Пиши и сейчас", "Bare address was not stripped")
	_same(filter.clean("[color=red]Метель[/color] [url=x]рядом[/url]"), "Метель рядом", "Markup was not stripped")
	_same(filter.clean("При\u202eвет\u200b всем\n\t!\u0007"), "Привет всем !", "Hidden characters were not stripped")
	_same(str(filter.clean("а б".repeat(200)).length()), str(ChatFilter.LIMIT), "Long line was not cut")
	_same(filter.clean("   "), "", "Blank line was not dropped")
	print("Chat filter failures ", failures)
	quit(1 if failures else 0)


func _check(wrong: Array, message: String) -> void:
	if not wrong.is_empty():
		failures += 1
		printerr("%s: %s" % [message, wrong])


func _same(actual: String, expected: String, message: String) -> void:
	if actual != expected:
		failures += 1
		printerr("%s: «%s»" % [message, actual])
