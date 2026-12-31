class_name RoverAgent
extends Node
## RoverAgent animates a 2033 delivery rover host Node3D: plays embedded GLB
## beacon/LED animations, drives looping terrain-hugging patrols (-Z forward),
## applies a gentle snow-bob, and attaches optional beacon/searchlight rigs.

signal claimed

var world: WorldBuilder = null
var patrol_points: PackedVector3Array = []
var speed: float = 2.4
var bob_amplitude: float = 0.03
var beacon_blink: bool = true
var searchlight: bool = false
@export var rover_kind: String = ""
var is_interactable: bool = true
var is_stuck: bool = false
var vr_ar_label: Label3D = null
var _interact_cooldown: float = 0.0
var _snow_timer: float = 60.0
var _ar_visible: bool = true
var rounds: Array[PackedVector3Array] = []
var _zone: String
var _number: int
var _first: int
var _trip := 0
var _direction := 1
var _wait := 0.0
var _repair := 0.0
var _contact := false
var _parcel: MeshInstance3D
var _drift: MeshInstance3D
var _tone: AudioStreamPlayer3D
var _elapsed := 0.0
var _post: Vector3
var _stash: MeshInstance3D

const GOODS := [["хлеб", "bread_tray"], ["почта", "parcel_box"], ["детали", "parts_crate"]]
const ACTIONS := {
	"ryzhik": "помочь Рыжику",
	"odichavshy": "починить Потеряшку-26",
	"burlak": "забрать посылку Бурлака",
}

const PROMPTS := {
	"ryzhik": "Рыжик",
	"odichavshy": "Потеряшка-26",
	"burlak": "Бурлак",
}

var _host: Node3D = null
var _base_y: float = 0.0
var _t: float = 0.0
var _target_index: int = 0
var _animation: AnimationPlayer = null
var _beacon: OmniLight3D = null
var _light: SpotLight3D = null


func _ready() -> void:
	_host = get_parent() as Node3D
	if _host == null:
		return
	_base_y = _host.global_position.y
	if rover_kind.is_empty():
		var source := ("%s %s %s" % [_host.scene_file_path, _host.name, name]).to_lower()
		for kind: String in PROMPTS:
			if source.contains(kind):
				rover_kind = kind
				break
	if PROMPTS.has(rover_kind):
		vr_ar_label = Label3D.new()
		vr_ar_label.position.y = 2.2
		vr_ar_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		vr_ar_label.font_size = 64
		vr_ar_label.outline_size = 12
		vr_ar_label.pixel_size = 0.004
		vr_ar_label.visibility_range_end = 48.0
		vr_ar_label.text = PROMPTS[rover_kind]
		_host.add_child(vr_ar_label)
		set_vr_ar_visible(_ar_visible)
	_animation = _find_animation_player(_host)
	if _animation != null:
		var anims := _animation.get_animation_list()
		if anims.size() > 0:
			var anim_name := anims[0]
			var anim := _animation.get_animation(anim_name)
			if anim != null:
				anim.loop_mode = Animation.LOOP_LINEAR
			_animation.play(anim_name)
	if beacon_blink or rover_kind == "ryzhik":
		_beacon = OmniLight3D.new()
		_beacon.light_color = Color(1.0, 0.58, 0.14)
		_beacon.omni_range = 6.5
		_beacon.light_energy = 2.0
		_beacon.position = Vector3(0.0, 0.72, 0.0)
		_host.add_child(_beacon)
	if searchlight:
		_light = SpotLight3D.new()
		_light.light_color = Color(0.9, 0.95, 1.0)
		_light.spot_range = 28.0
		_light.light_energy = 4.0
		_light.spot_angle = 30.0
		_light.position = Vector3(0.0, 0.95, -0.65)
		_light.rotation_degrees = Vector3(-16.0, 0.0, 0.0)
		_host.add_child(_light)
	if not rounds.is_empty():
		_equip()


func set_vr_ar_visible(enabled: bool) -> void:
	_ar_visible = enabled
	if vr_ar_label != null:
		vr_ar_label.visible = enabled and is_interactable and (not rounds.is_empty() or _interact_cooldown <= 0.0)


