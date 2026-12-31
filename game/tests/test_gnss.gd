extends SceneTree
## Проверяет периодические помехи ГЛОНАСС и покупку усилителя-фильтра Никиты.

const GnssDisruptor := preload("res://scripts/gnss_disruptor.gd")

var failures := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_cycle_ok_glitch_outage_and_back()
	_filter_blocks_the_outage()
	_idle_never_disrupts()
	print("GNSS failures ", failures)
	quit(1 if failures else 0)


func _cycle_ok_glitch_outage_and_back() -> void:
	var d := GnssDisruptor.new(_seeded(7))
	d.timer = 0.0
	_check(d.step(0.1, true, false) == GnssDisruptor.GLITCH, "Disruptor did not start glitching")
	d.timer = 0.0
	_check(d.step(0.1, true, false) == GnssDisruptor.OUTAGE, "Glitch did not cut into an outage")
	d.timer = 0.0
	_check(d.step(0.1, true, false) == GnssDisruptor.OK, "Outage did not restore the signal")


func _filter_blocks_the_outage() -> void:
	var d := GnssDisruptor.new(_seeded(3))
	d.timer = 0.0
	_check(d.step(0.1, true, true) == GnssDisruptor.OK, "Bought filter did not block the disruption")


func _idle_never_disrupts() -> void:
	var d := GnssDisruptor.new(_seeded(5))
	d.timer = 0.0
	for i in 3:
		_check(d.step(0.1, false, false) == GnssDisruptor.OK, "Menu or no-route idle still disrupted")


func _seeded(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng


func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		printerr(message)
