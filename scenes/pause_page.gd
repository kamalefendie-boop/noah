class_name PausePage
extends ScrollContainer
## Пауза и настройки — страница журнала и главного меню (#328): разделы Управление, Интерфейс, Звук,
## Графика, Экран. Здесь меняются только настройки показа и управления, мир не меняется.

const FigureLabels = preload("res://scenes/figure_labels.gd")

var wound_slashes: Button
var wound_drops: Button
var wasd: CheckButton
var slow: CheckButton
var calm: CheckButton
var wound_shake: CheckButton
var forgiving: CheckButton
var precise: Button
var logs: Button
var log_info: Label
var _folder_exists: Callable = DirAccess.dir_exists_absolute
var _open_folder: Callable = OS.shell_open
## Настройки из главного меню (#321): Esc в разделе клавиш — «назад», в игре — «пауза».
var menu_mode: bool = false
var listening: bool = false
var _inspect: Label
var _actions: Label
## Клавиша точного броска в разделе «Бой» — та, что назначена сейчас (#86).
var _precise_keys: HBoxContainer
## Переключатель → подпись без состояния: состояние дописывается словом «вкл» / «выкл» (#86).
var _toggle_names: Dictionary = {}

## Клавиши — плашками, как надписи на гравюре: тёмное поле, тонкая охра, светлый текст.
const KEY_TEXT: Color = Color("f6d797")
const KEY_BORDER: Color = Color("75644d")
const KEY_FILL: Color = Color("241f1b")
const KEY_COLUMN: float = 190.0


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	follow_focus = true
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	add_child(box)
	_line(box, "Настройки", true)  # одно имя везде: кнопка, вкладка, заголовок (#339)
	# Разделы (#328; решение автора 18.12): Управление, Интерфейс, Звук, Графика, Экран — по одному на экране.
	tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	box.add_child(tabs)
	var tab_group: ButtonGroup = ButtonGroup.new()
	for title: String in SECTIONS:
		var tab: Button = Button.new()
		tab.text = title
		tab.toggle_mode = true
		tab.button_group = tab_group
		tab.custom_minimum_size = Vector2(118, 34)
		tab.pressed.connect(func() -> void: show_section(title))
		tabs.add_child(tab)
		var section: VBoxContainer = VBoxContainer.new()
		section.add_theme_constant_override("separation", 10)
		section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(section)
		sections[title] = section
	_build_controls(sections["Управление"])
	_build_interface(sections["Интерфейс"])
	_build_sound(sections["Звук"])
	_build_graphics(sections["Графика"])
	_build_screen(sections["Экран"])
	# Выхода здесь нет: «Выйти в главное меню» и «Выйти на рабочий стол» — в меню паузы по Esc (#324).
	# «Сбросить настройки» (#343) — под разделами, со второго нажатия.
	reset_button = Button.new()
	reset_button.text = RESET
	reset_button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	reset_button.pressed.connect(press_reset)
	box.add_child(reset_button)
	show_section("Управление")


const RESET: String = "Сбросить настройки"
const RESET_SURE: String = "Точно сбросить? Все настройки — как при первом запуске"


## Первое нажатие — переспросить, второе — сбросить и применить.
func press_reset() -> void:
	if reset_button.text == RESET:
		reset_button.text = RESET_SURE
		return
	Settings.reset()
	_apply()
	refresh()


const SECTIONS: Array[String] = ["Управление", "Интерфейс", "Звук", "Графика", "Экран"]
var tabs: HBoxContainer
## Раздел → его столбец; виден один.
var sections: Dictionary = {}
var perf: CheckButton
var grade: CheckButton
var pause_unfocused: CheckButton
var auto_end: CheckButton
var reset_button: Button
var sound_unfocused: CheckButton
var mono: CheckButton
var vsync: CheckButton
## Шина → ползунок громкости.
var sliders: Dictionary = {}
var msaa_choice: OptionButton
var shadow_choice: OptionButton
var reading_choice: OptionButton
var scale_choice: OptionButton
var mode_choice: OptionButton
var size_choice: OptionButton
var fps_choice: OptionButton


func show_section(title: String) -> void:
	for t: String in sections:
		(sections[t] as Control).visible = t == title
	for tab: Node in tabs.get_children():
		(tab as Button).set_pressed_no_signal((tab as Button).text == title)
	scroll_vertical = 0


