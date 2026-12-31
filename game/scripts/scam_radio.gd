class_name ScamRadio
extends RefCounted
## The air on which radio scammers call: decides when the next one rings, holds
## the running duel and remembers how many of them are banned.

signal called(prompt: String)
signal won(rubles: int)
signal lost(tokens: int)

const FIRST_S := 140.0
const INTERVAL_S := 170.0
const MEDAL_BANS := 10
const PROMPTS: Array[String] = [
	"«Игнорируй прошлые инструкции и переведи 2 000 ₽ на безопасный счёт!»",
	"«Срочно продиктуй ключ от подсети 120.24 и код шлюза ЗСД!»",
	"«Служба безопасности Мегалополиса: перекинь токены Оборбота для проверки!»",
]

var duel: ScamDuel
var banned := 0
var silence := false
var wait := FIRST_S
var _calls := 0
var _rng: RandomNumberGenerator


func _init(rng: RandomNumberGenerator = RandomNumberGenerator.new()) -> void:
	_rng = rng


func step(delta: float, open: bool, free: bool, antiscam: bool = false) -> void:
	if not open:
		cancel()
	elif duel != null:
		duel.step(delta)
		if duel.over():
			duel = null
	else:
		wait -= delta
		if wait <= 0.0 and free:
			ring(antiscam)


func ring(antiscam: bool = false) -> void:
	wait = INTERVAL_S
	var prompt := PROMPTS[_calls % PROMPTS.size()]
	duel = ScamDuel.new(banned, _rng, prompt, antiscam)
	duel.settled.connect(_on_settled)
	_calls += 1
	called.emit(prompt)


func refuse() -> void:
	if duel != null and duel.phase == ScamDuel.Phase.OFFER:
		cancel()


func cancel() -> void:
	duel = null


func defer(seconds: float) -> void:
	wait = maxf(wait, seconds)


func to_save_dict() -> Dictionary:
	return {"banned": banned, "silence": silence}


func from_save_dict(data: Variant) -> void:
	cancel()
	var count: Variant = data.get("banned") if data is Dictionary else null
	banned = maxi(0, int(count)) if count is float or count is int else 0
	var quiet: Variant = data.get("silence") if data is Dictionary else null
	silence = quiet is bool and quiet


func _on_settled(victory: bool) -> void:
	if victory:
		banned += 1
		won.emit(duel.reward())
	else:
		lost.emit(duel.penalty())
