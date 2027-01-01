class_name GameMenu
extends CanvasLayer
## Start and pause screen that stops the game while it is open.

signal resumed
signal save_requested
signal new_game_requested
signal quit_requested
signal graphics_changed
signal quiet_requested
signal silence_requested
signal audience_changed
signal journal_requested
signal service_requested

const SERVICE_CODE := "731203"
const TITLE := "2033: Груз ответственности"

const RutubeChat := preload("res://scripts/rutube_chat.gd")
const UiArt := preload("res://scripts/ui_art.gd")
const Words := preload("res://scripts/touch_words.gd")
const INK := Color(0.025, 0.036, 0.024, 0.88)
const PAPER := Color("efe4c6")
const GOLD := Color("f5cf6b")
const BRASS := Color("b5995e")
const CHANNELS := {"master": "Общая громкость", "engines": "Двигатели", "world": "Покрытия, мир и кабина", "voices": "Голоса и LTE", "radio": "Магнитола"}
const RED := Color("c42c22")

var settings: GraphicsSettings
var touch_mode := false

var audio: AudioController

var quiet := func() -> bool: return false

var silence := func() -> bool: return false

var audience := func() -> String: return ""

var _backdrop := TextureRect.new()
var _shade := ColorRect.new()
var _art_frame := PanelContainer.new()
var _artwork := TextureRect.new()
var _title := Label.new()
var _notice := Label.new()
var _items := VBoxContainer.new()
var _status := Label.new()
var _starting := false
var _has_save := false
var _digits := ""
var _main_page := false
var _chat_page := false
var _credits := false
var _link: LineEdit
var _handbook := preload("res://scripts/handbook.gd").new()
var _center := CenterContainer.new()


func _init(preferences: GraphicsSettings) -> void:
	settings = preferences
	layer = 60
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_backdrop.texture = UiArt.load_texture(UiArt.MENU_KEY_ART)
	_backdrop.visible = false
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.theme = Theme.new()
	_shade.theme.default_font = preload("res://assets/fonts/ibmplexmono.ttf")
	_shade.color = INK
	add_child(_shade)
	_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shade.add_child(_center)
	_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_handbook.touch_mode = touch_mode
	_shade.add_child(_handbook)
	_handbook.closed.connect(_return_to_menu)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	_center.add_child(column)
	_title.add_theme_font_override("font", preload("res://assets/fonts/digits.tres"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", 38)
	_title.add_theme_color_override("font_color", PAPER)
	_title.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_title.add_theme_constant_override("shadow_offset_x", 2)
	_title.add_theme_constant_override("shadow_offset_y", 2)
	column.add_child(_title)
	var art_style := StyleBoxFlat.new()
	art_style.bg_color = Color(0.02, 0.03, 0.02, 0.92)
	art_style.border_color = Color(BRASS, 0.78)
	art_style.set_border_width_all(2)
	art_style.set_content_margin_all(4)
	_art_frame.add_theme_stylebox_override("panel", art_style)
	_art_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_art_frame.visible = false
	_artwork.custom_minimum_size = Vector2(560, 315)
	_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art_frame.add_child(_artwork)
	column.add_child(_art_frame)
	_notice.custom_minimum_size.x = 640
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.add_theme_font_size_override("font_size", 18)
	_notice.add_theme_color_override("font_color", GOLD)
	_notice.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.85))
	_notice.add_theme_constant_override("shadow_offset_x", 1)
	_notice.add_theme_constant_override("shadow_offset_y", 1)
	column.add_child(_notice)
	_items.add_theme_constant_override("separation", 8)
	_items.custom_minimum_size.x = 420
	_items.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(_items)
	_status.custom_minimum_size.x = 620
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.add_theme_color_override("font_color", GOLD)
	column.add_child(_status)


func _process(_delta: float) -> void:
	_status.text = audience.call()
	_status.visible = not _status.text.is_empty() and not (_chat_page and settings.mobile and settings.audience == 3)