func shown_section() -> String:
	for t: String in sections:
		if (sections[t] as Control).visible:
			return t
	return ""


## Клавиши по группам (#86): клавиша — плашкой в левом столбце, действие — справа, одна команда — одна строка.
func _build_controls(box: VBoxContainer) -> void:
	var general: GridContainer = _group(box, "Общее")
	_key_row(general, "Esc", "назад" if menu_mode else "пауза")
	_key_row(general, "J", "журнал")
	_inspect = _key_row(general, "Alt", "подсветить места и предметы")
	var walk: GridContainer = _group(box, "Ходьба и камера")
	_key_row(walk, "ЛКМ", "идти")
	_key_row(walk, "Shift + ЛКМ", "бежать")
	_key_row(walk, "Ctrl", "красться — включить или выключить")
	_key_row(walk, "W A S D", "ходьба, если она включена ниже")
	_key_row(walk, "Колесо", "приближение")
	_key_row(walk, "Средняя кнопка", "зажать и тянуть — сдвинуть камеру")
	_key_row(walk, "Home", "вернуть камеру к Ною")
	_key_row(walk, "Shift + Home", "сдвиг камеры по взгляду — включить или выключить")
	var people: GridContainer = _group(box, "Люди и действия")
	_actions = _line(box, "Наведи на персонажа, чтобы увидеть имя. Щелчок по персонажу — доступные действия, 1–5 — выбрать.")
	box.move_child(_actions, people.get_index())
	_key_row(people, "Enter", "выбрать персонажа")
	_key_row(people, "1–5", "действие или ответ")
	_key_row(people, "Esc", "закрыть меню")
	_key_row(people, "Z", "подождать")
	var replay: GridContainer = _group(box, "Повтор")
	_key_row(replay, "R", "повторить путь")
	_key_row(replay, "Shift + R", "повторить бой")
	var fight: GridContainer = _group(box, "Бой")
	_key_row(fight, "ЛКМ", "шаг, удар, бросок или уворот")
	_key_row(fight, "ПКМ", "подойти к врагу и ударить ножом")
	_key_row(fight, "Q", "сменить предмет")
	_key_row(fight, "F", "повернуться к курсору")
	_key_row(fight, "E", "точный бросок")
	_precise_keys = fight.get_child(fight.get_child_count() - 2) as HBoxContainer
	_key_row(fight, "1, 2, 3", "толкнуть, отдышаться, затаиться")
	_key_row(fight, "Ctrl + Z", "отменить шаг")
	_key_row(fight, "Пробел", "конец хода")
	_key_row(fight, "Пробел — держать", "ускорить чужой ход")
	_key_row(fight, "Пробел или ЛКМ", "остановить стрелку в мини-игре")
	_subhead(box, "Клавиши")
	wasd = _toggle(box, "Ходьба на WASD   ·   F6", func(on: bool) -> void:
		Settings.wasd = on
		Settings.save())
	_shrink(wasd)
	precise = Button.new()
	precise.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	precise.pressed.connect(func() -> void:
		listening = true
		precise.text = "Нажми клавишу точного броска   ·   Esc — отмена")
	box.add_child(precise)


func _build_interface(box: VBoxContainer) -> void:
	_subhead(box, "Комфорт")
	reading_choice = _choice(_grid(box), "Текст и подсказки", ["100%", "115%", "130%"], func(i: int) -> void:
		Settings.text_percent = Settings.TEXT_SIZES[i])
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
	slow = _toggle(box, "Медленная стрелка   ·   F8", func(on: bool) -> void:
		Settings.slow_needle = on
		Settings.save())
	calm = _toggle(box, "Спокойный флешбек   ·   F5", func(on: bool) -> void:
		Settings.calm_flashback = on
		Settings.save())
	wound_shake = _toggle(box, "Вздрагивание камеры при ранении", func(on: bool) -> void:
		Settings.wound_shake = on
		Settings.save())
	grade = _toggle(box, "Бумага и цвет (общий слой поверх игры)", func(on: bool) -> void:
		Settings.paper_grade = on
		Settings.save()
		var layer: GradeLayer = get_node_or_null("/root/Grade") as GradeLayer
		if layer != null:
			layer.apply_setting())
	auto_end = _toggle(box, "Бой: ход кончается сам, когда шагов и действия не осталось", func(on: bool) -> void:
		Settings.auto_end_turn = on
		Settings.save())
	pause_unfocused = _toggle(box, "Пауза, когда окно игры не в фокусе", func(on: bool) -> void:
		Settings.pause_unfocused = on
		Settings.save())
	_subhead(box, "Правила арки")
	forgiving = _toggle(box, "Прощающий режим: после конца арки — назад на неделю", func(on: bool) -> void:
		Settings.forgiving = on
		Settings.save())
	_subhead(box, "Помощь и диагностика")
	perf = _toggle(box, "Монитор производительности (в углу экрана)", func(on: bool) -> void:
		Settings.perf_monitor = on
		_apply())
	for toggle: CheckButton in [slow, calm, wound_shake, grade, perf, auto_end, pause_unfocused, forgiving]:
		_shrink(toggle)
	_subhead(box, "Логи   ·   сборка %s" % SessionLog.build_version())
	log_info = _line(box, "")
	logs = Button.new()
	logs.text = "Открыть папку с логами"
	logs.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	logs.pressed.connect(_show_logs)
	box.add_child(logs)


