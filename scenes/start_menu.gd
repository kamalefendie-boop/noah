class_name StartMenu
extends CanvasLayer
## До входа в мир читаем только наличие файлов. Проверка содержимого — в LoopManager.
signal chosen(fresh: bool)

const Ink = preload("res://scenes/exploration/ink.gd")
const PORTRAIT: Texture2D = preload("res://art/portraits/noah/normal.png")

var _primary: Button
var _secondary: Button
var _message: Label
var _confirming: bool = false
var _failed: bool = false
## «Выход» (#223): из стартового меню сохранять нечего — просто закрыть игру. Подменяется в тестах.
var exit_button: Button
## «Настройки» (#321): та же страница, что пауза, без выхода; «Назад» или Esc — обратно.
var settings_button: Button
var settings: PausePage
var _settings_panel: PanelContainer
var _frame: PanelContainer
var _quit: Callable = func() -> void: get_tree().quit()


func _ready() -> void:
	layer = 40
	var page: ColorRect = ColorRect.new()
	page.color = Color("100f0d")
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = Theme.new()
	page.theme.default_font = Ink.font()
	add_child(page)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Ink.panel(Ink.INK, Color("927144"), 7))
	center.add_child(frame)
	_frame = frame
	var spread: HBoxContainer = HBoxContainer.new()
	spread.add_theme_constant_override("separation", 0)
	frame.add_child(spread)
	var portrait: TextureRect = TextureRect.new()
	portrait.texture = PORTRAIT
	portrait.custom_minimum_size = Vector2(400, 500)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	spread.add_child(portrait)
	var inset: MarginContainer = MarginContainer.new()
	for side: String in ["left", "right"]:
		inset.add_theme_constant_override("margin_" + side, 46)
	spread.add_child(inset)
	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = 364
	box.add_theme_constant_override("separation", 10)
	inset.add_child(box)
	Ink.line(box, "Ной", 68).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message = Ink.line(box, "", 17, Ink.GOLD)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.custom_minimum_size.y = 48
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_primary = _button(box)
	_secondary = _button(box)
	_primary.focus_neighbor_bottom = _primary.get_path_to(_secondary)
	_secondary.focus_neighbor_top = _secondary.get_path_to(_primary)
	_primary.pressed.connect(_first)
	_secondary.pressed.connect(_second)
	settings_button = _button(box)
	settings_button.text = "Настройки"
	settings_button.pressed.connect(open_settings)
	exit_button = _button(box)
	exit_button.text = "Выход"
	_secondary.focus_neighbor_bottom = _secondary.get_path_to(settings_button)
	settings_button.focus_neighbor_top = settings_button.get_path_to(_secondary)
	settings_button.focus_neighbor_bottom = settings_button.get_path_to(exit_button)
	exit_button.focus_neighbor_top = exit_button.get_path_to(settings_button)
	exit_button.pressed.connect(func() -> void: _quit.call())
	var rule: ColorRect = ColorRect.new()
	rule.color = Color("675639")
	rule.custom_minimum_size.y = 1
	rule.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.add_child(rule)
	Ink.line(box, "Управление", 22, Ink.GOLD)
	var keys: GridContainer = GridContainer.new()
	keys.columns = 2
	keys.add_theme_constant_override("h_separation", 22)
	keys.add_theme_constant_override("v_separation", 6)
	box.add_child(keys)
	_key(keys, "ЛКМ", "Идти или выбрать человека")
	_key(keys, "Shift + ЛКМ", "Бежать")
	_key(keys, "1–5", "Действие или ответ")
	_key(keys, "J", "Журнал")
	_key(keys, "Esc", "Пауза и все клавиши")
	_build_settings(center)
	_choices()


