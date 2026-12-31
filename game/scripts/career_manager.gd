class_name CareerManager
extends Node
## Session state for dispatch, the municipal transit quota and the garage.

signal contract_accepted(contract: Dictionary)
signal contract_loaded(contract: Dictionary, cargo_kind: String, weight_kg: float)
signal zsd_toll_charged(fee: int, tier: String)
signal contract_completed(contract: Dictionary, payout: int, rating_gain: float)
signal contract_abandoned(contract: Dictionary)
signal contract_expired(contract: Dictionary)
signal rival_race_finished(contract: Dictionary, player_won: bool, rival_name: String)
signal daily_tally_announced(rank: int, zsd_status: String, summary: String)
signal vehicle_purchased(index: int, price: int)
signal vehicle_repaired(cost: int)
signal upgrade_purchased(id: String, price: int)
signal leader_dethroned(id: String)
signal oborbot_learned()

const PERK_REP_THRESHOLD := 20
const HOSTILE_REP := -20
const WORN_HULL_PCT := 50.0
const WRECK_PULL := 0.6
const START_RATING := 0.740
const RATING_CEILING := 1.05
const RIVAL_DAILY_RATING := 0.012
const RIVAL_GROWTH_DAYS := 6
const HAUL_RATING := 0.001
const HAUL_RATING_CAP := 0.012
const RIVAL_DAILY_DELIVERIES := [3, 2, 2, 1]
const HUB_XZ := {
	"arfa": Vector2(753.9, -2154.21),
	"chernaya_rechka": Vector2(3352.59, -2568.11),
	"pesochny": Vector2(3565.38, -706.72),
	"sertolovo": Vector2(4061.68, -1508.8),
	"sestroretsk_garage": Vector2(0.0, 0.0),
	"sestroretsk_azs": Vector2(83.2, 133.6),
	"gsk_u_deda": Vector2(-782.5, -1903.6),
	"zelenogorsk": Vector2(-4328.6, -3339.6),
	"dam_dps_post": Vector2(-978.9, 2194.5),
	"kronstadt": Vector2(-3263.1, 3339.6),
	"bronka": Vector2(-4944.6, 5911.1),
	"peterhof": Vector2(-949.0, 7213.5),
	"kpp_lakhta": Vector2(2113.3, 3319.4),
	"kpp_strelna": Vector2(1331.9, 8081.8),
	"crystal_island": Vector2(-5427.4, 2237.5),
}
const STOP_SPEED_KMH := 15.0
const ZONE_RADIUS_M := 32.0
const VEHICLE_PRICES := [
	0, 3200, 6800, 12500, 18500, 5400, 8900,
	4100, 6200, 11700, 8050, 7100, 9500, 10600, 15500, 14200, 32000, 16800, 17200, 29800,
	5700, 7400,
]
# Same order as VEHICLE_PRICES. Zero marks a tractor, which carries cargo only in a trailer.
const PAYLOAD_KG := [
	6000, 500, 5000, 6000, 0, 1000, 1400,
	4000, 6000, 3500, 5000, 900, 2000, 5000, 10000, 8000, 0, 15000, 0, 0,
	4500, 4500,
]
# The American grandfather sells his only truck after the fourth race.
const AD_MODEL := 21
const AD_RACES := 4
const AD_DEPOT := "gsk_u_deda"
const DELIVERY := {"hull": 100.0, "tires": 100.0}
const AD_TEXT := "Продам Chevrolet COE 1941 года. Один хозяин. Пробег в милях, поэтому маленький. Ржавчина родная. Что возил в будке, не спрашивать."
const TRAILER_KG := 20000
const SPEED_TIERS := [[0.35, 0.60], [0.15, 0.40], [0.0, 0.25]]
const ANTISCAM_SITE := "bronka"
const UPGRADES: Array[Dictionary] = [
	{"id": "studded_tires", "title": "Шипы и цепи «ГСК У Деда»", "desc": "+35% сцепления на льду и в сугробах, меньше износ шин", "price": 2400},
	{"id": "heavy_winch", "title": "Усиленная лебёдка 55 м", "desc": "+45% тяги троса и дальность зацепа 55 м", "price": 2800},
	{"id": "aux_tank", "title": "Доп. бак / утепление батареи", "desc": "−50% потери заряда EV в метель и экономия топлива", "price": 2600},
	{"id": "roof_lightbar", "title": "Люстра дальнего света", "desc": "Мощная балка на крышу — пробивает метель на 135 м", "price": 1900},
	{"id": "dflash_turbo", "title": "DFlash-турбина (Shift)", "desc": "+52% тяги по кнопке Shift с контролем нагрева", "price": 3400},
	{"id": "ram_8gb", "title": "Планка +8 ГБ RAM для Оборбота", "desc": "Снижает порог глюка Q4 до 5% и бережёт токены", "price": 2900},
	{"id": "autopilot", "title": "Автопилот «Сам себе шофёр»", "desc": "0 — ехать по маршруту с заправками. Расход токенов выше, на Q4 возможны ошибки. F на карте — быстрая поездка в населённый пункт без заказа", "price": 18000},
	{"id": "vr_optics", "title": "Оптика для VR-шлема", "desc": "Колесо от первого лица приближает вчетверо: посты, метки и номера видно издалека. Без надетого шлема зума нет", "price": 4200},
	{"id": "kaspersky_2033", "title": "Антивирус Касперского 2033", "desc": "Ничего не делает, зато даёт золотую медаль Оборбота", "price": 5000},
	{"id": "antiscam", "title": "Антискамер Радиотехника", "desc": "Пеленг вместо удачи 50 на 50: при звонке скаммера открывает мини-игру-пеленг", "price": 2200, "site": ANTISCAM_SITE},
	{"id": "gnss_filter", "title": "GPS/ГЛОНАСС усилитель-фильтр", "desc": "Никитин фильтр от помех: маршрут на карте не глючит и не пропадает, глушилки не слепят Оборбота", "price": 2400, "site": ANTISCAM_SITE},
]
const INITIAL_RIVALS: Array[Dictionary] = [
	{"id": "sharynin", "driver": "Дмитрий Шарынин", "company": "ТК «И-Инвестиция»", "rating": 0.961, "deliveries": 14, "is_player": false},
	{"id": "karpyza", "driver": "Максим Карпыза", "company": "ТК «Дорама-Экспресс»", "rating": 0.890, "deliveries": 11, "is_player": false},
	{"id": "konkin", "driver": "Никита Конкин", "company": "Радиотехник · ТК «Бэкап-Транс»", "rating": 0.840, "deliveries": 9, "is_player": false},
	{"id": "galina", "driver": "Прекрасная Галина", "company": "ТК «Аврора-Транс»", "rating": 0.780, "deliveries": 7, "is_player": false},
]
const CONTRACTS: Array[Dictionary] = [
	{
		"id": "c_arfa", "title": "Лесная эстрада · колонки для концерта",
		"from_poi": "sertolovo", "to_poi": "arfa",
		"reward": 2900, "rating_gain": 0.04, "weight_kg": 320,
		"cargo_kind": "crates", "fragile": true, "repeatable": true,
		"night_bonus_pct": 0.15, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_pesochny", "title": "Зимняя смена · резина для «скорых»",
		"from_poi": "sestroretsk_garage", "to_poi": "pesochny",
		"reward": 3100, "rating_gain": 0.045, "weight_kg": 1200,
		"cargo_kind": "tires", "fragile": false, "repeatable": true,
		"night_bonus_pct": 0.15, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_sertolovo", "title": "Из Сертолово · запасные блоки связи",
		"from_poi": "sertolovo", "to_poi": "sestroretsk_garage",
		"reward": 2700, "rating_gain": 0.04, "weight_kg": 350,
		"cargo_kind": "servers", "fragile": true, "repeatable": true,
		"night_bonus_pct": 0.15, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_azs_night", "title": "Ночной завоз на АЗС №14",
		"from_poi": "sestroretsk_garage", "to_poi": "sestroretsk_azs",
		"reward": 950, "rating_gain": 0.025, "weight_kg": 600,
		"cargo_kind": "crates", "fragile": false,
		"night_bonus_pct": 0.20, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_kpp_lakhta", "title": "Срочный груз к шлюзу КПП Лахта",
		"from_poi": "sestroretsk_azs", "to_poi": "kpp_lakhta",
		"reward": 2400, "rating_gain": 0.045, "weight_kg": 1800,
		"cargo_kind": "parts", "fragile": false,
		"night_bonus_pct": 0.20, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_sanya_lab", "title": "Хрупкий заказ от Сани из лаборатории",
		"from_poi": "sestroretsk_azs", "to_poi": "zelenogorsk",
		"reward": 3300, "rating_gain": 0.0, "weight_kg": 500,
		"cargo_kind": "parts", "fragile": true, "client_id": "sanya", "repeatable": true,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_alexey_electronics", "title": "Электроника Алексея для Кронштадта",
		"from_poi": "gsk_u_deda", "to_poi": "kronstadt",
		"reward": 4400, "rating_gain": 0.0, "weight_kg": 700,
		"cargo_kind": "parts", "fragile": true, "client_id": "alexey", "repeatable": true,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_dam_dps", "title": "Реле связи на Пост ДПС дамбы",
		"from_poi": "sestroretsk_garage", "to_poi": "dam_dps_post",
		"reward": 2900, "rating_gain": 0.055, "weight_kg": 1400,
		"cargo_kind": "servers", "fragile": true,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.15,
	},
	{
		"id": "c_zelenogorsk", "title": "Дорамы для базы Максима (Зеленогорск)",
		"from_poi": "sestroretsk_garage", "to_poi": "zelenogorsk",
		"reward": 3600, "rating_gain": 0.065, "weight_kg": 2200,
		"cargo_kind": "crates", "fragile": false,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.0,
	},
	{
		"id": "c_kronstadt", "title": "Вентиляторы Дмитрию (Кронштадт)",
		"from_poi": "sestroretsk_garage", "to_poi": "kronstadt",
		"reward": 4400, "rating_gain": 0.075, "weight_kg": 2600,
		"cargo_kind": "parts", "fragile": false,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.15,
	},
	{
		"id": "c_bronka_servers", "title": "Радиореле и серверы Никите (Бронка)",
		"from_poi": "kronstadt", "to_poi": "bronka",
		"reward": 5200, "rating_gain": 0.085, "weight_kg": 3400,
		"cargo_kind": "servers", "fragile": true,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.15,
	},
	{
		"id": "c_el000007", "title": "Ёлки для гарнизона · мыс Риф",
		"from_poi": "sestroretsk_garage", "to_poi": "crystal_island",
		"reward": 9500, "rating_gain": 0.120, "weight_kg": 4200,
		"cargo_kind": "trees", "fragile": true,
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.15,
	},
]

