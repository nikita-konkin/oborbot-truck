class_name StoryDirector
extends Node
## Session state for «Заказ ЕЛ-000007». The host drives step() and handles
## physical cargo, radio playback and teleportation in response to signals.

signal mission_started(mission: Dictionary)
signal mission_stage_changed(mission: Dictionary, stage: String)
signal mission_completed(mission: Dictionary, payout: int)
signal replay_finished(mission: Dictionary, completed: bool)
signal cargo_refused(reason: String)
signal campaign_finished(total_earnings: int)
signal radio_message(speaker: String, text: String)
signal announcement(speaker_id: String, clip_id: String, speaker: String, text: String)
signal transmission(speaker_id: String, clip_id: String, speaker: String, text: String)
signal voice_clip_requested(speaker_id: String, clip_id: String)
signal tow_rescue_completed(rescuer: String, cost: int, target_pos: Vector3)
signal fuel_rescue_completed(rescuer: String, cost: int, restored_pct: float)

const MISSIONS: Array[Dictionary] = [
	{
		"index": 1, "id": "m01_azs_test", "title": "Рейс 1 · Ночной тест Драндулета",
		"from_poi": "sestroretsk_garage", "to_poi": "sestroretsk_azs",
		"cargo_kind": "crates", "weight_kg": 600, "reward": 950, "rating_gain": 0.025,
		"contact_id": "", "rep_gain": 0,
		"intro_radio": {
			"speaker": "Оборбот",
			"authentic": "Миха, я тут ёлку в архивной корзине заказал. Пока её ищут, докинем ящики до четырнадцатой АЗС?",
			"stream": "Миха, я заказал ёлку в нашем старом магазине. Пока её ищут, отвезём ящики на АЗС №14.",
		},
		"done_radio": {
			"speaker": "Миха",
			"authentic": "Драндулет завёлся, ящики целы. А говорили, мёртвый сайт, мёртвый сайт.",
			"stream": "Драндулет завёлся, ящики целы. А говорили, старый сайт денег не приносит.",
		},
	},
	{
		"index": 2, "id": "m02_kpp_lakhta", "title": "Рейс 2 · Шлюз Мегалополиса",
		"from_poi": "sestroretsk_azs", "to_poi": "kpp_lakhta",
		"cargo_kind": "water", "weight_kg": 1400, "reward": 2200, "rating_gain": 0.045,
		"contact_id": "", "rep_gain": 0,
		"intro_radio": {
			"speaker": "Оборбот",
			"authentic": "С заправки забирай воду. Две полторашки, честно. Остальные полторы тонны везём на Лахту.",
			"stream": "На заправке ждёт партия воды для Лахты. Разгрузка перед шлагбаумом.",
		},
		"done_radio": {
			"speaker": "Оборбот",
			"authentic": "У воды пропуск в Питер есть, у нас с тобой — шиш. Едем домой.",
			"stream": "Воду пропустили в город. У нас пропуска пока нет, возвращаемся в гараж.",
		},
	},
	{
		"index": 3, "id": "m03_gsk_deda", "title": "Рейс 3 · Лесной филиал ада",
		"from_poi": "sestroretsk_garage", "to_poi": "gsk_u_deda",
		"cargo_kind": "tires", "weight_kg": 1600, "reward": 2600, "rating_gain": 0.050,
		"contact_id": "", "rep_gain": 0,
		"intro_radio": {
			"speaker": "Миха",
			"authentic": "Закинем Деду резину из гаража. Как розы на лобовое полетят, значит, приехали в филиал ада.",
			"stream": "Закинем Деду резину из гаража. Как открытки с розами на стекло полетят, значит, правильно едем.",
		},
		"done_radio": {
			"speaker": "Оборбот",
			"authentic": "Дед за резину отдал коробки с дисками. Миха, это ж дорамы! Тут серий до весны.",
			"stream": "Дед забрал резину и передал коробки с дисками. Тут целая зима корейских сериалов!",
		},
	},
	{
		"index": 4, "id": "m04_zelenogorsk_dorama", "title": "Рейс 4 · Дорамы для Максима",
		"from_poi": "gsk_u_deda", "to_poi": "zelenogorsk",
		"cargo_kind": "discs", "weight_kg": 240, "reward": 3400, "rating_gain": 0.065,
		"contact_id": "karpyza", "rep_gain": 25,
		"intro_radio": {
			"speaker": "Максим Карпыза",
			"authentic": "Миха, тащи болванки в Зеленогорск. На спуске каток, поцарапаешь финал — мне хана.",
			"stream": "Миха, жду диски в Зеленогорске. На спуске гололёд, береги последнюю серию!",
		},
		"done_radio": {
			"speaker": "Максим Карпыза",
			"authentic": "Работает! Да тихо ты, не говори, за кого она вышла. Если сядешь в снег — свистни, дёрну.",
			"stream": "Диски читаются! Только без спойлеров. Застрянешь в снегу — вызывай по рации, вытащу.",
		},
	},
	{
		"index": 5, "id": "m05_kronstadt_fans", "title": "Рейс 5 · Вентиляторы Дмитрию",
		"from_poi": "sestroretsk_garage", "to_poi": "kronstadt",
		"cargo_kind": "fans", "weight_kg": 2400, "reward": 4200, "rating_gain": 0.075,
		"contact_id": "sharynin", "rep_gain": 25,
		"intro_radio": {
			"speaker": "Дмитрий Шарынин",
			"map_hint": WorldBuilder.KRONSTADT_GARAGE_NAME,
			"authentic": "В твоём гараже две стойки с вентиляторами. Жду в Кронштадте, тут подсеть уже форт отапливает.",
			"stream": "Забери в гараже стойки с вентиляторами для Кронштадта. В форту серверы перегреваются.",
		},
		"done_radio": {
			"speaker": "Дмитрий Шарынин",
			"authentic": "Зашумели, родимые. До семи утра киловатт по четыре девяносто две. Успели!",
			"stream": "Вентиляторы запустились. Успели на ночной тариф, спасибо, Миха!",
		},
	},
	{
		"index": 6, "id": "m06_tunnel_s1", "title": "Рейс 6 · Подводный перегон С-1",
		"from_poi": "kronstadt", "to_poi": "tunnel_s1",
		"cargo_kind": "frames", "weight_kg": 2600, "reward": 3800, "rating_gain": 0.070,
		"contact_id": "", "rep_gain": 0,
		"intro_radio": {
			"speaker": "Оборбот",
			"map_hint": WorldBuilder.KRONSTADT_GARAGE_NAME,
			"authentic": "Из доков везём рамы к С-1. Под водой я оглохну, так что запоминай — выгрузка у тоннеля.",
			"stream": "Везём рамы из доков к тоннелю С-1. У воды возможны помехи, следи за указателями.",
		},
		"done_radio": {
			"speaker": "Оборбот",
			"map_hint": WorldBuilder.KRONSTADT_GARAGE_NAME,
			"authentic": "Рамы сдали. Миха, кто это в эфире ключ от сто двадцать второго клянчит?",
			"stream": "Рамы на месте. Слышишь? Кто-то в эфире спрашивает ключ от сто двадцать второго.",
		},
	},
	{
		"index": 7, "id": "m07_bronka_servers", "title": "Рейс 7 · Радиореле и серверы Никите (Бронка)",
		"from_poi": "tunnel_s1", "to_poi": "bronka",
		"cargo_kind": "servers", "weight_kg": 3200, "reward": 5100, "rating_gain": 0.085,
		"contact_id": "konkin", "rep_gain": 25,
		"intro_radio": {
			"speaker": "Никита Конкин",
			"authentic": "Никита, радиомастерская Бронки. Забери у С-1 стойки с кварцевыми реле и бэкапом — только не тряси, платы живые, перепаивать замучаюсь!",
			"stream": "Никита на связи, радиомастерская Бронки. Вези стойки с радиореле от С-1 аккуратно — там редкие живые платы и бэкап.",
		},
		"done_radio": {
			"speaker": "Никита Конкин",
			"authentic": "Прозвонил шину осциллографом — всё целое, четыре гига поднялись! Заодно КСВ на твоём визоре поправил. Слушай, а откуда в бэкапе «Ёлочный дворик»?",
			"stream": "Проверил платы осциллографом — сигнал чистый, все четыре гигабайта поднялись! Антенну на твоём визоре тоже подстроил. Миха, тут архив твоего «Ёлочного дворика»!",
		},
	},
	{
		"index": 8, "id": "m08_strelna_iron", "title": "Рейс 8 · Запчасти для Прекрасной Галины",
		"from_poi": "bronka", "to_poi": "kpp_strelna",
		"cargo_kind": "parts", "weight_kg": 3600, "reward": 4900, "rating_gain": 0.080,
		"contact_id": "galina", "rep_gain": 25,
		"intro_radio": {
			"speaker": "Прекрасная Галина",
			"authentic": "Миха, добрый вечер. В Бронке мы сняли с доноров отличные узлы — подбросишь аккуратно к КПП в Стрельне? С меня скидка на ремонт.",
			"stream": "Миха, добрый вечер. Забери в Бронке запчасти для «Аврора-Транс». Встречу тебя у КПП в Стрельне.",
		},
		"done_radio": {
			"speaker": "Прекрасная Галина",
			"authentic": "Запчасти приняла, всё идеально. Кстати, загляни за будку — там твои ёлки. Их уже третий день по накладной ищут как мачты.",
			"stream": "Запчасти приняла, спасибо! И загляни за будку — твои ёлки там, их по ошибке записали в мачты.",
		},
	},
	{
		"index": 9, "id": "m09_peterhof_trees", "title": "Рейс 9 · Новогодний завоз в Петергоф",
		"from_poi": "kpp_strelna", "to_poi": "peterhof",
		"cargo_kind": "trees", "weight_kg": 2800, "reward": 5600, "rating_gain": 0.090,
		"contact_id": "", "rep_gain": 0,
		"intro_radio": {
			"speaker": "Миха",
			"authentic": "Ну чё, повезли ёлки из Стрельны в Петергоф. Хоть одну иголку-то довезём?",
			"stream": "Ну чё, повезли ёлки из Стрельны в Петергоф. Гирлянды там горят?",
		},
		"done_radio": {
			"speaker": "Оборбот",
			"authentic": "Петергоф зажёгся! А на седьмом заказе адрес проявился. Миха, какого чёрта на мысе Риф почтовый индекс?",
			"stream": "В Петергофе зажглись ёлки! В архиве нашёлся адрес седьмого заказа — мыс Риф.",
		},
	},
	{
		"index": 10, "id": "m10_power", "title": "Рейс 10 · Свет для Рифа",
		"from_poi": "peterhof", "to_poi": "sestroretsk_garage", "crossing": true,
		"truck_class": "Средний", "example": "ЗИЛ-130", "cargo_kind": "transformer",
		"weight_kg": 3400, "reward": 7400, "rating_gain": 0.045, "contact_id": "galina", "rep_gain": 5,
		"intro_radio": {
			"speaker": "Прекрасная Галина",
			"authentic": "Для Рифа остался трансформатор. Ворота в парке узкие, бери средний грузовик. Вези к себе в гараж, там подключат гирлянды.",
			"stream": "Забери в парке трансформатор для гирлянд на Рифе. В ворота пройдёт средний грузовик. Вези в Сестрорецк, к гаражу.",
		},
		"done_radio": {
			"speaker": "Никита Конкин",
			"authentic": "Гирлянды горят! А сигнал с Рифа до города не добивает. Бери лёгкую машину, в Песочном я оставил антенну.",
			"stream": "Свет есть, нужна связь. На лёгкой машине забери антенну из Песочного.",
		},
	},
	{
		"index": 11, "id": "m11_signal", "title": "Рейс 11 · Голос залива",
		"from_poi": "pesochny", "to_poi": "sertolovo",
		"checks": ["chernaya_rechka", "arfa"],
		"truck_class": "Лёгкий", "example": "УАЗ-452 или Рейс-Э", "cargo_kind": "antenna",
		"weight_kg": 380, "reward": 3800, "rating_gain": 0.035, "contact_id": "konkin", "rep_gain": 5,
		"intro_radio": {
			"speaker": "Никита Конкин",
			"authentic": "Антенну из Песочного вези в Сертолово. К узлу связи пускают только лёгкие. Настроим ретранслятор, и нас даже мэрия услышит!",
			"stream": "Доставь антенну из Песочного на узел связи в Сертолово. На территорию пускают только лёгкие машины.",
		},
		"done_radio": {
			"speaker": "Дмитрий Шарынин",
			"authentic": "Сертолово, слышу как в кабине! Миха, возвращайся в гараж. Там ёлки, арки и трансформатор. Бери тяжёлую машину, ждём на Рифе.",
			"stream": "Сигнал чистый! Возвращайся в гараж за тяжёлой машиной. На Риф повезём ёлки, арки и трансформатор.",
		},
	},
	{
		"index": 12, "id": "m10_el000007_finale", "title": "Рейс 12 · Заказ ЕЛ-000007 (Мыс Риф)",
		"truck_class": "Тяжёлый", "example": "КрАЗ-255Б или КАМАЗ-43118",
		"from_poi": "sestroretsk_garage", "to_poi": "crystal_island",
		"cargo_kind": "festive", "weight_kg": 7600, "reward": 12000, "rating_gain": 0.120,
		"contact_id": "sharynin", "rep_gain": 30,
		"intro_radio": {
			"speaker": "Дмитрий Шарынин",
			"authentic": "Миха, ЕЛ-000007! Забирай у гаража ёлки и арки-леденцы. Мы на Рифе, у голубого кристалла. До курантов!",
			"stream": "Заказ ЕЛ-000007 ждёт у гаража. Вези ёлки и арки на мыс Риф. Встречаемся у кристалла до полуночи!",
		},
		"done_radio": {
			"speaker": "Оборбот",
			"authentic": "ЕЛ-000007 доставлен. Получатель? Да я же сам и заказал, дурень. С Новым годом, Миха!",
			"stream": "ЕЛ-000007 доставлен. Получатель — я! Хотел встретить Новый год со всеми на Рифе. С 2034-м, Миха!",
		},
	},
]