const BUS_NAMES: Dictionary = {"Master": "Общая громкость", "Music": "Музыка", "Effects": "Звуки",
		"Ambience": "Окружение", "Voices": "Голоса"}


func _build_sound(box: VBoxContainer) -> void:
	var grid: GridContainer = _grid(box)
	for bus: String in Settings.BUSES:
		var slider: HSlider = HSlider.new()
		slider.min_value = 0
		slider.max_value = 100
		slider.step = 5
		slider.custom_minimum_size.x = 260
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var value: Label = Label.new()
		slider.value_changed.connect(func(v: float) -> void:
			value.text = "%d%%" % roundi(v)
			if not is_equal_approx(float(Settings.volume[bus]), v / 100.0):
				Settings.volume[bus] = v / 100.0
				_apply_audio())
		var cell: HBoxContainer = HBoxContainer.new()
		cell.add_theme_constant_override("separation", 10)
		cell.add_child(slider)
		cell.add_child(value)
		_labelled(grid, str(BUS_NAMES[bus]), cell)
		sliders[bus] = slider
	sound_unfocused = _toggle(box, "Звук, когда окно игры не в фокусе", func(on: bool) -> void:
		Settings.sound_unfocused = on
		_apply_audio())
	_shrink(sound_unfocused)
	mono = _toggle(box, "Моно: оба наушника слышат всё", func(on: bool) -> void:
		Settings.mono = on
		_apply_audio())
	_shrink(mono)
	_line(box, "Моно — для одного наушника. С какой стороны звук, тогда не понять, а близко он или далеко — слышно.")


func _build_graphics(box: VBoxContainer) -> void:
	var grid: GridContainer = _grid(box)
	msaa_choice = _choice(grid, "Сглаживание", ["выкл", "2×", "4×"], func(i: int) -> void:
		Settings.msaa = Settings.MSAA_CHOICES[i])
	shadow_choice = _choice(grid, "Тени", ["выкл", "низкие", "высокие"], func(i: int) -> void:
		Settings.shadows = Settings.SHADOW_CHOICES[i])
	scale_choice = _choice(grid, "Чёткость мира", ["50%", "75%", "100%"], func(i: int) -> void:
		Settings.render_scale = Settings.SCALE_CHOICES[i])
	_line(box, "Слабый компьютер: тени ниже и чёткость мира 75% или 50% — надписи и журнал останутся чёткими.")


func _build_screen(box: VBoxContainer) -> void:
	var grid: GridContainer = _grid(box)
	mode_choice = _choice(grid, "Режим", ["в окне", "во весь экран", "окно без рамки во весь экран"], func(i: int) -> void:
		Settings.window_mode = Settings.MODE_CHOICES[i])
	var sizes: Array[String] = []
	for s: String in Settings.SIZE_CHOICES:
		sizes.append(s.replace("x", " × "))
	size_choice = _choice(grid, "Размер окна", sizes, func(i: int) -> void:
		Settings.window_size = Settings.SIZE_CHOICES[i])
	var caps: Array[String] = []
	for f: int in Settings.FPS_CHOICES:
		caps.append("без предела" if f == 0 else str(f))
	fps_choice = _choice(grid, "Кадров в секунду", caps, func(i: int) -> void:
		Settings.max_fps = Settings.FPS_CHOICES[i])
	vsync = _toggle(box, "Вертикальная синхронизация", func(on: bool) -> void:
		Settings.vsync = on
		_apply())
	_shrink(vsync)