func _build_settings(center: CenterContainer) -> void:
	_settings_panel = PanelContainer.new()
	_settings_panel.add_theme_stylebox_override("panel", Ink.panel(Ink.INK, Color("927144"), 7))
	_settings_panel.custom_minimum_size = Vector2(760, 560)
	_settings_panel.visible = false
	center.add_child(_settings_panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_settings_panel.add_child(box)
	settings = PausePage.new()
	settings.menu_mode = true
	settings.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(settings)
	var back: Button = Button.new()
	back.name = "back"
	back.text = "Назад   ·   Esc"
	Ink.style(back)
	back.pressed.connect(close_settings)
	box.add_child(back)


func open_settings() -> void:
	settings.refresh()
	_frame.visible = false
	_settings_panel.visible = true
	(_settings_panel.find_child("back", true, false) as Button).grab_focus()


func close_settings() -> void:
	settings.refresh()  # недоназначенная клавиша — отмена
	_settings_panel.visible = false
	_frame.visible = true
	settings_button.grab_focus()


func settings_open() -> bool:
	return _settings_panel.visible


## Строка о сохранении у «Продолжить»: «Жизнь 3 · второй день, вечер»; нет файла или негодный — пусто.
static func save_summary() -> String:
	var data: Dictionary = SaveFile.read(LoopManager.save_path)
	var head: Dictionary = data.get("head", {}) if data.get("head") is Dictionary else {}
	var world: Dictionary = data.get("world", {}) if data.get("world") is Dictionary else {}
	var life: Variant = head.get("life")
	var step: Variant = world.get("step")
	if not (life is float or life is int) or not (step is float or step is int) or int(step) < 0:
		return ""
	var t: Dictionary = Clock.step_to_time(int(step))
	return "Жизнь %d · %s день, %s" % [int(life), DayTasks.day_words(int(t["day"])),
			str(DayTasks.PARTS[Clock.day_part(int(step))])]


func _key(grid: GridContainer, key: String, action: String) -> void:
	Ink.line(grid, key, 17, Ink.GOLD)
	Ink.line(grid, action, 17)


func _button(box: VBoxContainer) -> Button:
	var button: Button = Button.new()
	button.custom_minimum_size.y = 46
	Ink.style(button)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_disabled_color", Color("9a9488"))
	button.add_theme_stylebox_override("disabled", Ink.panel(Ink.INK, Color("443e33"), 6))
	var focus: StyleBoxFlat = Ink.panel(Color.TRANSPARENT, Ink.GOLD, 6)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	box.add_child(button)
	return button


func _choices() -> void:
	_confirming = false
	var available: bool = LoopManager.has_save_files()
	_primary.text = "Продолжить"
	_primary.disabled = not available
	_primary.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	_secondary.text = "Новая игра"
	var summary: String = save_summary() if available else ""
	_message.text = ("Игра сохраняется автоматически" if summary == "" else summary) if available \
			else "Сохранений пока нет"
	if _failed:
		_message.text = "Не удалось загрузить игру.\nСохранение не изменено."
	elif available and not FileAccess.file_exists(LoopManager.save_path):
		_message.text = "Доступна резервная копия"
	(_primary if available else _secondary).grab_focus()


func _first() -> void:
	chosen.emit(_confirming)


func _second() -> void:
	if _confirming:
		_choices()
	elif LoopManager.has_save_files():
		# На месте «Новой игры» теперь отмена: двойной щелчок не сотрёт прохождение.
		_confirming = true
		_message.text = "Начать заново?\nТекущее сохранение будет заменено."
		_primary.disabled = false
		_primary.focus_mode = Control.FOCUS_ALL
		_primary.text = "Начать заново"
		_secondary.text = "Отмена"
		_secondary.grab_focus()
	else:
		chosen.emit(true)


func _input(event: InputEvent) -> void:
	if settings_open():
		var key: InputEventKey = event as InputEventKey
		if settings.listening and key != null and key.pressed and not key.echo:
			get_viewport().set_input_as_handled()
			settings.rebind(key.keycode)
		elif event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_settings()
		return
	if _confirming and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_choices()


func load_failed() -> void:
	_failed = true
	_choices()
