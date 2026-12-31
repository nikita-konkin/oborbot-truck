extends Node
## The freight market of the bay. Colleagues and passing drivers carry loads from
## hub to hub, and sometimes take an order that has waited long enough on the
## player's board.

const LanePath := preload("res://scripts/lane_path.gd")
const AGE_S := 180.0
const DRIVER_AGE_S := 360.0
const MIN_FREE := 3
const LOAD_S := 20.0
const UNLOAD_S := 25.0
const RETRY_S := 5.0
const SLOT_M := 14.0
const SLOTS := 5
const BAY_M := 10.0
const DRIVERS := 12
const TRIKE := 1
const PACE_S := 0.25
const CARGO := ["crates", "crates", "parts", "servers", "trees"]
const PLACES := {
	"sestroretsk_garage": ["Гараж", "в гараж в Сестрорецке", "из гаража в Сестрорецке"],
	"sestroretsk_azs": ["АЗС №14", "на АЗС №14", "с АЗС №14"],
	"gsk_u_deda": ["ГСК «У Деда»", "в ГСК «У Деда»", "из ГСК «У Деда»"],
	"zelenogorsk": ["Зеленогорск", "в Зеленогорск", "из Зеленогорска"],
	"dam_dps_post": ["Пост ДПС", "на пост ДПС", "с поста ДПС"],
	"kronstadt": ["Кронштадт", "в Кронштадт", "из Кронштадта"],
	"bronka": ["Бронка", "в Бронку", "из Бронки"],
	"peterhof": ["Петергоф", "в Петергоф", "из Петергофа"],
	"kpp_lakhta": ["КПП «Лахта»", "на КПП «Лахта»", "с КПП «Лахта»"],
	"kpp_strelna": ["КПП «Стрельна»", "на КПП «Стрельна»", "с КПП «Стрельна»"],
}


class Carrier:
	var id: String
	var unit: Object
	var model: int
	var colleague: bool
	var from := ""
	var to := ""
	var order := ""
	var cargo := ""
	var weight := 0.0
	var loaded := false
	var stop := ""
	var wait := 0.0
	var asking := false
	var bed: CargoVisualizer = null
	var at := ""
	var lost := false
	var sign: Label3D

	func target() -> String:
		return to if loaded else from


var career: CareerManager
var carriers: Array[Carrier] = []
var deliveries := 0
var orders_taken := 0
var orders_delivered := 0

var _shuttle: TrafficManager.Vehicle
var _places: Callable
var _router: Object
var _ages: Dictionary[String, float] = {}
var _since := 0.0


func _init(for_career: CareerManager, places: Callable, router: Object) -> void:
	career = for_career
	_places = places
	_router = router


func enlist(id: String, unit: Object, model: int, colleague: bool) -> void:
	var carrier := Carrier.new()
	carrier.id = id
	carrier.unit = unit
	carrier.model = model
	carrier.colleague = colleague
	_private(carrier, _nearest_hub(_spot(carrier)))
	_load(carrier)
	carriers.append(carrier)


# Colleagues and a dozen of the passing trucks haul, the open beds first.
func hire(rivals: RivalEvents, traffic: TrafficManager) -> void:
	for unit in rivals.fleet():
		var model := _model(RivalEvents.RIVAL_SPECS.filter(func(spec: Dictionary) -> bool: return spec.id == unit.id)[0].model)
		enlist(unit.id, unit, model, true)
	var trucks := traffic.fleet().filter(func(car: TrafficManager.Vehicle) -> bool: return eligible(TrafficManager.TRAFFIC_MODELS[car.model_index].path))
	trucks.sort_custom(func(a: TrafficManager.Vehicle, b: TrafficManager.Vehicle) -> bool: return _open(a) and not _open(b))
	if not trucks.is_empty():
		_shuttle = trucks.front()
		traffic.depart(_shuttle)
	for car: TrafficManager.Vehicle in trucks.slice(0, DRIVERS):
		enlist(String(car.body.name), car, _model(TrafficManager.TRAFFIC_MODELS[car.model_index].path), false)
		carriers.back().sign = car.ar_label
	rivals.strangers = traffic.bodies
	traffic.strangers = rivals.bodies
	for carrier in carriers:
		carrier.unit.speed = 0.0
	# Routes are ready before the first frame, so nobody is moved onto them later.
	step(0.0)
	_router.finish()


