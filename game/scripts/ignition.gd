extends Control
## Powers up the dashboard badge before handing input to the paused menu.

const BAY := preload("res://assets/ui/winter_bay.png")
const DURATION := 4.6

var _badge := TextureRect.new()
var _elapsed := 0.0
var touch_mode := false


func _ready() -> void:
	name = "Ignition"
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_badge.texture = preload("res://assets/ui/crest.svg")
	_badge.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_badge.mouse_filter = MOUSE_FILTER_IGNORE
	var tube := ShaderMaterial.new()
	tube.shader = preload("res://scripts/phosphor.gdshader")
	_badge.material = tube
	add_child(_badge)
	visibility_changed.connect(_dismiss)
	var relay := AudioStreamPlayer.new()
	relay.stream = preload("res://assets/audio/vehicles/sfx/cab_toggle_switch.ogg")
	relay.bus = &"WorldSfx"
	relay.volume_db = -12.0
	add_child(relay)
	relay.play()


func _dismiss() -> void:
	if not is_visible_in_tree():
		queue_free()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or is_queued_for_deletion():
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if (
		event.is_action_pressed("ui_accept")
		or event.is_action_pressed("ui_cancel")
		or event is InputEventScreenTouch
		or (event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT)
	):
		queue_free()


func _process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= DURATION:
		queue_free()
		return
	_badge.material.set_shader_parameter("elapsed", _elapsed)
	modulate.a = smoothstep(0.0, 0.55, DURATION - _elapsed)
	queue_redraw()


func _draw() -> void:
	var scale_factor := minf(size.x / 1600.0, size.y / 900.0)
	var offset := (size - Vector2(1600, 900) * scale_factor) * 0.5
	draw_rect(Rect2(Vector2.ZERO, size), Color("091e25"))
	draw_texture_rect(BAY, Rect2(offset, Vector2(1600, 900) * scale_factor), false)
	_badge.position = offset + Vector2(42, 185) * scale_factor
	_badge.size = Vector2(698, 419) * scale_factor
	draw_set_transform(offset, 0.0, Vector2.ONE * scale_factor)
	for i in 190:
		var depth := 0.35 + fmod(i * 0.618, 1.0)
		var x := fposmod(i * 311.7 - _elapsed * 148.0 * depth, 1600.0)
		var y := fposmod(i * 177.3 + _elapsed * 90.0 * depth, 900.0)
		var flake := Vector2(x, y)
		draw_line(flake, flake + Vector2(-4, 2.5) * depth, Color(0.87, 0.94, 1.0, depth * 0.26), depth, true)
	var subtitle := Color("f4dfb6", smoothstep(1.05, 1.65, _elapsed))
	draw_string(ThemeDB.fallback_font, Vector2(41, 613), "Дальнобойное приключение на берегах Невской губы", HORIZONTAL_ALIGNMENT_CENTER, 700, 22, subtitle)
	draw_string(ThemeDB.fallback_font, Vector2(69, 848), "КОСНИТЕСЬ ЭКРАНА, ЧТОБЫ ПРОПУСТИТЬ" if touch_mode else "ПРОБЕЛ   /   ПРОПУСТИТЬ", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("c2d3d5", smoothstep(0.3, 0.8, _elapsed)))