const CHATTER: Array[Dictionary] = [
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "Северная дамба, приём. Тарелка на посту опять крутится. Бумажки держите под рукой.",
		"stream": "Северная дамба, на посту заработал сканер. Приготовьте документы.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "По приметам, если сосну второй раз видишь — в лесу заплутал. Я вот третий раз её вижу.",
		"stream": "У Зеленогорска скользко. Я одну и ту же сосну уже третий раз проезжаю.",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "Бронка, радиомастерская на связи. По анализатору спектра на двадцать седьмом мегагерце опять Боря фонит — закрутите шумодав, мужики.",
		"stream": "Бронка, радиомастерская на приёме. На двадцать седьмом мегагерце снова помеха «Бори» — подкрутите шумодав на рациях.",
	},
	{
		"speaker": "Прекрасная Галина",
		"map_hint": WorldBuilder.KRONSTADT_GARAGE_NAME,
		"authentic": "Коллеги, у кого мост воет или тормоза капризничают — заезжайте в сто двадцать второй. Диагностику и синюю изоленту гарантирую.",
		"stream": "Гараж сто двадцать два на связи. Привезли цепи, ремкомплекты и горячий кофе — заезжайте.",
	},
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "Стоянка у Бронки подорожала. Я посчитал, дешевле ехать без остановок. Чем и занимаюсь.",
		"stream": "Стоянка у Бронки подорожала. Я посчитал, дешевле ехать без остановок. Чем и занимаюсь.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "Мужики, кто смотрел вчерашнюю серию? Только без концовки! У меня связь пропала на самом поцелуе.",
		"stream": "Мужики, кто смотрел вчерашнюю серию? Только без концовки! У меня связь пропала на самом поцелуе.",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "Бронка на связи. Кто оставил у меня паяльник включённым, спасибо, теперь в мастерской тепло.",
		"stream": "Бронка на связи. Кто оставил у меня паяльник включённым, спасибо, теперь в мастерской тепло.",
	},
	{
		"speaker": "Прекрасная Галина",
		"authentic": "Коллеги, на дамбе боковой ветер. Пустые фуры, держите руль двумя руками, а телефон ни одной.",
		"stream": "Коллеги, на дамбе боковой ветер. Пустые фуры, держите руль двумя руками, а телефон ни одной.",
	},
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "Ночной тариф пошёл. Кто заряжается днём, тот не любит деньги. Просто наблюдение.",
		"stream": "Ночной тариф пошёл. Кто заряжается днём, тот не любит деньги. Просто наблюдение.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "Видел сейчас снеговика за рулём. Потом понял, что это у меня зеркало. Печка, оживай!",
		"stream": "Видел сейчас снеговика за рулём. Потом понял, что это у меня зеркало. Печка, оживай!",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "Проверка связи. Если меня слышно, всё хорошо. Если не слышно, приезжайте, починю.",
		"stream": "Проверка связи. Если меня слышно, всё хорошо. Если не слышно, приезжайте, починю.",
	},
	{
		"speaker": "Прекрасная Галина",
		"authentic": "У гаража почистили снег. Аккуратно, лопата ещё там, мы её пока не нашли.",
		"stream": "У гаража почистили снег. Аккуратно, лопата ещё там, мы её пока не нашли.",
	},
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "До Кронштадта ветер в спину. Сэкономил пол-литра. Обратно пока не считал.",
		"stream": "До Кронштадта ветер в спину. Сэкономил пол-литра. Обратно пока не считал.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "В Зеленогорске уже пятый раз первый снег. Корейцы бы пять серий сняли.",
		"stream": "В Зеленогорске уже пятый раз первый снег. Корейцы бы пять серий сняли.",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "Полчаса искал, что в рации трещит. А это лёд на заливе, за окном.",
		"stream": "Полчаса искал, что в рации трещит. А это лёд на заливе, за окном.",
	},
	{
		"speaker": "Прекрасная Галина",
		"authentic": "У нас в гараже кот на батарее спит. Хвостом варежки с неё спихивает.",
		"stream": "У нас в гараже кот на батарее спит. Хвостом варежки с неё спихивает.",
	},
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "Купил тёплые стельки. К марту окуплю, если печку на деление убавить.",
		"stream": "Купил тёплые стельки. К марту окуплю, если печку на деление убавить.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "Миха, я сегодня первый на стоянке! По свежему снегу же видно, чьи следы.",
		"stream": "Миха, я сегодня первый на стоянке! По свежему снегу же видно, чьи следы.",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "У меня на антенне сосулька выросла. Замерил, а с ней приём даже лучше.",
		"stream": "У меня на антенне сосулька выросла. Замерил, а с ней приём даже лучше.",
	},
	{
		"speaker": "Прекрасная Галина",
		"authentic": "Коллеги, чьи рукавицы на верстаке сохнут? Я их зашила, пока чай пила.",
		"stream": "Коллеги, чьи рукавицы на верстаке сохнут? Я их зашила, пока чай пила.",
	},
	{
		"speaker": "Дмитрий Шарынин",
		"authentic": "На морозе чай из термоса вдвое вкуснее. А на заправке вчетверо дороже.",
		"stream": "На морозе чай из термоса вдвое вкуснее. А на заправке вчетверо дороже.",
	},
	{
		"speaker": "Максим Карпыза",
		"authentic": "Вон вороны в снегу купаются. По приметам это к теплу. А может, им просто весело.",
		"stream": "Вон вороны в снегу купаются. По приметам это к теплу. А может, им просто весело.",
	},
	{
		"speaker": "Никита Конкин",
		"authentic": "Сейчас с Бронки мужик вышел в эфир. Слышно даже, как у него дворники скрипят.",
		"stream": "Сейчас с Бронки мужик вышел в эфир. Слышно даже, как у него дворники скрипят.",
	},
	{
		"speaker": "Прекрасная Галина",
		"authentic": "В Петергофе ёлки в снегу, как в сахарной пудре. Так пышек захотелось!",
		"stream": "В Петергофе ёлки в снегу, как в сахарной пудре. Так пышек захотелось!",
	},
]

