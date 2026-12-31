extends SceneTree
## Headless tuning physics test suite for TruckController.apply_tuning.
## Run with:
##   godot --headless --path game --script res://tests/test_tuning_physics.gd
## Exits 0 on success, 1 on any failure.

var failures: int = 0


func _init() -> void:
	_run()


func _check(condition: bool, message: String) -> void:
	if condition:
		print("  ok: ", message)
	else:
		print("  FAIL: ", message)
		failures += 1


func _approx(a: float, b: float) -> bool:
	return absf(a - b) < maxf(absf(a), absf(b)) * 1e-4 + 0.5


func _run() -> void:
	print("=== Truck tuning physics ===")
	var truck := TruckController.new()
	get_root().add_child(truck)
	await process_frame
	var base_engine: float = truck.engine_force
	var base_brake: float = truck.brake_force
	var base_stiff: float = truck.suspension_stiffness
	var base_damp: float = truck.suspension_damping
	var base_top: float = truck.max_speed_kmh

	# Stock: an empty dict keeps base physics untouched.
	truck.apply_tuning({})
	_check(_approx(truck.engine_force, base_engine) and _approx(truck.brake_force, base_brake)
		and _approx(truck.suspension_stiffness, base_stiff) and _approx(truck.suspension_damping, base_damp)
		and _approx(truck.max_speed_kmh, base_top)
		and not truck.has_studded_tires and not truck.has_tire_chains,
		"empty tuning dict keeps stock physics")

	# Engine drive-force variants.
	truck.apply_tuning({"engine": 1})
	_check(_approx(truck.engine_force, base_engine * 1.15), "engine tier 1 raises drive force +15%")
	truck.apply_tuning({"engine": 2})
	_check(_approx(truck.engine_force, base_engine * 1.30), "engine tier 2 raises drive force +30%")

	# Gearbox variants: pull and top-speed trade-offs.
	truck.apply_tuning({"gearbox": 1})
	_check(_approx(truck.engine_force, base_engine * 1.20) and _approx(truck.max_speed_kmh, base_top * 0.90),
		"short gearbox adds +20% pull and -10% top speed")
	truck.apply_tuning({"gearbox": 2})
	_check(_approx(truck.engine_force, base_engine * 0.92) and _approx(truck.max_speed_kmh, base_top * 1.18),
		"highway gearbox drops -8% pull and +18% top speed")

	# Brake force variants.
	truck.apply_tuning({"brakes": 1})
	_check(_approx(truck.brake_force, base_brake * 1.20), "brakes tier 1 raises brake force +20%")
	truck.apply_tuning({"brakes": 2})
	_check(_approx(truck.brake_force, base_brake * 1.40), "brakes tier 2 raises brake force +40%")

	# Suspension variants scale both spring and damping.
	truck.apply_tuning({"suspension": 1})
	_check(_approx(truck.suspension_stiffness, base_stiff * 1.20) and _approx(truck.suspension_damping, base_damp * 1.20),
		"reinforced suspension raises spring and damping +20%")
	truck.apply_tuning({"suspension": 2})
	_check(_approx(truck.suspension_stiffness, base_stiff * 1.35) and _approx(truck.suspension_damping, base_damp * 1.35),
		"sport suspension raises spring and damping +35%")

	# Wheel variants: studded tires vs stronger chains with a top-speed penalty.
	truck.apply_tuning({"wheels": 1})
	_check(truck.has_studded_tires and not truck.has_tire_chains and _approx(truck.max_speed_kmh, base_top),
		"wheel tier 1 enables studded tires")
	truck.apply_tuning({"wheels": 2})
	_check(truck.has_tire_chains and not truck.has_studded_tires and _approx(truck.max_speed_kmh, base_top * 0.90),
		"wheel tier 2 enables chains with -10% max speed")

	# Chains grip harder than studded tires on ice.
	truck.surface = "OPEN_ICE"
	truck.apply_tuning({"wheels": 1})
	var studded_params: Dictionary = truck._surface_params()
	truck.apply_tuning({"wheels": 2})
	var chains_params: Dictionary = truck._surface_params()
	_check(float(chains_params.grip) > float(studded_params.grip) and float(chains_params.peak_accel) > float(studded_params.peak_accel),
		"chains grip ice harder than studded tires")

	# Combined variants multiply engine and top speed independently.
	truck.apply_tuning({"engine": 2, "gearbox": 2})
	_check(_approx(truck.engine_force, base_engine * 1.30 * 0.92) and _approx(truck.max_speed_kmh, base_top * 1.18),
		"combined engine + highway gearbox stack drive force and top speed")

	# Idempotence: reapplying the same dict changes nothing.
	var first_engine := truck.engine_force
	var first_top := truck.max_speed_kmh
	truck.apply_tuning({"engine": 2, "gearbox": 2})
	_check(_approx(truck.engine_force, first_engine) and _approx(truck.max_speed_kmh, first_top),
		"reapplying the same tuning is idempotent")

	# Cargo stays independent of tuning.
	var tuned_engine := truck.engine_force
	var tuned_brake := truck.brake_force
	var base_mass := truck.mass
	truck.set_cargo_load_kg(2000.0)
	_check(truck.mass > base_mass and _approx(truck.engine_force, tuned_engine) and _approx(truck.brake_force, tuned_brake),
		"cargo load leaves tuned drive and brake forces untouched")
	truck.apply_tuning({"engine": 2, "gearbox": 2})
	_check(_approx(truck.engine_force, tuned_engine) and truck.mass > base_mass,
		"reapplying tuning after cargo keeps forces and preserves loaded mass")
	truck.set_cargo_load_kg(0.0)

	# setup_vehicle resets every tuning effect back to stock.
	truck.apply_tuning({"engine": 2, "gearbox": 2, "brakes": 2, "suspension": 2, "wheels": 2})
	truck.setup_vehicle(0)
	await process_frame
	_check(_approx(truck.engine_force, base_engine) and _approx(truck.brake_force, base_brake)
		and _approx(truck.suspension_stiffness, base_stiff) and _approx(truck.suspension_damping, base_damp)
		and _approx(truck.max_speed_kmh, base_top) and not truck.has_studded_tires and not truck.has_tire_chains,
		"setup_vehicle resets all tuning to stock")

	truck.queue_free()
	if failures == 0:
		print("ALL TUNING TESTS PASSED")
		quit(0)
	else:
		print("TESTS FAILED: ", failures)
		quit(1)
