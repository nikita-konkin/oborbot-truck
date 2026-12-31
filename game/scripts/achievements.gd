class_name Achievements
extends RefCounted

signal medal_unlocked(id: String, title: String, desc: String)

const MEDALS: Array[Dictionary] = [
	{"id": "big_trouble", "title": "«Жопа всему будет, прям большая»", "desc": "Пережить метель или разогнаться > 100 км/ч по льду"},
	{"id": "brake_test", "title": "«Тест тормозов на заглушенном двигателе»", "desc": "Остаться без топлива и вызвать подвоз по рации H"},
	{"id": "kaspersky_2033", "title": "«Антивирус Касперского 2033»", "desc": "Купить легендарный бесполезный антивирус за 5 000 ₽"},
	{"id": "contraband_diploma", "title": "«Диплом Института Завоза Говна»", "desc": "Успешно доставить серый груз по кольцу"},
	{"id": "king_of_bay", "title": "«Король Невской губы»", "desc": "Занять 1-е место в сводке Мэрии 18:00"},
	{"id": "rose_postcards", "title": "«Открытки с розами»", "desc": "Проехать «Филиал ада» и смахнуть открытки дворниками P"},
	{"id": "brotherhood", "title": "«Своих не бросаем»", "desc": "Выручить коллегу 4 ТК или бота-доставщика на дороге"},
	{"id": "air_horn", "title": "«Мясо с багами — сигнал на всю губу»", "desc": "Посигналить советским клаксоном (Q / K)"},
	{"id": "lights_behind_the_gate", "title": "«Огни за шлагбаумом»", "desc": "Решить судьбу Оборбота у КПП «Лахта»"},
	{"id": "hands_off", "title": "«Смотри, мама, без рук»", "desc": "Проехать с грузом от 1 км и сдать его, ни разу не взяв руль у Оборбота"},
	{"id": "drift_king", "title": "«Токийский дрифт по-сестрорецки»", "desc": "Забрать серию дрифта от 1 500 очков без удара"},
	{"id": "white_hat", "title": "«Белый хакер (нечаянно)»", "desc": "Забанить 10 радио-скаммеров"},
	{"id": "world_edge", "title": "«Край света»", "desc": "Доехать до края карты и провалиться за неё"},
]

var unlocked: Array[String] = []


func _find_medal(id: String) -> Dictionary:
	for medal in MEDALS:
		if medal.id == id:
			return medal
	return {}


func unlock(id: String) -> bool:
	var medal := _find_medal(id)
	if medal.is_empty() or is_unlocked(id):
		return false
	unlocked.append(id)
	medal_unlocked.emit(id, medal.title, medal.desc)
	return true


func is_unlocked(id: String) -> bool:
	return id in unlocked


func unlocked_count() -> int:
	return unlocked.size()


func total_count() -> int:
	return MEDALS.size()


func to_save_dict() -> Dictionary:
	return {"unlocked": unlocked.duplicate()}


func from_save_dict(data: Dictionary) -> void:
	unlocked.clear()
	if data.get("unlocked") is Array:
		for id in data.unlocked:
			if id is String and not is_unlocked(id) and not _find_medal(id).is_empty():
				unlocked.append(id)