const FRIENDLY_REP := 20
const TOW_FEE := 450
const FUEL_RESCUE_FEE := 380
const TOW_SERVICE := "Платный эвакуатор «Нева-Сервис»"
const FUEL_SERVICE := "Мобильная канистра «Нева-Сервис»"
const START_RADIUS_M := 45.0
const ZONE_RADIUS_M := 34.0
const DELIVERY_SPEED_KMH := 22.0
const SPEAKER_IDS := {
	"Миха": "mikha",
	"Оборбот": "oborbot",
	"Максим Карпыза": "karpyza",
	"Дмитрий Шарынин": "sharynin",
	"Никита Конкин": "konkin",
	"Прекрасная Галина": "galina",
}

var reputation: Dictionary = {"sharynin": 0, "karpyza": 5, "konkin": 0, "galina": -5}
var stream_mode: bool = false
var stranded := func() -> String: return ""
var current_mission_idx: int = 0
var _resume := ""
var active_mission: Dictionary = {}
const NEW_YEAR_DAY := 14
var ending := ""
var ending_call_left := 0.0
var crossing := ""
var signal_stop := ""
var _refused := ""
var refusal := func(_mission: Dictionary) -> String: return ""
var delivery_day := 0
var free_fuel_day := 0
var mission_stage: String = "IDLE"
var total_story_earnings: int = 0
var _chatter_left := randf_range(55.0, 95.0)
var _chatter_index := randi_range(0, CHATTER.size() - 1)


