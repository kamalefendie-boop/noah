class_name PausePage
extends ScrollContainer
## Пауза — страница журнала. Здесь меняются только настройки интерфейса.

const FigureLabels = preload("res://scenes/figure_labels.gd")

var wound_slashes: Button
var wound_drops: Button
var wasd: CheckButton
var slow: CheckButton
var calm: CheckButton
var forgiving: CheckButton
var precise: Button
var logs: Button
var log_info: Label
var _folder_exists: Callable = DirAccess.dir_exists_absolute
var _open_folder: Callable = OS.shell_open
var listening: bool = false
var _inspect: Label
var _actions: Label


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_line(box, "Пауза", true)
	_inspect = _line(box, "Esc — продолжить   ·   J — журнал   ·   Alt — подсветить места и предметы")
	_line(box, "ЛКМ — идти   ·   Shift + ЛКМ — бежать   ·   Ctrl — красться   ·   Колесо — приближение")
	_actions = _line(box, "Наведи на персонажа, чтобы увидеть имя. Щелчок по персонажу — доступные действия.\nEnter — выбрать персонажа   ·   Esc — закрыть меню   ·   1–5 — действие или ответ   ·   Z — подождать")
	_line(box, "R — повторить путь   ·   Shift + R — повторить бой")
	_line(box, "Бой", true)
	_line(box, "ЛКМ — шаг, удар или бросок   ·   Q — сменить предмет   ·   F — повернуться")
	_line(box, "Пробел — конец хода   ·   В мини-игре пробел или клик — остановить стрелку")
	_line(box, "Настройки", true)
	var row: HBoxContainer = HBoxContainer.new()
	box.add_child(row)
	row.add_theme_constant_override("separation", 12)
	var caption: Label = Label.new()
	caption.text = "Раны при наведении"
	row.add_child(caption)
	var group: ButtonGroup = ButtonGroup.new()
	wound_slashes = _wound_choice("Засечки", false, group)
	wound_drops = _wound_choice("Капли", true, group)
	row.add_child(wound_slashes)
	row.add_child(wound_drops)
	wasd = CheckButton.new()
	wasd.text = "Ходьба на WASD   ·   F6"
	wasd.toggled.connect(func(on: bool) -> void:
		Settings.wasd = on
		Settings.save())
	box.add_child(wasd)
	slow = CheckButton.new()
	slow.text = "Медленная стрелка   ·   F8"
	slow.toggled.connect(func(on: bool) -> void:
		Settings.slow_needle = on
		Settings.save())
	box.add_child(slow)
	calm = CheckButton.new()
	calm.text = "Спокойный флешбек   ·   F5"
	calm.toggled.connect(func(on: bool) -> void:
		Settings.calm_flashback = on
		Settings.save())
	box.add_child(calm)
	forgiving = CheckButton.new()
	forgiving.text = "Прощающий режим: после конца арки — назад на неделю"
	forgiving.toggled.connect(func(on: bool) -> void:
		Settings.forgiving = on
		Settings.save())
	box.add_child(forgiving)
	for toggle: CheckButton in [wasd, slow, calm, forgiving]:
		toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		toggle.custom_minimum_size.x = 300
	precise = Button.new()
	precise.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	precise.pressed.connect(func() -> void:
		listening = true
		precise.text = "Нажми клавишу точного броска   ·   Esc — отмена")
	box.add_child(precise)
	_line(box, "Логи   ·   сборка %s" % SessionLog.build_version(), true)
	log_info = _line(box, "")
	logs = Button.new()
	logs.text = "Открыть папку с логами"
	logs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logs.pressed.connect(_show_logs)
	box.add_child(logs)


func _show_logs() -> void:
	var folder: String = ProjectSettings.globalize_path(SessionLog.DIR)
	if not _folder_exists.call(folder):
		log_info.text = "Папка с логами пока не создана."
	elif _open_folder.call(folder) != OK:
		log_info.text = "Не удалось открыть папку с логами. Попробуй ещё раз."
	else:
		log_info.text = "Папка открыта. Игра ничего не отправляет."


## В кнопках — тот же рисунок, что под фигурой в мире.
func _wound_choice(title: String, drops: bool, group: ButtonGroup) -> Button:
	var button: Button = Button.new()
	button.text = title
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size = Vector2(130, 36)
	button.add_theme_color_override("font_pressed_color", Color("f6d797"))
	button.add_theme_color_override("font_hover_pressed_color", Color("f6d797"))
	for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
		var selected: bool = state.contains("pressed")
		var style: StyleBoxFlat = StyleBoxFlat.new()
		style.set_border_width_all(1)
		style.border_color = Color("dfb86c") if selected else Color("75644d")
		style.bg_color = Color("433627") if selected else Color("241f1b")
		if state.contains("hover"):
			style.bg_color = style.bg_color.lightened(0.08)
		style.content_margin_left = 42
		style.content_margin_right = 10
		button.add_theme_stylebox_override(state, style)
	var marks: FigureLabels.WoundMarks = FigureLabels.WoundMarks.new()
	button.add_child(marks)
	button.resized.connect(func() -> void: marks.show_at(Rect2(0, 0, 46, button.size.y), 2, drops))
	button.pressed.connect(func() -> void:
		if Settings.wound_drops != drops:
			Settings.wound_drops = drops
			Settings.save())
	return button


func _line(box: VBoxContainer, text: String, heading: bool = false) -> Label:
	var line: Label = Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if heading:
		line.add_theme_font_size_override("font_size", 20)
		line.add_theme_color_override("font_color", Color(0.92, 0.78, 0.5))
	box.add_child(line)
	return line


func refresh() -> void:
	Settings.load_once()
	wound_slashes.set_pressed_no_signal(not Settings.wound_drops)
	wound_drops.set_pressed_no_signal(Settings.wound_drops)
	wasd.set_pressed_no_signal(Settings.wasd)
	slow.set_pressed_no_signal(Settings.slow_needle)
	calm.set_pressed_no_signal(Settings.calm_flashback)
	forgiving.set_pressed_no_signal(Settings.forgiving)
	listening = false
	log_info.text = "Если заметишь ошибку, можешь сам прислать последний файл session_…jsonl и описание. Игра ничего не отправляет."
	precise.text = "Точный бросок   ·   %s   —   изменить клавишу" % OS.get_keycode_string(Settings.precise_keycode())


## Не подменяем другие команды, в том числе Shift (только бег).
func rebind(code: Key) -> void:
	if code == KEY_ESCAPE:
		refresh()
		return
	var key: String = OS.get_keycode_string(code)
	if key == "" or OS.find_keycode_from_string(key) != code or code in [
			KEY_NONE, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_SPACE, KEY_TAB, KEY_ENTER,
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_J, KEY_Z, KEY_Q, KEY_F, KEY_R, KEY_W, KEY_A, KEY_S, KEY_D,
			KEY_F3, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12]:
		precise.text = "Клавиша недоступна, выбери другую   ·   Esc — отмена"
		return
	Settings.precise_key = key
	Settings.save()
	refresh()