const HUBS := [
	"pesochny", "sertolovo", "chernaya_rechka", "arfa",
	"sestroretsk_garage", "sestroretsk_azs", "gsk_u_deda", "zelenogorsk",
	"dam_dps_post", "kronstadt", "bronka", "peterhof", "kpp_lakhta",
	"kpp_strelna", "crystal_island",
]
const FREIGHT := {
	"flatbed": "Генератор на платформе",
	"lowboy": "Трансформатор на трале",
	"reefer": "Замороженные продукты в рефрижераторе",
	"container": "Контейнер из порта Бронка",
	"tanker": "Топливо в цистерне",
	"logs": "Лес на лесовозе",
}
const JOB_TYPES := ["contraband", "urgent", "trailer", "race", "normal", "parcel", "heavy"]
var generated_contracts: Array[Dictionary] = []
var _gen_seq: int = 1
var contract_time_left: float = 0.0
var rival_eta_left: float = 0.0
var contraband_confiscated: bool = false

var rivals: Array[Dictionary] = INITIAL_RIVALS.duplicate(true)
var player_rating: float = START_RATING
var road_distance: Callable = Callable()
var player_deliveries: int = 0
var hauled := {}
var zsd_pass_tier: String = "CLOSED"
var day_number: int = 1
var _last_tally_day: int = 0
var _previous_hour: float = 0.0
var _elapsed: float = 0.0

var _zsd_toll_cooldown: float = 0.0
var zsd_crossing_active: bool = false
var zsd_entry_gate: int = -1
var contract_stage: String = "NONE"
var crossed_open_ice: bool = false
var active_contract: Dictionary = {}
var cargo_integrity: float = 100.0
var completed_ids: Array[String] = []
var unlocked_vehicles: Array[int] = [0]
const Parts := preload("res://scripts/parts.gd")
const Paint := preload("res://scripts/paint.gd")
var tuning_vehicle := 0
var _equipment := {}
var _stock := {}
var owned_upgrades: Array[String] = []
var oborbot_km := 0.0
var hull_health_pct: float = 100.0
var tire_health_pct: float = 100.0

const TOW_KM := 20.0
const DEFAULT_DEPOT := "sestroretsk_garage"
const FULL_TANK_PCT := 100.0
const RESALE_RATE := 0.6
var vehicles: Dictionary = {}
var ad_open := false
var active_id: String = "0"
var _vehicle_seq: int = 1


func _init() -> void:
	vehicles["0"] = {
		"model": 0, "depot": DEFAULT_DEPOT, "km": 0.0,
		"fuel": -1.0, "hull": 100.0, "tires": 100.0,
	}


