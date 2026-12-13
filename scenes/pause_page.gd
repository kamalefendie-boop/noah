class_name PausePage
extends ScrollContainer
## Пауза — страница журнала. Здесь меняются только настройки интерфейса.

var wasd: CheckButton
var slow: CheckButton
var calm: CheckButton
var precise: Button
var listening: bool = false


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_line(box, "Пауза", true)
	_line(box, "Esc — продолжить   ·   J — журнал   ·   Alt — удерживай, чтобы увидеть имена и места действий")
	_line(box, "ЛКМ — идти   ·   Shift + ЛКМ — бежать   ·   Ctrl — красться   ·   Колесо — приближение")
	_line(box, "1–3 — действие или ответ   ·   Tab — ещё действия   ·   Z — подождать")
	_line(box, "R — повторить путь   ·   Shift + R — повторить бой")
	_line(box, "Бой", true)
	_line(box, "ЛКМ — шаг, удар или бросок   ·   Q — сменить предмет   ·   F — повернуться")
	_line(box, "Пробел — конец хода   ·   В мини-игре пробел или клик — остановить стрелку")
	_line(box, "Настройки", true)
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
	precise = Button.new()
	precise.pressed.connect(func() -> void:
		listening = true
		precise.text = "Нажми клавишу точного броска   ·   Esc — отмена")
	box.add_child(precise)


func _line(box: VBoxContainer, text: String, heading: bool = false) -> void:
	var line: Label = Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if heading:
		line.add_theme_font_size_override("font_size", 20)
		line.add_theme_color_override("font_color", Color(0.92, 0.78, 0.5))
	box.add_child(line)


func refresh() -> void:
	Settings.load_once()
	wasd.set_pressed_no_signal(Settings.wasd)
	slow.set_pressed_no_signal(Settings.slow_needle)
	calm.set_pressed_no_signal(Settings.calm_flashback)
	listening = false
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
