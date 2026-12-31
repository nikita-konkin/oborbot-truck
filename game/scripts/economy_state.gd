class_name EconomyState
extends RefCounted
## EconomyState tracks Миха's rubles, the truck's fuel/battery and Oborbot's
## token quota, and the in-game clock that drives the Петроэлектросбыт tariff.

signal tokens_added(amount: float)

const NIGHT_RATE := 4.92
const DAY_RATE := 9.02
const NIGHT_END_HOUR := 7.0
const REALTIME_SECONDS_PER_GAME_MINUTE := 2.0
const LINE_TOKENS := 0.6

var rubles: float = 4200.0
const IDLE_BURN := 0.03
const LOAD_BURN := 0.14

var fuel_pct: float = 78.0
var tokens_pct: float = 65.0
var hour: float = 1.4
var is_electric: bool = false


func replenish(amount: float) -> float:
	var gain := clampf(amount, 0.0, 100.0 - tokens_pct)
	if gain > 0.0:
		tokens_pct += gain
		tokens_added.emit(gain)
	return gain


func bonus(amount: float) -> String:
	if amount < 0.05:
		return "+<0,1%"
	return ("+%.1f%%" % amount).replace(".", ",")


func get_tariff_rate() -> float:
	return NIGHT_RATE if is_night_tariff() else DAY_RATE


func is_night_tariff() -> bool:
	return hour < NIGHT_END_HOUR


func refill_cost(discount: float = 1.0) -> float:
	var deficit := maxf(0.0, 100.0 - fuel_pct) + maxf(0.0, 100.0 - tokens_pct)
	return get_tariff_rate() * clampf(discount, 0.5, 1.0) * deficit


func refuel_and_recharge(use_electric: bool, discount_mult: float = 1.0, allocation := Callable()) -> float:
	is_electric = use_electric
	var fuel_need: float = maxf(0.0, 100.0 - fuel_pct)
	var token_need: float = maxf(0.0, 100.0 - tokens_pct)
	var deficit: float = fuel_need + token_need
	var total_cost: float = refill_cost(discount_mult)
	if total_cost <= 0.01 or rubles <= 0.01:
		return 0.0
	var ratio: float = clampf(rubles / total_cost, 0.0, 1.0)
	var spent: float = total_cost * ratio
	rubles = maxf(0.0, rubles - spent)
	var units := deficit * ratio
	var fuel := fuel_need * ratio
	if ratio < 1.0 and allocation.is_valid():
		fuel = clampf(allocation.call(units), maxf(0.0, units - token_need), minf(fuel_need, units))
	fuel_pct = minf(100.0, fuel_pct + fuel)
	replenish(units - fuel)
	return spent


func consume_tick(dt: float, throttle_load: float, oborbot_on: bool, ram_upgrade: bool = false, strain: float = 1.0, visor := false) -> void:
	hour = fmod(hour + dt / (REALTIME_SECONDS_PER_GAME_MINUTE * 60.0), 24.0)
	fuel_pct = maxf(0.0, fuel_pct - dt * (IDLE_BURN + LOAD_BURN * throttle_load * strain))
	if oborbot_on:
		var token_rate := 0.07 if ram_upgrade else 0.12
		if visor:
			token_rate += 0.01 if ram_upgrade else 0.02
		tokens_pct = maxf(0.0, tokens_pct - dt * token_rate)


func think(dt: float, ram_upgrade: bool) -> void:
	tokens_pct = maxf(0.0, tokens_pct - dt * (0.02 if ram_upgrade else 0.04))


func utter(ram_upgrade: bool) -> void:
	tokens_pct = maxf(0.0, tokens_pct - LINE_TOKENS * (0.5 if ram_upgrade else 1.0))


func to_save_dict() -> Dictionary:
	return {
		"rubles": rubles,
		"fuel_pct": fuel_pct,
		"tokens_pct": tokens_pct,
		"hour": hour,
		"is_electric": is_electric,
	}


func from_save_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	rubles = maxf(0.0, float(data.get("rubles", rubles)))
	fuel_pct = clampf(float(data.get("fuel_pct", fuel_pct)), 0.0, 100.0)
	tokens_pct = clampf(float(data.get("tokens_pct", tokens_pct)), 0.0, 100.0)
	hour = fposmod(float(data.get("hour", hour)), 24.0)
	is_electric = bool(data.get("is_electric", is_electric))