func update_clock(hour: float, delta: float) -> void:
	if contract_stage == "DELIVERY":
		contract_time_left = maxf(0.0, contract_time_left - delta)
		rival_eta_left = maxf(0.0, rival_eta_left - delta)
		if active_contract.get("time_limit_s", 0.0) > 0.0 and contract_time_left <= 0.0:
			var expired := active_contract
			abandon_contract()
			contract_expired.emit(expired)
	# Anchor each oscillation to its starting score so frame rate cannot cause drift.
	_zsd_toll_cooldown = maxf(0.0, _zsd_toll_cooldown - delta)
	_elapsed += delta
	var growth := RIVAL_DAILY_RATING * mini(day_number - 1, RIVAL_GROWTH_DAYS)
	for i in rivals.size():
		var offset := 0.006 * sin(_elapsed * (0.017 + i * 0.005))
		var trips := int(hauled.get(rivals[i].id, 0))
		rivals[i].rating = float(INITIAL_RIVALS[i].rating) + growth + offset + minf(HAUL_RATING_CAP, trips * HAUL_RATING)
		rivals[i].deliveries = int(INITIAL_RIVALS[i].deliveries) + (day_number - 1) * int(RIVAL_DAILY_DELIVERIES[i]) + trips

	if hour < _previous_hour:
		day_number += 1
	_previous_hour = hour
	if hour >= 18.0 and _last_tally_day != day_number:
		# A manual check earlier in the day must not suppress the 18:00 report.
		_last_tally_day = day_number
		run_daily_tally()


func get_standings() -> Array[Dictionary]:
	var rows: Array[Dictionary] = rivals.duplicate(true)
	rows.append({
		"id": "player", "driver": "Михаил Б.", "company": "ИП «Миха + Оборбот»",
		"rating": player_rating, "deliveries": player_deliveries, "is_player": true,
	})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.rating > b.rating)
	return rows


func get_player_rank() -> int:
	# O(N) rank computation without copying or sorting standings on every HUD redraw.
	var rank := 1
	for r in rivals:
		if float(r.rating) > player_rating:
			rank += 1
	return rank


func rating_gain(nominal: float) -> float:
	return nominal * clampf((RATING_CEILING - player_rating) / (RATING_CEILING - START_RATING), 0.1, 1.0)


func earn_rating(nominal: float) -> float:
	var gain := rating_gain(nominal)
	player_rating += gain
	return gain


func run_daily_tally() -> void:
	var rank := get_player_rank()
	var before := zsd_pass_tier
	match rank:
		1:
			zsd_pass_tier = "FREE"
		2, 3:
			zsd_pass_tier = "PAID_500"
		_:
			zsd_pass_tier = "CLOSED"
	var summary := "Сводка Мэрии 18:00 · Место %d из 5 · %s" % [rank, zsd_pass_label()]
	daily_tally_announced.emit(rank, zsd_pass_tier, summary)
	if rank == 1 and before != "FREE":
		var leader := rivals[0]
		for rival in rivals:
			if float(rival.rating) > float(leader.rating):
				leader = rival
		leader_dethroned.emit(String(leader.id))


func can_use_zsd() -> bool:
	return zsd_pass_tier != "CLOSED"


func try_pass_zsd_gate(economy: EconomyState, gate_index: int = -1) -> Dictionary:
	match zsd_pass_tier:
		"FREE":
			return {"allowed": true, "fee": 0, "reason": "Пропуск Топ-1 (бесплатно)"}
		"PAID_500":
			if zsd_crossing_active:
				var exiting := (gate_index >= 0 and zsd_entry_gate >= 0 and gate_index != zsd_entry_gate)
				return {"allowed": true, "fee": 0, "reason": "Выезд с эстакады ЗСД (оплачено)" if exiting else "Проезд уже оплачен"}
			if _zsd_toll_cooldown > 0.0:
				return {"allowed": true, "fee": 0, "reason": "Проезд уже оплачен"}
			if economy == null or economy.rubles < 500.0:
				return {"allowed": false, "fee": 500, "reason": "Недостаточно рублей для проезда (нужно 500 ₽)"}
			economy.rubles -= 500.0
			zsd_crossing_active = true
			zsd_entry_gate = gate_index
			_zsd_toll_cooldown = 30.0
			zsd_toll_charged.emit(500, zsd_pass_tier)
			return {"allowed": true, "fee": 500, "reason": "Оплачен проезд по ЗСД (−500 ₽)"}
		_:
			return {"allowed": false, "fee": 0, "reason": "ЗСД закрыт — попади в Топ-3 к сводке Мэрии 18:00"}


func finish_zsd_crossing() -> void:
	zsd_crossing_active = false
	zsd_entry_gate = -1


func zsd_pass_label() -> String:
	match zsd_pass_tier:
		"FREE":
			return "ЗСД: БЕСПЛАТНО (Топ-1)"
		"PAID_500":
			return "ЗСД: ПРОПУСК 500 ₽ (Топ-3)"
		_:
			return "ЗСД: ЗАКРЫТ (нужен Топ-3)"


func refresh_exchange(count: int = 7) -> void:
	generated_contracts.assign(taken_contracts())
	var types := JOB_TYPES.duplicate()
	for i in count - generated_contracts.size():
		if i % types.size() == 0:
			types.shuffle()
			# A parcel fits any vehicle, so every board starts with one.
			types.erase("parcel")
			types.push_front("parcel")
		generated_contracts.append(_generate_job(types[i % types.size()]))


func offer_viewer_job(title: String) -> bool:
	if active_contract.get("viewer", false) or generated_contracts.any(func(job: Dictionary) -> bool: return job.get("viewer", false)):
		return false
	if generated_contracts.is_empty():
		refresh_exchange()
	var job := _generate_job("normal")
	job.title = title
	job.viewer = true
	generated_contracts.append(job)
	return true