func get_reputation(id: String) -> int:
	return int(reputation.get(id, 0))


func add_reputation(id: String, delta: int) -> void:
	if reputation.has(id):
		reputation[id] = clampi(get_reputation(id) + delta, -100, 100)


func has_friendly_tk() -> bool:
	return not friendly_rescuer_name().is_empty()


func friendly_rescuer_name() -> String:
	return _free_colleague(FRIENDLY_REP)


func friend_stranded() -> bool:
	return get_reputation(stranded.call()) >= FRIENDLY_REP


func busy_ids(career: CareerManager) -> Array:
	return [active_mission.get("contact_id", ""), career.active_contract.get("rival_race_id", "")]


func _free_colleague(least: int) -> String:
	var best := least - 1
	var rescuer := ""
	for rival in CareerManager.INITIAL_RIVALS:
		var score := get_reputation(rival.id)
		if score > best and rival.id != stranded.call():
			best = score
			rescuer = rival.driver
	return rescuer


func start_next_mission(truck_pos: Vector3, world: WorldBuilder, day: int = 1) -> bool:
	if world == null or mission_stage != "IDLE" or current_mission_idx >= MISSIONS.size():
		return false
	return _start(MISSIONS[current_mission_idx], truck_pos, world, day, "")


func replaying() -> bool:
	return not _resume.is_empty()