static func _model(path: String) -> int:
	return TruckController.VEHICLES.find_custom(func(spec: Dictionary) -> bool: return spec.path == path)


static func eligible(path: String) -> bool:
	var model := _model(path)
	return model >= 0 and model != TRIKE and CareerManager.PAYLOAD_KG[model] > 0


func _open(car: TrafficManager.Vehicle) -> bool:
	var model := _model(TrafficManager.TRAFFIC_MODELS[car.model_index].path)
	return model not in CargoVisualizer.BOX_BODIES and (model < CargoVisualizer.BED_CENTRES.size() or TruckController.VEHICLES[model].has("bed"))


# Loading and arrivals are slow business, so the market looks a few times a second.
func _physics_process(delta: float) -> void:
	_router.step()
	_since += delta
	if _since < PACE_S:
		return
	step(_since)
	_since = 0.0


func _exit_tree() -> void:
	if _router.has_method("close"):
		_router.close()


func step(delta: float) -> void:
	_age(delta)
	_adopt()
	for carrier in carriers:
		_work(carrier, delta)


func _work(carrier: Carrier, delta: float) -> void:
	if carrier.order != "" and _job(carrier.order).get("taken_by", "") != carrier.id:
		carrier.order = ""
	if carrier.asking:
		return
	if carrier.stop.is_empty() and carrier.unit.trip != null:
		if carrier.unit.distance >= carrier.unit.trip.length() - 0.5:
			_arrive(carrier)
		return
	carrier.wait -= delta
	if carrier.wait > 0.0:
		return
	if carrier.stop == "load":
		_load(carrier)
	elif carrier.stop == "unload":
		_unload(carrier)
	carrier.stop = ""
	if carrier.from.is_empty():
		_pick(carrier)
	if carrier.target() == carrier.at:
		_arrive(carrier)
	else:
		_ask(carrier)


func _arrive(carrier: Carrier) -> void:
	carrier.at = carrier.target()
	carrier.stop = "unload" if carrier.loaded else "load"
	carrier.wait = UNLOAD_S if carrier.loaded else LOAD_S
	if carrier.sign != null:
		carrier.sign.text = ("Разгрузка" if carrier.loaded else "Погрузка") + " · " + PLACES[carrier.at][0]


func _load(carrier: Carrier) -> void:
	carrier.loaded = true
	if carrier.order != "":
		_announce(carrier)
	if carrier.bed == null:
		carrier.bed = CargoVisualizer.new()
	carrier.bed.stow(carrier.cargo, carrier.model, carrier.unit.body)


func _unload(carrier: Carrier) -> void:
	deliveries += 1
	if carrier.order != "":
		orders_delivered += 1
		career.finish_order(carrier.order)
	carrier.order = ""
	carrier.from = ""
	carrier.loaded = false
	if carrier.bed != null:
		carrier.bed.visible = false


func _pick(carrier: Carrier) -> void:
	var here := carrier.at if carrier.at != "" else _nearest_hub(_spot(carrier))
	if carrier.unit == _shuttle:
		_private(carrier, here)
		return
	var job := _wanted(carrier)
	if job.is_empty():
		_private(carrier, here)
		return
	orders_taken += 1
	_assign(carrier, job)


func _private(carrier: Carrier, here: String) -> void:
	carrier.from = here
	if carrier.unit == _shuttle:
		carrier.to = "sestroretsk_garage" if here == "sestroretsk_azs" else "sestroretsk_azs"
	else:
		carrier.to = PLACES.keys().filter(func(id: String) -> bool: return id != here).pick_random()
	carrier.cargo = CARGO.pick_random()
	carrier.weight = CareerManager.capacity_kg(carrier.model, true) * randf_range(0.3, 1.0)


func _assign(carrier: Carrier, job: Dictionary) -> void:
	carrier.order = job.id
	carrier.from = job.from_poi
	carrier.to = job.to_poi
	carrier.cargo = job.cargo_kind
	carrier.weight = job.weight_kg
	carrier.loaded = false
	if carrier.bed != null:
		carrier.bed.visible = false
	_announce(carrier)


func _announce(carrier: Carrier) -> void:
	var way: String = "едет " + PLACES[carrier.to][1] if carrier.loaded else "едет за грузом " + PLACES[carrier.from][1]
	career.take_order(carrier.order, carrier.id, "%s · %s" % [_signature(carrier), way])


