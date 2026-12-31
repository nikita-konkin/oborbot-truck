extends RefCounted
## Каталог сменных агрегатов и оборудования ГСК.

const LEGACY := {"studded_tires":"wheels", "heavy_winch":"heavy_winch", "aux_tank":"aux_tank", "roof_lightbar":"roof_lightbar", "dflash_turbo":"dflash_turbo"}
const NAMES := {
	"engine":"Двигатель", "gearbox":"Трансмиссия", "suspension":"Подвеска", "brakes":"Тормоза",
	"wheels":"Колёса", "body":"Обвес", "paint":"Окраска", "roof_lightbar":"Оптика",
	"heavy_winch":"Лебёдка", "aux_tank":"Запас хода", "dflash_turbo":"Форсаж"
}
const ITEMS := {
	"engine":[["Форсировка М-1", 2100, "Тяга +15%"], ["Спорт М-2", 4600, "Тяга +30%"]],
	"gearbox":[["Тяговый редуктор", 1600, "Тяга +20%  /  скорость −10%"], ["Магистральный", 2900, "Скорость +18%  /  тяга −8%"]],
	"suspension":[["Грузовая", 1400, "Клиренс +7 см  /  жёсткость и демпфирование +20%"], ["Спортивная", 2700, "Клиренс −5 см  /  жёсткость и демпфирование +35%"]],
	"brakes":[["Усиленные", 1200, "Тормозное усилие +20%"], ["Пневмо ПТ-4", 2500, "Тормозное усилие +40%"]],
	"wheels":[["Шипы «Север»", 2400, "Лучше сцепление на снегу и льду"], ["Цепи «Арктика»", 3200, "Для глубокого снега и льда. Скорость −10%"]],
	"body":[["Защита бампера", 950, "Передняя дуга: урон кузову −20%, грузу −15%"], ["Экспедиционный", 2100, "Силовой обвес: урон кузову −40%, грузу −30%"]],
	"roof_lightbar":[["Люстра ДС-135", 1900, "Дальний свет до 135 м  /  клавиша F"]],
	"heavy_winch":[["ЛТ-55", 2800, "Тяга троса +45%  /  зацеп до 55 м"]],
	"aux_tank":[["Полярный резерв", 2600, "Экономия топлива или утепление батареи в метель"]],
	"dflash_turbo":[["DFlash", 3400, "Ускорение по Shift с контролем нагрева"]]
}

const AUX_RECOVERY := 0.025
const AUX_COLD := 0.5
const TRIKE_LIFT := 0.5

static func ratios(installed: Dictionary, index := 0) -> Dictionary:
	var gearbox := clampi(int(installed.get("gearbox", 0)), 0, 2)
	var engine := clampi(int(installed.get("engine", 0)), 0, 2)
	var suspension := clampi(int(installed.get("suspension", 0)), 0, 2)
	var brakes := clampi(int(installed.get("brakes", 0)), 0, 2)
	var wheels := clampi(int(installed.get("wheels", 0)), 0, 2)
	var body := clampi(int(installed.get("body", 0)), 0, 2)
	var aux := int(installed.get("aux_tank", 0)) > 0
	return {
		"pull": (1.0 + 0.15 * engine) * [1.0, 1.20, 0.92][gearbox],
		"speed": [1.0, 0.90, 1.18][gearbox] * (0.90 if wheels == 2 else 1.0),
		"brakes": 1.0 + 0.20 * brakes,
		"springs": [1.0, 1.20, 1.35][suspension],
		"lift": [0.0, 0.07, -0.05][suspension] * (TRIKE_LIFT if index == 1 else 1.0),
		"hull": [1.0, 0.80, 0.60][body],
		"cargo": [1.0, 0.85, 0.70][body],
		"grip": [1.0, 1.32, 1.55][wheels],
		"bite": [1.0, 1.18, 1.30][wheels],
		"recovery": AUX_RECOVERY if aux else 0.0,
		"cold": AUX_COLD if aux else 1.0
	}

static func valid(slot: String, variant: int) -> bool:
	return ITEMS.has(slot) and variant >= 0 and variant <= ITEMS[slot].size()

static func title(slot: String, variant: int) -> String:
	return "Заводская комплектация" if variant == 0 else ITEMS[slot][variant - 1][0]

static func price(slot: String, variant: int) -> int:
	return 0 if variant == 0 else ITEMS[slot][variant - 1][1]