func replay(index: int, truck_pos: Vector3, world: WorldBuilder, day: int = 1) -> bool:
	if world == null or index < 0 or index >= current_mission_idx or mission_stage not in ["IDLE", "TO_LAKHTA", "COMPLETE"]:
		return false
	return _start(MISSIONS[index], truck_pos, world, day, mission_stage)


func cancel_replay() -> void:
	if replaying():
		_resume_campaign(false)


func _resume_campaign(completed: bool) -> void:
	var mission := active_mission
	mission_stage = _resume
	_resume = ""
	active_mission = {}
	crossing = ""
	signal_stop = ""
	_refused = ""
	replay_finished.emit(mission, completed)


func _start(mission: Dictionary, truck_pos: Vector3, world: WorldBuilder, day: int, resume: String) -> bool:
	if not refusal.call(mission).is_empty() or not world.pois.has(mission.from_poi) or not world.pois.has(mission.to_poi):
		return false
	_resume = resume
	active_mission = mission
	crossing = ""
	signal_stop = ""
	var at_pickup := _distance_m(truck_pos, world, mission.from_poi) <= START_RADIUS_M
	mission_stage = "LOADED" if at_pickup else "TO_PICKUP"
	mission_started.emit(mission)
	if mission.index == MISSIONS.size() and day >= NEW_YEAR_DAY:
		announcement.emit("oborbot", "reef_late_start", "Оборбот", "Куранты уже отзвонили. На Рифе нас всё равно ждут. Забери ёлки и арки у гаража!")
	else:
		_transmit(mission.intro_radio, "%s_intro" % mission.id)
	return true


