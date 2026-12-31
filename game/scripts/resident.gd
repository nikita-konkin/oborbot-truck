class_name Resident
extends RefCounted
## Viewer seen as a neighbour on the Ring: the same author always gets the same
## call sign and settlement, followed by their own name when it is fit to show.

const CALL_SIGNS: Array[String] = ["Штурман", "Боцман", "Маяк", "Фонарь", "Дозорный", "Кочегар", "Шкипер", "Лоцман", "Сосед", "Механик", "Полярник", "Ледокол", "Паяльник", "Буран"]
const SETTLEMENTS: Array[String] = ["Сестрорецк", "Лисий Нос", "Горская", "Ольгино", "Лахта", "Тарховка", "Разлив", "Александровская", "Белоостров", "Солнечное", "Репино", "Комарово", "Зеленогорск", "Кронштадт", "Бронка", "Ломоносов", "Мартышкино", "Большая Ижора", "Петергоф", "Стрельна"]
const RESERVED: Array[String] = ["миха", "михаил", "оборбот", "донат", "шарынин", "карпыза", "конкин", "галина"]
const NAME_LIMIT := 13

var call_sign: String
var home: String
var label: String


func _init(author: String, name: String) -> void:
	var digest := author.md5_buffer()
	call_sign = "%s-%d" % [CALL_SIGNS[digest[0] % CALL_SIGNS.size()], 2 + digest[1] % 98]
	home = SETTLEMENTS[digest[2] % SETTLEMENTS.size()]
	var shown := ChatFilter.new().clean(name.replace("·", " ").trim_prefix("@"))
	if RESERVED.any(func(word: String) -> bool: return word in shown.to_lower()):
		shown = ""
	if shown.length() > NAME_LIMIT:
		shown = shown.left(NAME_LIMIT - 1).strip_edges() + "…"
	label = "%s · %s" % [call_sign, home] + ("" if shown.is_empty() else " · " + shown)
