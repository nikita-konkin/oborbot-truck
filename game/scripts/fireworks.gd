extends Node3D
## New Year fireworks over the crystal cape. The show ends by itself.

const SHOW_S := 50.0
const COLORS: Array[Color] = [Color("ffd27a"), Color("7fe9ff"), Color("ff6f61"), Color("9dff9a")]

var _left := SHOW_S
var _pause := 0.0


func _process(delta: float) -> void:
	_left -= delta
	_pause -= delta
	if _left > 4.0 and _pause <= 0.0:
		_pause = randf_range(0.15, 0.5)
		_burst()
	if _left <= 0.0:
		queue_free()


func _burst() -> void:
	var color: Color = COLORS.pick_random()
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = 5.0
	glow.disable_fog = true
	var spark := SphereMesh.new()
	spark.radius = 0.65
	spark.height = 1.3
	spark.radial_segments = 6
	spark.rings = 3
	spark.material = glow
	var fade := Curve.new()
	fade.add_point(Vector2(0.0, 1.0))
	fade.add_point(Vector2(1.0, 0.0))
	var burst := CPUParticles3D.new()
	burst.mesh = spark
	burst.amount = 90
	burst.lifetime = 2.6
	burst.one_shot = true
	burst.explosiveness = 1.0
	burst.direction = Vector3.UP
	burst.spread = 180.0
	burst.initial_velocity_min = 14.0
	burst.initial_velocity_max = 24.0
	burst.damping_min = 2.0
	burst.damping_max = 4.0
	burst.gravity = Vector3(0, -3.2, 0)
	burst.scale_amount_curve = fade
	burst.position = Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU) * randf_range(130.0, 185.0) + Vector3.UP * randf_range(14.0, 40.0)
	add_child(burst)
	burst.emitting = true
	burst.finished.connect(burst.queue_free)
