extends Node
## Stand-in chat for playing without a stream: a handful of made-up viewers
## who talk, vote and use the commands at a calm pace.

const NAMES: Array[String] = ["Вася Лёдоруб", "Оля из Репино", "Дед Семён", "Катя", "snow_fox", "Пётр Ильич", "Лена", "Толик 98", "Марина", "Саня Дизель", "Ирина П.", "Гоша", "Фёдор", "Нюра", "Kostya", "Зинаида", "Артём", "Бабушка Зоя", "Влад", "Ксюша"]
const RADIO: Array[String] = [
	"на дамбе опять метёт, держитесь правее", "у нас в посёлке свет мигает третий час", "кто едет в Кронштадт, захватите хлеб", "видел ровера с одной фарой, не пугайтесь",
	"чайник на АЗС снова горячий", "залив трещит, тяжёлым лучше по дамбе", "привет водителю от всей нашей лестницы", "маяк сегодня светит как новый",
	"кот нашёлся, спасибо всем кто искал", "на Приморском колея по колено",
]
const CHATTER: Array[String] = ["привет всем", "красиво метёт", "а что за машина?", "Оборбот лучший", "первый раз на стриме", "ахах", "какой уютный гараж", "доброй ночи", "жми!", "где это едем?"]
const COMMANDS := [[0.12, "!рация "], [0.20, "!голос "], [0.04, "!груз"], [0.04, "!дпс"]]
const SUMS: Array[float] = [50.0, 100.0, 200.0, 500.0]
const DONATION_SHARE := 0.01
const PAUSE_S := Vector2(1.5, 5.0)

var _wait := 2.0


func poll(delta: float) -> Array[Dictionary]:
	_wait -= delta
	if _wait > 0.0:
		return []
	_wait = randf_range(PAUSE_S.x, PAUSE_S.y)
	var author := randi() % NAMES.size()
	var line := {"id": "imitation-%d" % author, "name": NAMES[author], "text": CHATTER.pick_random(), "kind": "text", "amount": 0.0, "currency": "RUB"}
	var roll := randf()
	if roll < DONATION_SHARE:
		line.kind = "donation"
		line.amount = SUMS.pick_random()
		return [line]
	roll -= DONATION_SHARE
	for command: Array in COMMANDS:
		if roll < command[0]:
			line.text = command[1]
			if command[1] == "!рация ":
				line.text += RADIO.pick_random()
			elif command[1] == "!голос ":
				line.text += str(randi_range(1, ViewerVote.CHOICES))
			break
		roll -= command[0]
	return [line]


func status() -> String:
	return "Имитация чата в эфире"