func _generate_job(kind: String) -> Dictionary:
	var origin := randi_range(0, HUBS.size() - 1)
	var destination := (origin + randi_range(1, HUBS.size() - 1)) % HUBS.size()
	var cargo := ["crates", "parts", "servers"].pick_random() as String
	var title := String({"crates": "Запасы для базы", "parts": "Запчасти для ГСК", "servers": "Серверы связи"}[cargo])
	var reward := randi_range(18, 54) * 100
	var weight := randi_range(6, 40) * 100
	var rival_id := ""
	var trailer := "curtain"
	match kind:
		"parcel":
			title = ["Коробка лекарств", "Посылка с радиодеталями", "Термоконтейнер с анализами"].pick_random()
			weight = randi_range(3, 30) * 10
			reward = randi_range(15, 32) * 100
		"heavy":
			title = ["Станок для мастерской", "Бетонные блоки", "Трансформатор подстанции"].pick_random()
			cargo = "parts"
			weight = randi_range(45, 140) * 100
			reward = 2400 + roundi(weight * 0.5 / 100.0) * 100
		"contraband":
			title = ["7 243 приметы (серый груз)", "Дорамы без акциза", "Две полторашки «воды»"].pick_random()
			cargo = "crates"
			reward = roundi(reward * 1.65)
		"trailer":
			trailer = FREIGHT.keys().pick_random()
			title = FREIGHT[trailer]
			if trailer == "container":
				origin = HUBS.find("bronka")
				if destination == origin:
					destination = (origin + 1) % HUBS.size()
			cargo = "parts"
			weight = randi_range(95, 135) * 100
			reward = randi_range(75, 125) * 100
		"race":
			rival_id = ["karpyza", "sharynin"].pick_random()
	var from_id := String(HUBS[origin])
	var to_id := String(HUBS[destination])
	# Estimate fair minimum travel deadline from hub coordinates (never mathematically impossible!).
	var est_dist_m := _estimate_hub_distance_m(from_id, to_id)
	var min_time_s := shortest_deadline_s(from_id, to_id)
	var max_time_s := maxf(min_time_s + 90.0, est_dist_m / 12.0 + 140.0)
	var deadline_s := roundf(randf_range(min_time_s, max_time_s))
	var id := "exchange_%d" % _gen_seq
	_gen_seq += 1
	return {
		"id": id, "exchange_type": kind, "title": title, "from_poi": from_id, "to_poi": to_id,
		"reward": reward, "rating_gain": 0.075 if kind == "trailer" else 0.035,
		"weight_kg": weight, "cargo_kind": cargo, "fragile": cargo == "servers",
		"night_bonus_pct": 0.10, "ice_risk_bonus_pct": 0.15,
		"contraband": kind == "contraband", "requires_trailer": kind == "trailer", "trailer_kind": trailer,
		"time_limit_s": deadline_s if kind in ["urgent", "parcel"] else 0.0,
		"rival_race_id": rival_id, "rival_eta_s": deadline_s if kind == "race" else 0.0,
	}


func shortest_deadline_s(from_id: String, to_id: String) -> float:
	return maxf(180.0, _estimate_hub_distance_m(from_id, to_id) / 16.0 + 95.0)


func _estimate_hub_distance_m(from_id: String, to_id: String) -> float:
	if road_distance.is_valid():
		return float(road_distance.call(from_id, to_id))
	return (HUB_XZ[from_id] as Vector2).distance_to(HUB_XZ[to_id]) * 1.38


func rival_name(id: String) -> String:
	for rival in rivals:
		if rival.id == id:
			return rival.driver
	return id


func is_active_contraband() -> bool:
	return contract_stage == "DELIVERY" and active_contract.get("contraband", false) and not contraband_confiscated


func active_requires_trailer() -> bool:
	return active_contract.get("requires_trailer", false)


func confiscate_contraband_bonus() -> void:
	if is_active_contraband():
		contraband_confiscated = true


func available_contracts() -> Array[Dictionary]:
	var jobs: Array[Dictionary] = []
	for job in CONTRACTS:
		if job.id != active_contract.get("id", "") and (job.get("repeatable", false) or job.id not in completed_ids):
			jobs.append(job.duplicate())
	# Preserve the starter-only catalogue until dispatch opens or a job starts.
	var only_active: bool = generated_contracts.size() == 1 and generated_contracts[0].id == active_contract.get("id", "")
	if only_active or (generated_contracts.is_empty() and (jobs.size() < CONTRACTS.size() or _gen_seq > 1)):
		refresh_exchange()
	for job in generated_contracts:
		if job.id != active_contract.get("id", "") and not job.has("taken_by"):
			jobs.append(job.duplicate())
	return jobs


func taken_contracts() -> Array[Dictionary]:
	return generated_contracts.filter(func(job: Dictionary) -> bool: return job.has("taken_by"))


func take_order(id: String, carrier: String, status: String) -> void:
	for job in generated_contracts:
		if job.id == id:
			job.taken_by = carrier
			job.status = status


func release_order(id: String) -> void:
	for job in generated_contracts:
		if job.id == id:
			job.erase("taken_by")
			job.erase("status")


func finish_order(id: String) -> void:
	for job in taken_contracts():
		if job.id == id:
			hauled[job.taken_by] = int(hauled.get(job.taken_by, 0)) + 1
			_replace_offer(job)


func _replace_offer(job: Dictionary) -> void:
	for i in generated_contracts.size():
		if generated_contracts[i].id == job.id:
			generated_contracts[i] = _generate_job(job.exchange_type)
			break


static func capacity_kg(model: int, coupled: bool) -> int:
	return PAYLOAD_KG[model] if PAYLOAD_KG[model] > 0 else (TRAILER_KG if coupled else 0)


static func truck_class(model: int) -> String:
	var load_kg: int = PAYLOAD_KG[model]
	if load_kg == 0 or load_kg > 6000:
		return "Тяжёлый"
	return "Лёгкий" if load_kg <= 2000 else "Средний"


func fleet_budget(completed: int) -> int:
	var total := 0
	for mission in StoryDirector.MISSIONS.slice(completed):
		if not mission.has("truck_class"):
			continue
		var price := 0
		for model in VEHICLE_PRICES.size():
			if not refusal(mission, model, true).is_empty():
				continue
			if is_vehicle_unlocked(model):
				price = 0
				break
			if price == 0 or vehicle_price(model) < price:
				price = vehicle_price(model)
		total += price
	return total


func refusal(job: Dictionary, model: int, coupled: bool) -> String:
	if job.has("truck_class") and truck_class(model) != job.truck_class:
		return "Класс «%s» · %s · J → Гараж" % [job.truck_class, job.example]
	if job.get("requires_trailer", false) and not (PAYLOAD_KG[model] == 0 and coupled):
		return "Нужен тягач с прицепленным полуприцепом"
	var limit := capacity_kg(model, coupled)
	if limit == 0:
		return "Тягачу некуда положить груз, прицепи полуприцеп (T)"
	if float(job.get("weight_kg", 0.0)) > limit:
		return "Груз %d кг, а машина берёт до %d кг" % [job.weight_kg, limit]
	return ""


func speed_bonus() -> float:
	var limit := float(active_contract.get("time_limit_s", 0.0))
	if limit <= 0.0 or contract_time_left <= 0.0:
		return 0.0
	for tier: Array in SPEED_TIERS:
		if contract_time_left / limit > tier[0]:
			return tier[1]
	return 0.0