func can_interact(pos: Vector3) -> bool:
	return (rounds.is_empty() or is_stuck) and is_interactable and _interact_cooldown <= 0.0 and is_instance_valid(_host) and PROMPTS.has(rover_kind) and _host.global_position.distance_squared_to(pos) <= 24.0 * 24.0


func try_interact(player_pos: Vector3, economy: EconomyState, career: CareerManager = null) -> Dictionary:
	if economy == null or not can_interact(player_pos):
		return {}
	var title := ""
	var tokens := 0
	var rubles := 0
	var rating := 0.0
	match rover_kind:
		"ryzhik":
			title = "Рыжик на ходу · тайник у почтового ящика"
			tokens = 18
			_stash.visible = true
			rubles = 350
			rating = 0.015
			_interact_cooldown = 120.0
			is_stuck = false
			_snow_timer = 120.0
		"odichavshy":
			title = "Кэш Потеряшки-26!"
			tokens = 25
			rubles = 500
			_interact_cooldown = 160.0
		"burlak":
			title = "Экспресс-посылка Бурлака!"
			rubles = 600
			rating = 0.012
			_interact_cooldown = 140.0
		_:
			return {}
	var gain := economy.replenish(tokens)
	economy.rubles += rubles
	if career != null:
		career.player_rating += rating
	set_vr_ar_visible(_ar_visible)
	return {"kind": rover_kind, "title": title, "tokens": gain, "rubles": rubles}


func _process(delta: float) -> void:
	if _host == null:
		return
	_t += delta
	_interact_cooldown = maxf(0.0, _interact_cooldown - delta)
	if not rounds.is_empty():
		_deliver(delta)
		return
	if vr_ar_label != null:
		set_vr_ar_visible(_ar_visible)
		vr_ar_label.modulate = Color("ffae38") if is_stuck else Color.WHITE
	_host.rotation.x = sin(_t * 1.4) * bob_amplitude
	_host.rotation.z = sin(_t * 2.1) * bob_amplitude
	if _beacon != null:
		_beacon.visible = fmod(_t, 0.4) < 0.2 if is_stuck else beacon_blink and fmod(_t, 0.9) < 0.55
	if _light != null:
		_light.rotation_degrees.y = sin(_t * 0.55) * 32.0
	if not is_stuck and patrol_points.size() >= 2:
		_advance_patrol(delta)


func assign(street: Dictionary, number: int) -> void:
	rounds = street.rounds
	_zone = street.zone
	_number = number
	_first = street.first
	_target_index = 1
	_snow_timer = 60 + number * 17
	_post = street.post


func _equip() -> void:
	_host.look_at(rounds[0][1])
	vr_ar_label.pixel_size = 0.00225
	vr_ar_label.position.y = 1.75
	_parcel = _prop(_host, "post", _cargo()[1], Vector3(0, 0.54, 0.17))
	_drift = _prop(world, "post", "snow_drift_trap", rounds[0][1] - Vector3.UP * 0.06)
	_drift.rotation.y = _host.rotation.y
	_drift.visible = false
	_prop(world, "props", "mailbox", _post)
	_stash = _prop(world, "props", "crate_stack", _post + Vector3.RIGHT * 0.65)
	_stash.scale = Vector3.ONE * 0.5
	_stash.visible = false
	_tone = AudioStreamPlayer3D.new()
	_tone.stream = preload("res://assets/audio/vehicles/sfx/dash_warning_beep.ogg")
	_tone.max_distance = 36
	_host.add_child(_tone)
	vr_ar_label.text = order()


func _prop(parent: Node3D, group: String, model: String, at: Vector3) -> MeshInstance3D:
	var prop := MeshInstance3D.new()
	prop.mesh = PropBatch.shape(group, model)
	prop.position = at
	prop.visibility_range_end = 145
	parent.add_child(prop)
	return prop


func _cargo() -> Array:
	return GOODS[(_trip + _number - 1) % GOODS.size()]


func order() -> String:
	return "Рыжик № %d · %s → %s, подъезд %d" % [_number, _cargo()[0], _zone, _first + _trip % 2]


func hint() -> String:
	var action: String = "Нажмите E, чтобы " + ACTIONS[rover_kind]
	return action if rounds.is_empty() else order() + " · " + action


func handing() -> bool:
	return _direction == 1 and _wait > 0