func crossing_target(career: CareerManager, economy: EconomyState) -> String:
	if career == null or not career.can_use_zsd():
		return "dam_dps_post"
	if career.zsd_pass_tier == "PAID_500" and not career.zsd_crossing_active and economy.rubles < 500:
		return "dam_dps_post"
	return "zsd_span"


func step(delta: float, truck_pos: Vector3, speed_kmh: float, world: WorldBuilder, economy: EconomyState, career: CareerManager = null) -> void:
	_chatter_left -= delta
	if mission_stage == "LOADED" and active_mission.get("crossing", false) and crossing != "passed":
		if crossing.is_empty() or (crossing == "zsd_span" and crossing_target(career, economy) != crossing):
			crossing = crossing_target(career, economy)
			mission_stage_changed.emit(active_mission, "CROSSING")
		if _distance_m(truck_pos, world, crossing) < 70.0:
			var height := world.viaduct.deck() if crossing == "zsd_span" else world.sample_height(truck_pos.x, truck_pos.z)
			if absf(truck_pos.y - height) < 4.0:
				crossing = "passed"
				mission_stage_changed.emit(active_mission, "PASSED")
		return
	var target := active_target_poi()
	if world != null and world.pois.has(target) and _distance_m(truck_pos, world, target) <= ZONE_RADIUS_M:
		var grounded := absf(truck_pos.y - world.sample_height(truck_pos.x, truck_pos.z)) < 4.0
		if grounded and mission_stage == "SIGNAL":
			var next: int = active_mission.checks.find(signal_stop) + 1
			if next < active_mission.checks.size():
				_signal_check(next)
			else:
				_finish_delivery(economy, career)
			return
		if grounded and absf(speed_kmh) < DELIVERY_SPEED_KMH:
			if mission_stage == "TO_LAKHTA":
				mission_stage = "COMPLETE"
				campaign_finished.emit(total_story_earnings)
				return
			var reason: String = refusal.call(active_mission) if mission_stage == "TO_PICKUP" else ""
			if reason != _refused:
				_refused = reason
				if not reason.is_empty():
					cargo_refused.emit(reason)
			if mission_stage == "TO_PICKUP" and reason.is_empty():
				mission_stage = "LOADED"
				mission_stage_changed.emit(active_mission, mission_stage)
				return
			if mission_stage == "LOADED" and economy != null:
				if active_mission.has("checks"):
					_signal_check(0)
				else:
					_finish_delivery(economy, career)
				return
	if _chatter_left <= 0.0:
		_chatter_left = randf_range(55.0, 95.0)
		if SPEAKER_IDS[CHATTER[_chatter_index].speaker] == stranded.call():
			_chatter_index = (_chatter_index + 1) % CHATTER.size()
		_transmit(CHATTER[_chatter_index], "chatter_%d" % _chatter_index)
		_chatter_index = (_chatter_index + 1) % CHATTER.size()


func _signal_check(index: int) -> void:
	mission_stage = "SIGNAL"
	signal_stop = active_mission.checks[index]
	mission_stage_changed.emit(active_mission, mission_stage)


func has_order() -> bool:
	return mission_stage in ["TO_PICKUP", "LOADED", "SIGNAL"]


func _finish_delivery(economy: EconomyState, career: CareerManager) -> void:
	var mission := active_mission
	if replaying():
		_resume_campaign(true)
		_transmit(mission.done_radio, "%s_done" % mission.id)
		return
	var payout := int(mission.reward)
	economy.rubles += payout
	total_story_earnings += payout
	if career != null:
		career.earn_rating(float(mission.rating_gain))
		career.player_deliveries += 1
	add_reputation(mission.contact_id, mission.rep_gain)

	# Commit progress before notifying listeners so a callback cannot pay twice.
	active_mission = {}
	signal_stop = ""
	current_mission_idx += 1
	var finished := current_mission_idx >= MISSIONS.size()
	mission_stage = "TO_LAKHTA" if finished else "IDLE"
	if finished:
		delivery_day = career.day_number if career != null else 1
	mission_completed.emit(mission, payout)
	if finished and delivery_day >= NEW_YEAR_DAY:
		announcement.emit("oborbot", "reef_late", "Оборбот", "Миха, это я заказал ёлку. Да, опоздали. Зато теперь у нас на Рифе свой Новый год!")
	elif finished and delivery_day < NEW_YEAR_DAY - 1:
		announcement.emit("oborbot", "reef_early", "Оборбот", "Заказ мой, Миха! Успели заранее. Оставляем ёлку на Рифе и собираемся здесь тридцать первого.")
	else:
		_transmit(mission.done_radio, "%s_done" % mission.id)


func _transmit(line: Dictionary, clip_id: String) -> void:
	_chatter_left = maxf(_chatter_left, 8.0)
	var text := String(line.stream if stream_mode else line.authentic)
	if line.has("map_hint"):
		text = "[Карта N · %s] %s" % [line.map_hint, text]
	var speaker_id := String(SPEAKER_IDS.get(String(line.speaker), ""))
	if not speaker_id.is_empty():
		voice_clip_requested.emit(speaker_id, clip_id)
		transmission.emit(speaker_id, clip_id, line.speaker, text)
	else:
		radio_message.emit(line.speaker, text)