func accept_contract(id: String, karpyza_rep: int = 0) -> bool:
	if not active_contract.is_empty():
		return false
	for job in available_contracts():
		if job.id == id:
			active_contract = job
			if karpyza_rep <= HOSTILE_REP and job.get("exchange_type", "") == "normal":
				job.contested = true
				job.rival_race_id = "karpyza"
				job.rival_eta_s = shortest_deadline_s(job.from_poi, job.to_poi) * 1.15
			contract_time_left = job.get("time_limit_s", 0.0)
			rival_eta_left = job.get("rival_eta_s", 0.0)
			contract_stage = "PICKUP"
			crossed_open_ice = false
			cargo_integrity = 100.0
			contract_accepted.emit(job.duplicate())
			return true
	return false


func abandon_contract() -> void:
	if active_contract.is_empty():
		return
	var job := active_contract
	_clear_contract()
	contract_abandoned.emit(job)


func _clear_contract() -> void:
	contract_time_left = 0.0
	rival_eta_left = 0.0
	contraband_confiscated = false
	active_contract = {}
	contract_stage = "NONE"
	crossed_open_ice = false


func active_target_poi() -> String:
	if active_contract.is_empty():
		return ""
	return active_contract.from_poi if contract_stage == "PICKUP" else active_contract.to_poi


func check_delivery(truck_pos: Vector3, world: WorldBuilder, economy: EconomyState, speed_kmh: float = 0.0, surface: String = "ROAD") -> bool:
	return check_progress(truck_pos, speed_kmh, surface, world, economy) == "DELIVERED"


func check_progress(truck_pos: Vector3, speed_kmh: float, surface: String, world: WorldBuilder, economy: EconomyState, trailer_coupled: bool = false, karpyza_rep: int = 0) -> String:
	if active_contract.is_empty() or world == null or economy == null:
		return ""
	if contract_stage == "DELIVERY" and surface in ["OPEN_ICE", "THIN_ICE"]:
		crossed_open_ice = true
	var poi := active_target_poi()
	if absf(speed_kmh) >= STOP_SPEED_KMH or not world.pois.has(poi):
		return ""
	var target := world.poi_position(poi)
	var ground_y := world.sample_height(truck_pos.x, truck_pos.z)
	if absf(truck_pos.y - ground_y) > 4.0:
		return ""
	if Vector2(target.x - truck_pos.x, target.z - truck_pos.z).length() >= ZONE_RADIUS_M:
		return ""

	var job := active_contract
	if contract_stage == "PICKUP":
		if (active_requires_trailer() or PAYLOAD_KG[tuning_vehicle] == 0) and not trailer_coupled:
			return "NEED_TRAILER"
		if not refusal(job, tuning_vehicle, trailer_coupled).is_empty():
			return "TOO_HEAVY"
		contract_stage = "DELIVERY"
		contract_loaded.emit(job.duplicate(), String(job.get("cargo_kind", "crates")), float(job.get("weight_kg", 1000.0)))
		return "LOADED"
	if contract_stage != "DELIVERY":
		return ""
	if (active_requires_trailer() or PAYLOAD_KG[tuning_vehicle] == 0) and not trailer_coupled:
		return "NEED_TRAILER"
	var base := float(job.reward) * (0.5 + 0.5 * cargo_integrity / 100.0)
	job.cargo_integrity = cargo_integrity
	var bonus := float(job.night_bonus_pct) if economy.is_night_tariff() else 0.0
	if crossed_open_ice:
		bonus += float(job.ice_risk_bonus_pct)
	job.speed_bonus_pct = speed_bonus()
	job.time_used_s = float(job.get("time_limit_s", 0.0)) - contract_time_left
	bonus += job.speed_bonus_pct
	var rival_id := String(job.get("rival_race_id", ""))
	var won := rival_eta_left > 0.0
	if not rival_id.is_empty() and won:
		bonus += 0.45 + race_bonus_mult(karpyza_rep)
	var payout := int((base + base * bonus) * (0.6 if contraband_confiscated else 1.0) * (0.5 if job.get("contested", false) and not won else 1.0))
	var gain := earn_rating(float(job.rating_gain))
	economy.rubles += payout
	player_deliveries += 1
	if String(job.id).begins_with("exchange_"):
		# Retire only the delivered offer. A manual refresh may already have replaced it.
		if generated_contracts.is_empty():
			refresh_exchange()
		_replace_offer(job)
	else:
		if not job.get("repeatable", false):
			completed_ids.append(job.id)
	_clear_contract()
	if not rival_id.is_empty():
		rival_race_finished.emit(job, won, rival_name(rival_id))
	contract_completed.emit(job, payout, gain)
	return "DELIVERED"


func hull_pull() -> float:
	return lerpf(WRECK_PULL, 1.0, clampf(hull_health_pct / WORN_HULL_PCT, 0.0, 1.0))


func apply_wear_and_impact(delta: float, speed_kmh: float, surface: String, hard_jolt: float) -> void:
	var distance_km := absf(speed_kmh) * delta / 3600.0
	var rough := surface in ["FOREST_TRAIL", "SNOWDRIFT", "THIN_ICE"]
	var wear_per_km := 1.2 if rough else 0.35
	wear_per_km += maxf(0.0, absf(speed_kmh) - 70.0) * 0.015
	if has_upgrade("studded_tires"):
		wear_per_km *= 0.70
	tire_health_pct = clampf(tire_health_pct - distance_km * wear_per_km, 10.0, 100.0)
	if hard_jolt > 9.0:
		var damage := hard_jolt - 9.0
		var guard := Parts.ratios(fitted())
		hull_health_pct = maxf(0.0, hull_health_pct - damage * guard.hull)
		if contract_stage == "DELIVERY" and not active_contract.is_empty():
			var multiplier := 2.4 if active_contract.get("fragile", false) else 1.5
			cargo_integrity = maxf(0.0, cargo_integrity - damage * multiplier * guard.cargo)


func is_vehicle_unlocked(index: int) -> bool:
	return index in unlocked_vehicles


func vehicle_price(index: int) -> int:
	if index < 0 or index >= VEHICLE_PRICES.size():
		return -1
	return VEHICLE_PRICES[index]


func advertised() -> bool:
	return ad_open and not is_vehicle_unlocked(AD_MODEL)


func post_ad(races: int) -> bool:
	var fresh := races >= AD_RACES and not ad_open
	ad_open = races >= AD_RACES
	return fresh and advertised()


func buy_vehicle(index: int, economy: EconomyState) -> bool:
	var price := vehicle_price(index)
	if price < 0 or is_vehicle_unlocked(index) or economy == null or economy.rubles < price:
		return false
	return not acquire(index, DEFAULT_DEPOT, economy).is_empty()