func open(starting: bool, has_save: bool, notice := "") -> void:
	_starting = starting
	_has_save = has_save
	visible = true
	get_tree().paused = true
	_art_frame.visible = false
	_artwork.texture = null
	var show_key_art := starting and _backdrop.texture != null
	_backdrop.visible = show_key_art
	_shade.color = Color(INK, 0.48 if show_key_art else INK.a)
	_show_main(notice)


func page(title: String, text: String, options: Dictionary, darkness := INK.a, artwork := "") -> void:
	_starting = false
	visible = true
	get_tree().paused = true
	_backdrop.visible = false
	_shade.color = Color(INK, darkness)
	var art_tex := UiArt.load_texture(artwork)
	_artwork.texture = art_tex
	_art_frame.visible = art_tex != null
	_title.text = title
	announce(text)
	_clear()
	for caption: String in options:
		_button(caption, options[caption])
	_items.get_child(0).grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	get_tree().paused = false
	resumed.emit()


func loading() -> void:
	_title.text = "ЗАГРУЖАЕМ ЗАЛИВ…"
	announce("На телефоне это может занять несколько минут" if touch_mode else "")
	_clear()


func is_open() -> bool:
	return visible


func announce(text: String) -> void:
	_notice.text = text
	_notice.visible = not text.is_empty()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _handbook.visible:
			_return_to_menu()
		elif _credits or _chat_page or (_starting and not _main_page):
			_show_main()
		elif not _starting:
			close()


func _open_handbook() -> void:
	_digits = ""
	_center.hide()
	_handbook.open()


func _return_to_menu() -> void:
	_handbook.hide()
	_center.show()
	_show_main(_notice.text)


func _input(event: InputEvent) -> void:
	if not visible or not _main_page or _handbook.visible or not event is InputEventKey or not event.pressed or event.echo:
		return
	var key: int = event.physical_keycode if event.physical_keycode else event.keycode
	if key >= KEY_KP_0 and key <= KEY_KP_9:
		key = KEY_0 + key - KEY_KP_0
	if key < KEY_0 or key > KEY_9:
		_digits = ""
		return
	_digits = (_digits + str(key - KEY_0)).right(SERVICE_CODE.length())
	get_viewport().set_input_as_handled()
	if _digits == SERVICE_CODE:
		_digits = ""
		service_requested.emit()


func _show_main(notice := "") -> void:
	_shade.color = Color(INK, 0.48 if _backdrop.visible else INK.a)
	_digits = ""
	_title.text = TITLE.to_upper() if _starting else "ПАУЗА"
	announce(notice)
	_clear()
	_main_page = true
	_button("Продолжить" if _has_save or not _starting else "Начать игру", close).grab_focus()
	if not _starting:
		_button("Сохранить", save_requested.emit)
		_button("Журнал сообщений", journal_requested.emit)
	if _has_save:
		_button("Новая игра", _confirm_new_game)
	_button("Глоссарий", _open_handbook)
	_button("Тихий режим Оборбота: %s" % ("да" if quiet.call() else "нет"), _toggle_quiet)
	_button("Режим тишины (скаммеры): %s" % ("да" if silence.call() else "нет"), _toggle_silence)
	_button("Чат зрителей: %s" % GraphicsSettings.AUDIENCE[settings.audience], _chat)
	_button("Графика", _show_graphics)
	if audio != null:
		_button("Звук", _show_sound)
	_button("Авторы и лицензии", _licenses)
	_button("Выйти из игры", quit_requested.emit)
	for button in _items.get_children():
		button.custom_minimum_size.y = 52 if touch_mode else (42 if _items.get_child_count() > 10 else 48)