func active_target_poi() -> String:
	match mission_stage:
		"TO_PICKUP":
			return active_mission.from_poi
		"SIGNAL":
			return signal_stop
		"LOADED":
			return crossing if crossing in ["zsd_span", "dam_dps_post"] else active_mission.to_poi
		"TO_LAKHTA":
			return "kpp_lakhta"
	return ""


func hud_status_line(truck_pos: Vector3, world: WorldBuilder) -> String:
	var target := active_target_poi()
	if target.is_empty() or world == null or not world.pois.has(target):
		return ""
	var label := String(world.pois[target].get("name", target)).get_slice(" · ", 0)
	if target == "sestroretsk_garage":
		label = "Гараж"
	elif target == "crystal_island":
		label = "Мыс Риф"
	if mission_stage == "TO_LAKHTA":
		return "МЭРИЯ · КПП ЛАХТА · %d м" % roundi(_distance_m(truck_pos, world, target))
	if mission_stage == "SIGNAL":
		return "ПРОВЕРКА СВЯЗИ · %s · %d м" % [label, roundi(_distance_m(truck_pos, world, target))]
	if target in ["zsd_span", "dam_dps_post"]:
		return "СЮЖЕТ · %s · %d м" % ["ШЛЮЗ ЗСД" if target == "zsd_span" else "ОБЪЕЗД ПО ДАМБЕ", roundi(_distance_m(truck_pos, world, target))]
	var action := "ПОГРУЗКА" if mission_stage == "TO_PICKUP" else "ДОСТАВКА"
	return "%s %d/%d · %s: %s · %d м" % [
		"ПОВТОР" if replaying() else "СЮЖЕТ", active_mission.index, MISSIONS.size(), action, label, roundi(_distance_m(truck_pos, world, target)),
	]


func _distance_m(truck_pos: Vector3, world: WorldBuilder, poi: String) -> float:
	# POIs are planar. Terrain elevation must not shrink a loading zone.
	var offset := world.poi_position(poi) - truck_pos
	return Vector2(offset.x, offset.z).length()


func request_tow_rescue(truck_pos: Vector3, world: WorldBuilder, economy: EconomyState) -> Dictionary:
	var road := _nearest_road_point(Vector2(truck_pos.x, truck_pos.z), world)
	var pos := Vector3(road.x, world.sample_height(road.x, road.y) + 0.35, road.y)
	var rescuer := friendly_rescuer_name()
	var cost := 0
	var message := "Миха, цепляй трос! Свои с тебя денег не возьмут."
	if rescuer.is_empty():
		rescuer = TOW_SERVICE
		cost = clampi(floori(economy.rubles), 0, TOW_FEE)
		economy.rubles -= cost
		message = "Машина на дороге. С вас %d ₽. Удачного рейса!" % cost
	elif stream_mode:
		message = "Миха, держи трос! Для друзей эвакуация бесплатная."
	_chatter_left = maxf(_chatter_left, 8.0)
	tow_rescue_completed.emit(rescuer, cost, pos)
	radio_message.emit(rescuer, message)
	return {"pos": pos, "cost": cost, "rescuer": rescuer}


func in_good_standing(career: CareerManager = null) -> bool:
	return not _free_rescuer(career).is_empty()


func _free_rescuer(career: CareerManager) -> String:
	return _free_colleague(CareerManager.HOSTILE_REP + 1 if career != null and career.get_player_rank() <= 3 else FRIENDLY_REP)


func request_fuel_rescue(economy: EconomyState, career: CareerManager = null, is_electric: bool = false) -> Dictionary:
	if economy == null:
		return {}
	var day := career.day_number if career != null else 1
	var good_rating := in_good_standing(career) and free_fuel_day != day
	var rescuer := _free_rescuer(career)
	var cost := 0
	var restored := 45.0
	var supply := "мобильный заряд" if is_electric else "канистру топлива"
	var message := "Миха, держи %s! С хорошей репутацией выручаем бесплатно." % supply
	if not good_rating:
		rescuer = FUEL_SERVICE
		if economy.rubles >= float(FUEL_RESCUE_FEE):
			cost = FUEL_RESCUE_FEE
			restored = 42.0
		else:
			cost = clampi(floori(economy.rubles), 0, FUEL_RESCUE_FEE)
			restored = 22.0
		economy.rubles = maxf(0.0, economy.rubles - float(cost))
		message = "Подвезли %s. Без рейтинга тариф платный — списано %d ₽. Тяни до АЗС!" % [supply, cost]
		if in_good_standing(career):
			message = "Подвезли %s. Бесплатно коллеги выручают раз в день — списано %d ₽. Тяни до АЗС!" % [supply, cost]
		elif friend_stranded():
			message = "Подвезли %s. Твой друг сам стоит с SOS, поэтому платно — списано %d ₽. Тяни до АЗС!" % [supply, cost]
	else:
		free_fuel_day = day
	if good_rating and stream_mode:
		message = "Миха, держи %s! С хорошей репутацией на кольце помогаем бесплатно." % supply
	economy.fuel_pct = clampf(economy.fuel_pct + restored, 0.0, 100.0)
	_chatter_left = maxf(_chatter_left, 8.0)
	fuel_rescue_completed.emit(rescuer, cost, restored)
	radio_message.emit(rescuer, message)
	return {"rescuer": rescuer, "cost": cost, "restored_pct": restored, "free": cost == 0}