func acquire(model: int, depot: String, economy: EconomyState, nickname := "", kit := {}) -> String:
	if model <= 0 or model >= VEHICLE_PRICES.size() or economy == null:
		return ""
	if model == AD_MODEL and not (nickname.is_empty() and advertised() and depot == AD_DEPOT):
		return ""
	var price := vehicle_price(model) if nickname.is_empty() else 0
	if economy.rubles < price:
		return ""
	economy.rubles -= price
	if model not in unlocked_vehicles:
		unlocked_vehicles.append(model)
	var id := str(_vehicle_seq)
	_vehicle_seq += 1
	vehicles[id] = {
		"model": model,
		"depot": depot if not depot.is_empty() else DEFAULT_DEPOT,
		"km": 0.0,
		"fuel": -1.0,
		"hull": DELIVERY.hull,
		"tires": DELIVERY.tires,
	}
	if not nickname.is_empty():
		vehicles[id].nickname = nickname
		_coat("@" + id, Paint.read(kit.get("paint")))
		_record("@" + id, "roof_lightbar", int(kit.get("roof_lightbar", 0)))
	vehicle_purchased.emit(model, price)
	return id


func activate(id: String) -> void:
	if not vehicles.has(id) or id == active_id:
		return
	_store_active_wear()
	active_id = id
	tuning_vehicle = int(vehicles[id].model)
	hull_health_pct = clampf(float(vehicles[id].hull), 0.0, 100.0)
	tire_health_pct = clampf(float(vehicles[id].tires), 10.0, 100.0)
	if float(vehicles[id].fuel) < 0.0:
		vehicles[id].fuel = FULL_TANK_PCT


func sell(id: String, economy: EconomyState) -> bool:
	if not vehicles.has(id) or id == "0" or id == active_id or economy == null:
		return false
	economy.rubles += resale(id)
	var model := int(vehicles[id].model)
	vehicles.erase(id)
	_equipment.erase("@" + id)
	_stock.erase("@" + id)
	if not vehicles.values().any(func(car): return car.model == model):
		unlocked_vehicles.erase(model)
	return true


func resale(id: String) -> int:
	if not vehicles.has(id) or id == "0":
		return 0
	var rec: Dictionary = vehicles[id]
	var base := vehicle_price(int(rec.model))
	if base <= 0:
		return 0
	var condition := clampf((float(rec.hull) + float(rec.tires)) / 200.0, 0.0, 1.0)
	return roundi(base * RESALE_RATE * condition)


func _store_active_wear() -> void:
	if vehicles.has(active_id):
		vehicles[active_id].hull = hull_health_pct
		vehicles[active_id].tires = tire_health_pct


func _valid_instance(rec: Variant) -> bool:
	if not rec is Dictionary or not rec.has_all(["model", "depot", "km", "fuel", "hull", "tires"]):
		return false
	var model := int(_number(rec.model, -1.0))
	return model >= 0 and model < VEHICLE_PRICES.size() and rec.depot is String


func _sanitize_instance(rec: Dictionary) -> Dictionary:
	var fuel := _number(rec.get("fuel"), -1.0)
	if fuel < 0.0:
		fuel = -1.0
	else:
		fuel = clampf(fuel, 0.0, FULL_TANK_PCT)
	return {
		"model": clampi(int(_number(rec.get("model"), -1.0)), 0, VEHICLE_PRICES.size() - 1),
		"depot": str(rec.get("depot", DEFAULT_DEPOT)),
		"nickname": str(rec.get("nickname", "")),
		"km": maxf(0.0, _number(rec.get("km"), 0.0)),
		"fuel": fuel,
		"hull": clampf(_number(rec.get("hull"), 100.0), 0.0, 100.0),
		"tires": clampf(_number(rec.get("tires"), 100.0), 10.0, 100.0),
	}


func _migrate_vehicles(data: Dictionary) -> void:
	vehicles.clear()
	vehicles["0"] = {
		"model": 0,
		"depot": DEFAULT_DEPOT,
		"km": 0.0,
		"fuel": -1.0,
		"hull": clampf(_number(data.get("hull_health_pct"), 100.0), 0.0, 100.0),
		"tires": clampf(_number(data.get("tire_health_pct"), 100.0), 10.0, 100.0),
	}
	_vehicle_seq = 1
	for value in unlocked_vehicles:
		var model := int(value)
		if model == 0:
			continue
		var id := str(_vehicle_seq)
		_vehicle_seq += 1
		vehicles[id] = {
			"model": model,
			"depot": DEFAULT_DEPOT,
			"km": 0.0,
			"fuel": -1.0,
			"hull": 100.0,
			"tires": 100.0,
		}


func _load_vehicles(data: Dictionary) -> void:
	vehicles.clear()
	var saved: Variant = data.get("vehicles")
	if saved is Dictionary:
		var max_id := 0
		for id in saved:
			if not str(id).is_valid_int() or int(id) < 0 or not _valid_instance(saved[id]) or (str(id) == "0") != (saved[id].model == 0):
				continue
			vehicles[str(id)] = _sanitize_instance(saved[id])
			if str(id).is_valid_int():
				max_id = maxi(max_id, int(str(id)))
		if not vehicles.has("0"):
			vehicles["0"] = {
				"model": 0, "depot": DEFAULT_DEPOT, "km": 0.0,
				"fuel": -1.0, "hull": 100.0, "tires": 100.0,
			}
		_vehicle_seq = maxi(maxi(1, int(_number(data.get("vehicle_seq"), 1.0))), max_id + 1)
	else:
		_migrate_vehicles(data)
	unlocked_vehicles.assign(unlocked_vehicles.filter(func(model): return vehicles.values().any(func(car): return car.model == model)))
	for car in vehicles.values():
		if car.model not in unlocked_vehicles:
			unlocked_vehicles.append(car.model)
	var aid := str(data.get("active_id", "0"))
	active_id = aid if vehicles.has(aid) else "0"


func fuel_discount_mult(sharynin_rep: int = 0) -> float:
	return 0.85 if sharynin_rep >= PERK_REP_THRESHOLD else 1.0


func race_bonus_mult(karpyza_rep: int = 0) -> float:
	return 0.15 if karpyza_rep >= PERK_REP_THRESHOLD else 0.0


func has_rf_antijammer() -> bool:
	return has_upgrade("gnss_filter")


func service_mult(galina_rep: int = 0) -> float:
	if galina_rep >= PERK_REP_THRESHOLD:
		return 0.8
	return 1.25 if galina_rep <= HOSTILE_REP else 1.0


func repair_cost(galina_rep: int = 0) -> int:
	var cost := (100.0 - hull_health_pct) * 18.0 + (100.0 - tire_health_pct) * 10.0
	return ceili(cost * service_mult(galina_rep))