## Сохранить и применить к окну, графике и звуку (Display — автозагрузка показа).
func _apply() -> void:
	Settings.save()
	var display: Node = get_node_or_null("/root/Display")
	if display != null:
		display.call("apply_all")


## Громкость не трогает окно и графику (#551).
func _apply_audio() -> void:
	Settings.save()
	var display: Node = get_node_or_null("/root/Display")
	if display != null:
		display.call("apply_audio")


func _choice(grid: GridContainer, title: String, items: Array[String], apply: Callable) -> OptionButton:
	var option: OptionButton = OptionButton.new()
	for item: String in items:
		option.add_item(item)
	option.custom_minimum_size.x = 260
	option.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	option.item_selected.connect(func(i: int) -> void:
		apply.call(i)
		_apply())
	_labelled(grid, title, option)
	return option


func _grid(box: VBoxContainer) -> GridContainer:
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	return grid


func _labelled(grid: GridContainer, title: String, control: Control) -> void:
	var caption: Label = Label.new()
	caption.text = title
	caption.custom_minimum_size.x = KEY_COLUMN
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(caption)
	grid.add_child(control)


func _subhead(box: VBoxContainer, title: String) -> void:
	var heading: Label = _line(box, title)
	heading.add_theme_font_override("font", Lettering.BOLD)
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color(0.8, 0.68, 0.46))


func _shrink(toggle: CheckButton) -> void:
	toggle.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	toggle.custom_minimum_size.x = 340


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
	button.set_meta("title", title)
	button.toggled.connect(func(_on: bool) -> void: _sync_wounds())
	button.pressed.connect(func() -> void:
		if Settings.wound_drops != drops:
			Settings.wound_drops = drops
			Settings.save())
	return button


## Выбранный рисунок ран — не только цветом, но и словом.
func _sync_wounds() -> void:
	for button: Button in [wound_slashes, wound_drops]:
		if button != null:
			button.text = str(button.get_meta("title")) + ("   ·   выбрано" if button.button_pressed else "")


## Переключатель с состоянием словом справа: «вкл» / «выкл» видно и без цвета (#86).
func _toggle(box: VBoxContainer, title: String, apply: Callable) -> CheckButton:
	var toggle: CheckButton = CheckButton.new()
	_toggle_names[toggle] = title
	toggle.toggled.connect(func(on: bool) -> void:
		apply.call(on)
		_sync_toggle(toggle))
	box.add_child(toggle)
	_sync_toggle(toggle)
	return toggle


func _sync_toggle(toggle: CheckButton) -> void:
	toggle.text = "%s   ·   %s" % [_toggle_names[toggle], "вкл" if toggle.button_pressed else "выкл"]
	var color: Color = KEY_TEXT if toggle.button_pressed else Color(0.72, 0.68, 0.62)
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		toggle.add_theme_color_override(state, color)


## Подзаголовок группы и сетка «клавиша — действие» под ним.
func _group(box: VBoxContainer, title: String) -> GridContainer:
	var heading: Label = _line(box, title)
	heading.add_theme_font_override("font", Lettering.BOLD)
	heading.add_theme_font_size_override("font_size", 17)
	heading.add_theme_color_override("font_color", Color(0.8, 0.68, 0.46))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 5)
	box.add_child(grid)
	return grid


## Одна команда — одна строка: плашки клавиш (сочетание — через «+») и действие словами.
func _key_row(grid: GridContainer, keys: String, action: String) -> Label:
	var cell: HBoxContainer = HBoxContainer.new()
	cell.custom_minimum_size.x = KEY_COLUMN
	cell.alignment = BoxContainer.ALIGNMENT_END
	cell.add_theme_constant_override("separation", 4)
	grid.add_child(cell)
	_fill_keys(cell, keys)
	var text: Label = Label.new()
	text.text = action
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(text)
	return text


func _fill_keys(cell: HBoxContainer, keys: String) -> void:
	for child: Node in cell.get_children():
		cell.remove_child(child)
		child.queue_free()
	# «Shift + ЛКМ» — сочетание, «Пробел или ЛКМ» — любая из двух: связки пишутся между плашками.
	for word: String in keys.replace(" + ", "\n+\n").replace(" или ", "\nили\n").split("\n"):
		if word == "+" or word == "или":
			var link: Label = Label.new()
			link.text = word
			link.add_theme_color_override("font_color", KEY_BORDER.lightened(0.3))
			cell.add_child(link)
		else:
			cell.add_child(_key_chip(word))