func _signature(carrier: Carrier) -> String:
	if not carrier.colleague:
		return "Забрал попутный водитель (%s)" % TruckController.VEHICLES[carrier.model].name
	var surname := career.rival_name(carrier.id).get_slice(" ", 1)
	return ("Забрала " if carrier.id == "galina" else "Забрал ") + surname


func _wanted(carrier: Carrier) -> Dictionary:
	var free := _free_jobs()
	if carrier.lost or free.size() <= MIN_FREE:
		return {}
	var age := AGE_S if carrier.colleague else DRIVER_AGE_S
	var best := {}
	var gap := INF
	for job in free:
		if job.get("viewer", false) or _ages.get(job.id, 0.0) < age or job.exchange_type in ["race", "trailer"]:
			continue
		if not (PLACES.has(job.from_poi) and PLACES.has(job.to_poi)) or job.weight_kg > CareerManager.capacity_kg(carrier.model, carrier.colleague):
			continue
		var away := _flat(_places.call(job.from_poi)).distance_squared_to(_spot(carrier))
		if away < gap:
			gap = away
			best = job
	return best


func _free_jobs() -> Array[Dictionary]:
	return career.generated_contracts.filter(func(job: Dictionary) -> bool: return not job.has("taken_by") and job.id != career.active_contract.get("id", ""))


func _age(delta: float) -> void:
	var ages: Dictionary[String, float] = {}
	for job in _free_jobs():
		ages[job.id] = _ages.get(job.id, 0.0) + delta
	_ages = ages


# A loaded save remembers who took an order, but not the trip itself.
func _adopt() -> void:
	for job in career.taken_contracts():
		if carriers.any(func(carrier: Carrier) -> bool: return carrier.order == job.id):
			continue
		var owners := carriers.filter(func(carrier: Carrier) -> bool: return carrier.id == job.taken_by and carrier.order.is_empty())
		if owners.is_empty():
			career.release_order(job.id)
		elif not owners[0].asking:
			owners[0].stop = ""
			owners[0].wait = 0.0
			_assign(owners[0], job)
			_ask(owners[0])


func _ask(carrier: Carrier) -> void:
	carrier.asking = true
	var basis: Basis = carrier.unit.body.transform.basis
	var heading := Vector2(-basis.z.x, -basis.z.z).normalized()
	var shoulder := BAY_M if carrier.unit == _shuttle and carrier.at == "sestroretsk_azs" else LanePath.PARK_M
	var offset := shoulder if carrier.unit.trip != null and carrier.unit.distance >= carrier.unit.trip.length() - 0.5 else LanePath.LANE_M
	var centre := _spot(carrier) - heading.orthogonal() * -offset
	var ahead := carriers.filter(func(other: Carrier) -> bool: return other != carrier and not other.from.is_empty() and other.target() == carrier.target()).size()
	var short := SLOT_M * (ahead % SLOTS)
	if carrier.unit == _shuttle:
		short = maxf(short, 30.0)
	var parking := BAY_M if carrier.unit == _shuttle and carrier.target() == "sestroretsk_azs" else LanePath.PARK_M
	_router.ask(centre, _flat(_places.call(carrier.target())), heading, offset, short, _routed.bind(carrier), parking)


func _routed(path: LanePath, carrier: Carrier) -> void:
	carrier.asking = false
	carrier.lost = path == null
	if path == null:
		if carrier.order != "":
			career.release_order(carrier.order)
		carrier.order = ""
		carrier.from = ""
		carrier.loaded = false
		carrier.stop = "idle"
		carrier.wait = RETRY_S
		return
	carrier.at = ""
	carrier.unit.trip = path
	carrier.unit.distance = path.nearest(_spot(carrier))
	if carrier.colleague:
		carrier.unit.destination = PLACES[carrier.target()][0]
	elif carrier.sign != null:
		carrier.sign.text = ("Доставка" if carrier.loaded else "За грузом") + " → " + PLACES[carrier.target()][0]


func _job(id: String) -> Dictionary:
	for job in career.generated_contracts:
		if job.id == id:
			return job
	return {}


func _nearest_hub(spot: Vector2) -> String:
	var best := ""
	var gap := INF
	for id: String in PLACES:
		var away := _flat(_places.call(id)).distance_squared_to(spot)
		if away < gap:
			gap = away
			best = id
	return best


func _spot(carrier: Carrier) -> Vector2:
	return _flat(carrier.unit.body.position)


func _flat(pos: Vector3) -> Vector2:
	return Vector2(pos.x, pos.z)