func repair_vehicle(economy: EconomyState, galina_rep: int = 0) -> bool:
	var cost := repair_cost(galina_rep)
	if cost <= 0 or economy == null or economy.rubles < cost:
		return false
	economy.rubles -= cost
	hull_health_pct = 100.0
	tire_health_pct = 100.0
	vehicle_repaired.emit(cost)
	return true


func _parts_key() -> String:
	if tuning_vehicle != 0:
		if vehicles[active_id].model == tuning_vehicle:
			return "@" + active_id
		for id in vehicles:
			if vehicles[id].model == tuning_vehicle:
				return "@" + id
	return str(tuning_vehicle)


func parked_parts(id: String) -> Dictionary:
	return _equipment.get("0" if id == "0" else "@" + id, {}).duplicate(true)


func fitted() -> Dictionary:
	return _equipment.get(_parts_key(), {}).duplicate(true)


func part_cost(slot: String, variant: int, galina_rep: int = 0) -> int:
	if not Parts.valid(slot, variant):
		return -1
	var owned: Array = _stock.get(_parts_key(), {}).get(slot, [])
	return 0 if variant in owned else roundi(Parts.price(slot, variant) * service_mult(galina_rep))


func fit(slot: String, variant: int, economy: EconomyState, galina_rep: int = 0) -> bool:
	var price := part_cost(slot, variant, galina_rep)
	if price < 0 or economy == null or economy.rubles < price or tuning_vehicle not in range(TruckController.VEHICLES.size()):
		return false
	if fitted().get(slot, 0) == variant:
		return false
	economy.rubles -= price
	_record(_parts_key(), slot, variant)
	var legacy: Variant = Parts.LEGACY.find_key(slot)
	if legacy != null and variant > 0 and legacy not in owned_upgrades:
		owned_upgrades.append(legacy)
	upgrade_purchased.emit(slot, price)
	return true


func paint_cost(job: Dictionary, galina_rep: int = 0) -> int:
	return roundi(Paint.price(fitted().get("paint", {}), job) * service_mult(galina_rep))


func repaint(job: Dictionary, economy: EconomyState, galina_rep: int = 0) -> bool:
	var price := paint_cost(job, galina_rep)
	if economy == null or economy.rubles < price or tuning_vehicle not in range(TruckController.VEHICLES.size()) or fitted().get("paint", {}) == job:
		return false
	economy.rubles -= price
	_coat(_parts_key(), job)
	upgrade_purchased.emit("paint", price)
	return true


func _coat(vehicle: String, job: Dictionary) -> void:
	var equipment: Dictionary = _equipment.get_or_add(vehicle, {})
	if job.is_empty():
		equipment.erase("paint")
	else:
		equipment["paint"] = job.duplicate(true)


func _record(vehicle: String, slot: String, variant: int) -> void:
	var equipment: Dictionary = _equipment.get_or_add(vehicle, {})
	if variant == 0:
		equipment.erase(slot)
		return
	_supply(vehicle, slot, variant)
	equipment[slot] = variant


func supply(slot: String, variant: int) -> void:
	_supply(_parts_key(), slot, variant)


func _supply(vehicle: String, slot: String, variant: int) -> void:
	var stock: Dictionary = _stock.get_or_add(vehicle, {})
	var options: Array = stock.get_or_add(slot, [])
	if variant not in options:
		options.append(variant)


func _restore_parts(data: Dictionary) -> void:
	_stock.clear()
	_equipment.clear()
	var keys := {}
	for i in TruckController.VEHICLES.size():
		keys[str(i)] = str(i)
	for id in vehicles:
		if id != "0":
			var model := str(vehicles[id].model)
			keys.erase(model)
			keys["@" + id] = "@" + id if data.get("parts_by_id") == true else model
	for key: String in keys:
		if not data.has("part_stock"):
			for id in owned_upgrades:
				if Parts.LEGACY.has(id):
					_record(key, Parts.LEGACY[id], 1)
			continue
		var active: Variant = data.equipment.get(keys[key]) if data.get("equipment") is Dictionary else null
		if active is Dictionary:
			_coat(key, Paint.read(active.get("paint")))
		var stock: Variant = data.part_stock.get(keys[key]) if data.part_stock is Dictionary else null
		if not stock is Dictionary:
			continue
		for slot: String in Parts.ITEMS:
			if not stock.get(slot) is Array:
				continue
			var selected: Variant = active.get(slot) if active is Dictionary else null
			var chosen := 0
			for variant in range(1, Parts.ITEMS[slot].size() + 1):
				if variant in stock[slot] or float(variant) in stock[slot]:
					_record(key, slot, variant)
					if selected is float or selected is int:
						if selected == variant:
							chosen = variant
			_record(key, slot, chosen)


func has_upgrade(id: String) -> bool:
	if Parts.LEGACY.has(id):
		return _equipment.get(_parts_key(), {}).has(Parts.LEGACY[id])
	return id in owned_upgrades


func upgrade_price(id: String) -> int:
	for u in UPGRADES:
		if String(u.id) == id:
			return int(u.price)
	return -1


func upgrade_site(id: String) -> String:
	for u in UPGRADES:
		if String(u.id) == id:
			return String(u.get("site", ""))
	return ""


func buy_upgrade(id: String, economy: EconomyState, site: String = "", debug_fleet: bool = false) -> bool:
	if Parts.LEGACY.has(id):
		return fit(Parts.LEGACY[id], 1, economy)
	var price := upgrade_price(id)
	var place := upgrade_site(id)
	if price < 0 or has_upgrade(id) or economy == null or economy.rubles < price:
		return false
	if not place.is_empty() and site != place and not debug_fleet:
		return false
	economy.rubles -= price
	owned_upgrades.append(id)
	upgrade_purchased.emit(id, price)
	return true


func can_oborbot_tow() -> bool:
	return oborbot_km >= TOW_KM


func log_oborbot_km(km: float) -> void:
	var novice := not can_oborbot_tow()
	oborbot_km += km
	if novice and can_oborbot_tow():
		oborbot_learned.emit()


func oborbot_record() -> String:
	return "стаж %d км, водит и с полуприцепом" % int(oborbot_km) if can_oborbot_tow() else "стаж %d из %d км, полуприцеп пока не доверить" % [int(oborbot_km), int(TOW_KM)]