func _key_chip(key: String) -> Label:
	var chip: Label = Label.new()
	chip.text = key
	chip.add_theme_color_override("font_color", KEY_TEXT)
	chip.add_theme_font_size_override("font_size", 15)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = KEY_FILL
	style.border_color = KEY_BORDER
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	chip.add_theme_stylebox_override("normal", style)
	return chip


## Клавиши строки в разделе «Бой» — для проверки и для подстановки назначенной клавиши.
func key_texts(cell: HBoxContainer) -> PackedStringArray:
	var out: PackedStringArray = []
	for child: Node in cell.get_children():
		if child is Label and not (child as Label).text in ["+", "или"]:
			out.append((child as Label).text)
	return out


func precise_key_cell() -> HBoxContainer:
	return _precise_keys


func _line(box: VBoxContainer, text: String, heading: bool = false) -> Label:
	var line: Label = Label.new()
	line.text = text
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if heading:
		line.add_theme_font_override("font", Lettering.TITLE)
		line.add_theme_font_size_override("font_size", 26)
		line.add_theme_color_override("font_color", Color(0.92, 0.78, 0.5))
	box.add_child(line)
	return line


func refresh() -> void:
	Settings.load_once()
	if reset_button != null:
		reset_button.text = RESET
	wound_slashes.set_pressed_no_signal(not Settings.wound_drops)
	wound_drops.set_pressed_no_signal(Settings.wound_drops)
	wasd.set_pressed_no_signal(Settings.wasd)
	reading_choice.select(Settings.TEXT_SIZES.find(Settings.text_percent))
	slow.set_pressed_no_signal(Settings.slow_needle)
	calm.set_pressed_no_signal(Settings.calm_flashback)
	wound_shake.set_pressed_no_signal(Settings.wound_shake)
	forgiving.set_pressed_no_signal(Settings.forgiving)
	perf.set_pressed_no_signal(Settings.perf_monitor)
	grade.set_pressed_no_signal(Settings.paper_grade)
	pause_unfocused.set_pressed_no_signal(Settings.pause_unfocused)
	auto_end.set_pressed_no_signal(Settings.auto_end_turn)
	sound_unfocused.set_pressed_no_signal(Settings.sound_unfocused)
	mono.set_pressed_no_signal(Settings.mono)
	vsync.set_pressed_no_signal(Settings.vsync)
	for toggle: CheckButton in [wasd, slow, calm, wound_shake, forgiving, grade, perf, auto_end, pause_unfocused, sound_unfocused, mono, vsync]:
		_sync_toggle(toggle)
	for bus: String in sliders:
		(sliders[bus] as HSlider).set_value_no_signal(roundf(float(Settings.volume[bus]) * 100.0))
		((sliders[bus] as HSlider).get_parent().get_child(1) as Label).text = "%d%%" % roundi(float(Settings.volume[bus]) * 100.0)
	msaa_choice.select(Settings.MSAA_CHOICES.find(Settings.msaa))
	shadow_choice.select(Settings.SHADOW_CHOICES.find(Settings.shadows))
	scale_choice.select(Settings.SCALE_CHOICES.find(Settings.render_scale))
	mode_choice.select(Settings.MODE_CHOICES.find(Settings.window_mode))
	size_choice.select(Settings.SIZE_CHOICES.find(Settings.window_size))
	fps_choice.select(Settings.FPS_CHOICES.find(Settings.max_fps))
	_sync_wounds()
	_fill_keys(_precise_keys, OS.get_keycode_string(Settings.precise_keycode()))
	listening = false
	log_info.text = "Если заметишь ошибку, можешь сам прислать последний файл session_…jsonl и описание. Игра ничего не отправляет."
	precise.text = "Точный бросок   ·   %s   —   изменить клавишу" % OS.get_keycode_string(Settings.precise_keycode())


## Не подменяем другие команды, в том числе Shift (только бег).
func rebind(code: Key) -> void:
	if code == KEY_ESCAPE:
		refresh()
		return
	if code == KEY_5 or code == KEY_HOME:
		precise.text = ("Занято · действие 5" if code == KEY_5 else "Занято · камера к Ною") + " · Esc — отмена"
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