func _licenses() -> void:
	_clear()
	_credits = true
	_title.text = "АВТОРЫ И ЛИЦЕНЗИИ"
	_shade.color = Color(INK, 0.96)
	var sections := OptionButton.new()
	sections.name = "Sections"
	for caption in ["Об игре и карте", "Текстуры и записи", "Шрифты", "Godot и библиотеки"]:
		sections.add_item(caption)
	sections.custom_minimum_size.y = 42
	sections.add_theme_color_override("font_color", GOLD)
	sections.add_theme_stylebox_override("normal", _fill(Color("1d291e")))
	_items.add_child(sections)
	var reader := RichTextLabel.new()
	reader.name = "Licenses"
	reader.custom_minimum_size = Vector2(840, 376)
	reader.selection_enabled = true
	reader.focus_mode = Control.FOCUS_ALL
	reader.add_theme_font_override("normal_font", preload("res://assets/fonts/ibmplexmono.ttf"))
	reader.add_theme_font_size_override("normal_font_size", 17)
	reader.add_theme_color_override("default_color", PAPER)
	reader.add_theme_constant_override("line_separation", 4)
	reader.bbcode_enabled = true
	var notices := preload("res://scripts/notices.gd").new()
	reader.text = notices.content(0)
	sections.item_selected.connect(func(index: int) -> void:
		reader.text = notices.content(index)
		reader.scroll_to_line(0)
	)
	_items.add_child(reader)
	var download := _button("Сохранить геоданные (ZIP)", _save_geodata.bind(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS)))
	download.name = "Geodata"
	sections.item_selected.connect(func(index: int) -> void: download.visible = index == 0)
	_button("Назад", _show_main.bind(_notice.text))
	reader.grab_focus()


func _save_geodata(folder: String) -> void:
	if folder.is_empty() or not DirAccess.dir_exists_absolute(folder):
		folder = OS.get_user_data_dir()
	var path := folder.path_join("2033-NevaBay.zip")
	var index := 1
	while FileAccess.file_exists(path):
		path = folder.path_join("2033-NevaBay-%d.zip" % index)
		index += 1
	var result := preload("res://scripts/geodata.gd").new().save(path)
	if result == OK:
		announce("Сохранено в " + path)
	else:
		announce("Не удалось сохранить геоданные — " + error_string(result))


func _toggle_quiet() -> void:
	quiet_requested.emit()
	_show_main(_notice.text)
	for button: Button in _items.get_children():
		if button.text.begins_with("Тихий режим"):
			button.grab_focus()


func _toggle_silence() -> void:
	silence_requested.emit()
	_show_main(_notice.text)
	for button: Button in _items.get_children():
		if button.text.begins_with("Режим тишины"):
			button.grab_focus()


func _chat() -> void:
	_clear()
	_chat_page = true
	_title.text = "ЧАТ ЗРИТЕЛЕЙ"
	_shade.color = Color(INK, 0.83)
	if settings.mobile:
		announce(GraphicsSettings.MOBILE_RUTUBE)
		_button("YouTube", _select_chat.bind(2))
		_button("Имитация", _select_chat.bind(1))
		_button("Отключить чат", _select_chat.bind(0)).disabled = settings.audience == 0
		_button("Назад", _show_main)
		return
	announce("Вставьте публичную ссылку на эфир или чат RUTUBE.\nИгра откроет его в отдельном профиле Edge или Chrome.")
	_link = LineEdit.new()
	_link.custom_minimum_size = Vector2(560, 50)
	_link.placeholder_text = "https://rutube.ru/live/video/…"
	_link.clear_button_enabled = true
	_link.max_length = 2048
	_link.add_theme_font_size_override("font_size", 18)
	if not settings.stream_id.is_empty():
		_link.text = "https://rutube.ru/live/video/" + settings.stream_id + "/"
	_link.text_submitted.connect(func(_value: String): _connect_chat())
	_items.add_child(_link)
	_button("Вставить ссылку", _paste)
	var action := _button("Переподключить RUTUBE" if settings.audience == 3 else "Подключить RUTUBE", _connect_chat)
	action.add_theme_stylebox_override("normal", _fill(RED))
	_button("YouTube", _select_chat.bind(2))
	_button("Имитация", _select_chat.bind(1))
	_button("Отключить чат", _select_chat.bind(0)).disabled = settings.audience == 0
	_button("Назад", _show_main)
	_link.grab_focus()
	_link.select_all()