func _nearest_road_point(origin: Vector2, world: WorldBuilder) -> Vector2:
	if world == null:
		return origin
	var pt := world.nearest_road_point(Vector3(origin.x, 0.0, origin.y))
	return Vector2(pt.x, pt.z)


func current_refusal() -> String:
	return refusal.call(MISSIONS[current_mission_idx]) if current_mission_idx < MISSIONS.size() else ""


func choice_due() -> bool:
	return mission_stage == "COMPLETE" and ending.is_empty()


func to_save_dict() -> Dictionary:
	return {
		"campaign_version": 2,
		"replay_id": active_mission.id if replaying() else "",
		"resume": _resume,
		"crossing": crossing,
		"signal_stop": signal_stop,
		"legacy_finale": active_mission.get("legacy_finale", false),
		"ending": ending,
		"ending_call_left": ending_call_left,
		"delivery_day": delivery_day,
		"free_fuel_day": free_fuel_day,
		"current_mission_idx": current_mission_idx,
		"mission_stage": mission_stage,
		"total_story_earnings": total_story_earnings,
		"reputation": reputation.duplicate(true),
		"stream_mode": stream_mode,
	}


func from_save_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	delivery_day = maxi(0, int(data.get("delivery_day", 0)))
	ending = "ring" if data.get("ending", "") is String and data.get("ending", "") == "ring" else ""
	ending_call_left = clampf(float(data.get("ending_call_left", 0.0)), 0.0, 11.0) if data.get("mission_stage") == "TO_LAKHTA" else 0.0
	free_fuel_day = maxi(0, int(data.get("free_fuel_day", 0)))
	current_mission_idx = clampi(int(data.get("current_mission_idx", current_mission_idx)), 0, MISSIONS.size())
	total_story_earnings = maxi(0, int(data.get("total_story_earnings", total_story_earnings)))
	stream_mode = bool(data.get("stream_mode", stream_mode))
	var saved_rep: Variant = data.get("reputation", {})
	if saved_rep is Dictionary:
		for key in reputation.keys():
			if saved_rep.has(key):
				reputation[key] = int(saved_rep[key])
		if saved_rep.has("borisenko") and not saved_rep.has("galina"):
			reputation["galina"] = int(saved_rep["borisenko"])
	var stage := String(data.get("mission_stage", "IDLE"))
	var old := not data.has("campaign_version")
	var legacy := bool(data.get("legacy_finale", false))
	if old and current_mission_idx >= 10:
		current_mission_idx = MISSIONS.size()
		stage = "TO_LAKHTA" if ending.is_empty() else "COMPLETE"
	elif old and current_mission_idx == 9 and stage in ["TO_PICKUP", "LOADED"]:
		current_mission_idx = MISSIONS.size() - 1
		legacy = true
	crossing = ""
	signal_stop = ""
	_resume = ""
	var index := current_mission_idx
	if not str(data.get("replay_id", "")).is_empty():
		var resume := "IDLE"
		if current_mission_idx == MISSIONS.size():
			resume = "COMPLETE" if not ending.is_empty() or data.get("resume") == "COMPLETE" else "TO_LAKHTA"
		for i in current_mission_idx:
			if MISSIONS[i].id == data.replay_id and (stage in ["TO_PICKUP", "LOADED"] or stage == "SIGNAL" and MISSIONS[i].has("checks")):
				_resume = resume
				index = i
				break
		if not replaying():
			stage = resume
	if index >= MISSIONS.size():
		mission_stage = "TO_LAKHTA" if stage == "TO_LAKHTA" and ending.is_empty() else "COMPLETE"
		active_mission = {}
	elif stage == "SIGNAL" and MISSIONS[index].has("checks"):
		active_mission = MISSIONS[index]
		mission_stage = stage
		signal_stop = data.signal_stop if data.get("signal_stop") in active_mission.checks else active_mission.checks[0]
	elif stage in ["TO_PICKUP", "LOADED"]:
		mission_stage = stage
		active_mission = MISSIONS[index]
		if legacy and index == MISSIONS.size() - 1 and not replaying():
			active_mission = active_mission.duplicate()
			active_mission.erase("truck_class")
			active_mission.weight_kg = 4200
			active_mission.legacy_finale = true
		if active_mission.get("crossing", false) and data.get("crossing") in ["zsd_span", "dam_dps_post", "passed"]:
			crossing = data.crossing
	else:
		mission_stage = "IDLE"
		active_mission = {}