func hit(body: Node3D, length: float, economy: EconomyState) -> bool:
	if _stash.visible and body.global_position.distance_squared_to(_post) < 64:
		_stash.visible = false
		economy.replenish(5.0)
		claimed.emit()
	if body.global_position.distance_squared_to(_host.global_position) > 225:
		_contact = false
		return false
	var gap := body.to_local(_host.global_position)
	var inside := absf(gap.x) < 1.45 and absf(gap.z) < length and absf(gap.y) < 1.6
	var struck := inside and not _contact
	_contact = inside
	if struck:
		economy.rubles = maxf(0, economy.rubles - 500)
		_repair = 5
		is_stuck = false
		_snow_timer = 120
	return struck


func _deliver(delta: float) -> void:
	var camera := _host.get_viewport().get_camera_3d()
	var far := camera != null and camera.global_position.distance_squared_to(_host.global_position) > 160 * 160
	_elapsed += delta
	if far and _elapsed < 0.5:
		return
	delta = _elapsed
	_elapsed = 0
	_snow_timer -= delta
	if is_stuck and _snow_timer <= 0:
		is_stuck = false
		_snow_timer = 180 + _number * 11
	if _repair > 0:
		_repair = maxf(0, _repair - delta)
	elif not is_stuck:
		_move(delta, far)
	_drift.visible = is_stuck
	_beacon.visible = not far and (handing() or fmod(_t, 0.4 if is_stuck else 1.0) < 0.18)
	if far:
		return
	if is_stuck and int(_t * 5) != int((_t - delta) * 5) and int(_t * 5) % 30 in [0, 2, 4, 8, 12, 16, 20, 22, 24]:
		_tone.pitch_scale = 0.8 if int(_t * 5) % 30 in [8, 12, 16] else 1.6
		_tone.play()
	vr_ar_label.modulate = Color.ORANGE if is_stuck else Color.WHITE
	var status := order() if _direction == 1 else "Рыжик № %d · за посылкой" % _number
	if handing():
		status += " · выдача"
	if is_stuck:
		status += " · застрял"
	vr_ar_label.text = status


func _move(delta: float, far: bool) -> void:
	var path := rounds[_trip % 2]
	if _wait > 0:
		_wait = maxf(0, _wait - delta)
		if _wait == 0:
			_direction *= -1
			_parcel.visible = _direction == 1
			if _direction == 1:
				_trip += 1
				_parcel.mesh = PropBatch.shape("post", _cargo()[1])
			_target_index += _direction
		return
	var target := path[_target_index]
	var gap := target - _host.position
	var yaw := atan2(-gap.x, -gap.z)
	_host.rotation.y = rotate_toward(_host.rotation.y, yaw, 3.2 * delta)
	if absf(angle_difference(_host.rotation.y, yaw)) > 0.3:
		return
	var verge := _target_index == (1 if _direction == 1 else 0)
	_host.position = _host.position.move_toward(target, (2.35 if verge else 1.35) * delta)
	if _host.position.distance_squared_to(target) < 0.001:
		_host.position = target
		if _target_index == 0 or _target_index == path.size() - 1:
			_wait = 5 if _direction == 1 else 3
		else:
			if _target_index == 1 and _direction == 1 and _snow_timer <= 0:
				is_stuck = true
				_snow_timer = 150
			_target_index += _direction
	if not far:
		_host.transform = world.road_transform(_host.position, -_host.basis.z)


func _advance_patrol(delta: float) -> void:
	var target: Vector3 = patrol_points[_target_index]
	var current: Vector3 = _host.global_position
	var offset := Vector3(target.x - current.x, 0.0, target.z - current.z)
	if offset.length() < 1.5:
		_target_index = (_target_index + 1) % patrol_points.size()
		return
	var step := offset.normalized() * speed * delta
	var next_x := current.x + step.x
	var next_z := current.z + step.z
	var next_y := world.sample_height(next_x, next_z) if world != null else _base_y
	_host.global_position = Vector3(next_x, next_y, next_z)
	if offset.length_squared() > 0.001:
		_host.rotation.y = atan2(-offset.x, -offset.z)


func _find_animation_player(node: Node) -> AnimationPlayer:
	for child in node.get_children():
		if child is AnimationPlayer:
			return child
		var found := _find_animation_player(child)
		if found != null:
			return found
	return null