func _paste() -> void:
	_link.text = DisplayServer.clipboard_get().strip_edges()
	_link.grab_focus()
	_link.caret_column = _link.text.length()


func _connect_chat() -> void:
	var id := RutubeChat.stream(_link.text)
	if id.is_empty():
		announce("Нужна ссылка на конкретный эфир или чат RUTUBE.\nОткройте трансляцию и скопируйте адрес из браузера.")
		_link.grab_focus()
		_link.select_all()
		return
	settings.stream_id = id
	_select_chat(3)


func _select_chat(choice: int) -> void:
	settings.audience = choice
	settings.store()
	audience_changed.emit()
	_chat()
	if choice == 0:
		announce("Чат отключён")
	elif choice == 2:
		announce("YouTube использует ключ и ссылку из youtube.cfg")
	elif choice == 1:
		announce("Имитация включена. Сообщения создаёт игра.")


func _confirm_new_game() -> void:
	_title.text = "НОВАЯ ИГРА"
	announce("Начать с первого рейса? Текущее сохранение останется в папке игры под другим именем")
	_clear()
	_button("Отмена", _show_main).grab_focus()
	_button("Начать заново", new_game_requested.emit)


func _show_graphics() -> void:
	_title.text = "ГРАФИКА"
	announce("")
	_clear()
	_button("Качество: %s" % GraphicsSettings.QUALITY[settings.quality], _change.bind("quality")).grab_focus()
	if not settings.mobile:
		_button("Полный экран: %s" % ("да" if settings.fullscreen else "нет"), _change.bind("fullscreen"))
	_button("Вертикальная синхронизация: %s" % ("да" if settings.vsync else "нет"), _change.bind("vsync"))
	_button("Место под вебку: %s" % ("вкл" if settings.webcam else "выкл"), _change.bind("webcam"))
	_button("Назад", _show_main)


func _show_sound() -> void:
	_title.text = "ЗВУК"
	announce("")
	_clear()
	for channel: String in CHANNELS:
		var caption := Label.new()
		var slider := HSlider.new()
		slider.max_value = 100.0
		slider.step = 5.0
		slider.value = audio.get_channel_volume(channel) * 100.0
		slider.custom_minimum_size.y = 30
		caption.text = "%s: %d%%" % [CHANNELS[channel], roundi(slider.value)]
		caption.add_theme_color_override("font_color", PAPER)
		slider.value_changed.connect(func(value: float) -> void:
			caption.text = "%s: %d%%" % [CHANNELS[channel], roundi(value)]
			audio.set_channel_volume(channel, value / 100.0)
			settings.volumes[channel] = value / 100.0
			settings.store())
		_items.add_child(caption)
		_items.add_child(slider)
	_button("Назад", _show_main).grab_focus()


func _change(option: String) -> void:
	match option:
		"quality":
			settings.quality = (settings.quality + 1) % GraphicsSettings.QUALITY.size()
		"fullscreen":
			settings.fullscreen = not settings.fullscreen
		"vsync":
			settings.vsync = not settings.vsync
		"webcam":
			settings.webcam = not settings.webcam
	settings.store()
	graphics_changed.emit()
	_show_graphics()
	for button: Button in _items.get_children():
		if button.get_meta("option", "") == option:
			button.grab_focus()


func _clear() -> void:
	_credits = false
	_chat_page = false
	_main_page = false
	for child in _items.get_children():
		_items.remove_child(child)
		child.queue_free()


func _button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = Words.new().phrase(caption) if touch_mode else caption
	button.custom_minimum_size.y = 52
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_stylebox_override("normal", _fill(Color(0.12, 0.16, 0.11, 0.9)))
	button.add_theme_stylebox_override("hover", _fill(Color(0.22, 0.28, 0.18, 0.95)))
	button.add_theme_stylebox_override("pressed", _fill(RED))
	button.add_theme_stylebox_override("focus", _fill(Color(RED, 0.45)))
	if action.get_method() == &"_change":
		button.set_meta("option", action.get_bound_arguments()[0])
	button.pressed.connect(action)
	_items.add_child(button)
	return button


func _fill(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style