func to_save_dict() -> Dictionary:
	_store_active_wear()
	return {
		"player_rating": player_rating,
		"player_deliveries": player_deliveries,
		"hauled": hauled.duplicate(),
		"zsd_pass_tier": zsd_pass_tier,
		"zsd_crossing_active": zsd_crossing_active,
		"zsd_entry_gate": zsd_entry_gate,
		"day_number": day_number,
		"last_tally_day": _last_tally_day,
		"completed_ids": completed_ids.duplicate(),
		"unlocked_vehicles": unlocked_vehicles.duplicate(),
		"owned_upgrades": owned_upgrades.duplicate(),
		"oborbot_km": oborbot_km,
		"part_stock": _stock.duplicate(true),
		"equipment": _equipment.duplicate(true),
		"hull_health_pct": hull_health_pct,
		"tire_health_pct": tire_health_pct,
		"active_contract_id": active_contract.get("id", ""),
		"active_exchange_job": active_contract.duplicate() if active_contract.has("exchange_type") else {},
		"generated_contracts": generated_contracts.duplicate(true),
		"gen_seq": _gen_seq,
		"contract_time_left": contract_time_left,
		"rival_eta_left": rival_eta_left,
		"contraband_confiscated": contraband_confiscated,
		"contract_stage": contract_stage,
		"cargo_integrity": cargo_integrity,
		"crossed_open_ice": crossed_open_ice,
		"parts_by_id": true,
		"vehicles": vehicles.duplicate(true),
		"active_id": active_id,
		"vehicle_seq": _vehicle_seq,
	}


func _number(value: Variant, fallback: float) -> float:
	if value is int or value is float or (value is String and value.is_valid_float()):
		var number := float(value)
		if is_finite(number):
			return number
	return fallback


func _valid_offer(job: Variant) -> bool:
	if not job is Dictionary or not job.has_all([
		"id", "exchange_type", "from_poi", "to_poi", "title", "cargo_kind", "fragile",
		"reward", "rating_gain", "weight_kg", "night_bonus_pct", "ice_risk_bonus_pct",
		"contraband", "requires_trailer", "time_limit_s", "rival_race_id", "rival_eta_s",
	]):
		return false
	for key in ["reward", "rating_gain", "weight_kg", "night_bonus_pct", "ice_risk_bonus_pct", "time_limit_s", "rival_eta_s"]:
		if typeof(job[key]) not in [TYPE_INT, TYPE_FLOAT] or _number(job[key], -1) < 0:
			return false
	return (job.id is String and job.id.begins_with("exchange_") and job.exchange_type in JOB_TYPES
		and job.from_poi in HUBS and job.to_poi in HUBS and job.from_poi != job.to_poi
		and job.title is String and job.cargo_kind is String and job.rival_race_id in ["", "karpyza", "sharynin"]
		and job.fragile is bool and job.contraband is bool and job.requires_trailer is bool)


func from_save_dict(data: Dictionary) -> void:
	# Ratings can exceed 1.0 after several deliveries.
	player_rating = maxf(0.0, _number(data.get("player_rating"), START_RATING))
	player_deliveries = maxi(0, int(_number(data.get("player_deliveries"), 0)))
	hauled.clear()
	if data.get("hauled") is Dictionary:
		for id: String in data.hauled:
			hauled[id] = maxi(0, int(_number(data.hauled[id], 0)))
	zsd_pass_tier = str(data.get("zsd_pass_tier", "CLOSED"))
	if zsd_pass_tier not in ["FREE", "PAID_500"]:
		zsd_pass_tier = "CLOSED"
	zsd_crossing_active = bool(data.get("zsd_crossing_active", false)) and zsd_pass_tier == "PAID_500"
	zsd_entry_gate = int(_number(data.get("zsd_entry_gate"), -1)) if zsd_crossing_active else -1
	_zsd_toll_cooldown = 0.0
	_previous_hour = 0.0
	day_number = maxi(1, int(_number(data.get("day_number"), 1)))
	_last_tally_day = clampi(int(_number(data.get("last_tally_day"), 0)), 0, day_number)
	hull_health_pct = clampf(_number(data.get("hull_health_pct"), 100), 0.0, 100.0)
	tire_health_pct = clampf(_number(data.get("tire_health_pct"), 100), 10.0, 100.0)
	unlocked_vehicles = [0]
	if data.get("unlocked_vehicles") is Array:
		for value in data.unlocked_vehicles:
			var index := _number(value, -1)
			if index == floorf(index) and index >= 0 and index < VEHICLE_PRICES.size() and int(index) not in unlocked_vehicles:
				unlocked_vehicles.append(int(index))
	oborbot_km = maxf(0.0, _number(data.get("oborbot_km"), 0.0))
	owned_upgrades.clear()
	if data.get("owned_upgrades") is Array:
		for uid in data.owned_upgrades:
			if uid is String and upgrade_price(uid) >= 0 and uid not in owned_upgrades:
				owned_upgrades.append(uid)
	var following: bool = tuning_vehicle == vehicles[active_id].model
	_load_vehicles(data)
	if following:
		tuning_vehicle = int(vehicles[active_id].model)
	_restore_parts(data)

	_clear_contract()
	completed_ids.clear()
	var jobs := {}
	for job in CONTRACTS:
		jobs[job.id] = job
	if data.get("completed_ids") is Array:
		for id in data.completed_ids:
			if id is String and jobs.has(id) and id not in completed_ids:
				completed_ids.append(id)
	cargo_integrity = clampf(_number(data.get("cargo_integrity"), 100), 0.0, 100.0)
	var saved_contract_id := str(data.get("active_contract_id", ""))
	_gen_seq = maxi(1, int(_number(data.get("gen_seq"), 1)))
	generated_contracts.clear()
	if data.get("generated_contracts") is Array:
		for offer in data.generated_contracts:
			if _valid_offer(offer) and not jobs.has(offer.id):
				generated_contracts.append(offer.duplicate())
				if not (offer.get("taken_by") is String and offer.get("status") is String) or offer.id == saved_contract_id:
					release_order(offer.id)
				jobs[offer.id] = offer
	# The active job survives a manual refresh of the other offers.
	var saved_offer: Variant = data.get("active_exchange_job")
	if _valid_offer(saved_offer) and saved_offer.id == saved_contract_id:
		jobs[saved_contract_id] = saved_offer
	if jobs.has(saved_contract_id) and saved_contract_id not in completed_ids:
		active_contract = jobs[saved_contract_id].duplicate()
		contract_stage = "DELIVERY" if str(data.get("contract_stage")) == "DELIVERY" else "PICKUP"
		crossed_open_ice = contract_stage == "DELIVERY" and data.get("crossed_open_ice") is bool and data.crossed_open_ice
		var limit := float(active_contract.get("time_limit_s", 0.0))
		var eta := float(active_contract.get("rival_eta_s", 0.0))
		contract_time_left = clampf(_number(data.get("contract_time_left"), limit), 0.0, limit)
		rival_eta_left = clampf(_number(data.get("rival_eta_left"), eta), 0.0, eta)
		contraband_confiscated = is_active_contraband() and data.get("contraband_confiscated") == true
