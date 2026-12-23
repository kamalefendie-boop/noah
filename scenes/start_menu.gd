class_name StartMenu
extends CanvasLayer
## До входа в мир читаем только наличие файлов. Проверка содержимого — в LoopManager.
signal chosen(fresh: bool)

const Ink = preload("res://scenes/exploration/ink.gd")
## Высота портрета и стоп-кадра в меню.
const PICTURE_HEIGHT: float = 112.0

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
var _frame: Control
var _quit: Callable = func() -> void: get_tree().quit()
## #333: фон и музыка (MenuBackdrop, места под файлы — data/menu.json), затухание (ScreenFade — даёт
## главная сцена), номер сборки и «Сообщить об ошибке», выбор пролога, стоп-кадр сохранения.
var backdrop: MenuBackdrop
var fade: ScreenFade
var report_button: Button
var build_label: Label
var shot: TextureRect
var _portrait: TextureRect
## «Новая игра» после пройденного пролога: игрок выбирает, с пролога или сразу в лагерь.
var choosing_prologue: bool = false
var back_button: Button
## Звуки кнопок (#344): места под файлы — data/menu.json; нет файла — тишина.
var sounds: MenuSounds
var skip_prologue: bool = false
## «Сообщить об ошибке» (#348): собрать архив-отчёт; подменяется в тестах.
var _report: Callable = func() -> String:
	var path: String = BugReport.collect()
	BugReport.show(path)
	return path


func _ready() -> void:
	layer = 40
	backdrop = MenuBackdrop.new()
	add_child(backdrop)
	sounds = MenuSounds.new()
	add_child(sounds)
	var page: Control = Control.new()
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = Theme.new()
	page.theme.default_font = Ink.font()
	add_child(page)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	# Столбец слева (#347): справа остаётся видно лагерь. Своей рамки нет — темноту под ним даёт фон.
	var frame: MarginContainer = MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	frame.add_theme_constant_override("margin_left", 64)
	page.add_child(frame)
	_frame = frame
	var box: VBoxContainer = VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.custom_minimum_size.x = 364
	box.add_theme_constant_override("separation", 10)
	frame.add_child(box)
	var logo: Texture2D = MenuBackdrop.logo()
	if logo != null:
		var mark: TextureRect = TextureRect.new()
		mark.name = "logo"
		mark.texture = logo
		mark.custom_minimum_size = Vector2(364, 110)
		mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mark.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		box.add_child(mark)
	else:
		var title: Label = Ink.line(box, MenuBackdrop.title(), Lettering.LOGO)
		title.name = "title"
		title.add_theme_font_override("font", Lettering.TITLE)
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Лицо Ноя — по стрессу из сохранения (#347), рядом — стоп-кадр места (#340). Высота строки одна,
	# есть кадр или нет: кнопки не прыгают.
	var faces: HBoxContainer = HBoxContainer.new()
	faces.alignment = BoxContainer.ALIGNMENT_CENTER
	faces.add_theme_constant_override("separation", 10)
	box.add_child(faces)
	_portrait = _picture(Vector2(PICTURE_HEIGHT * 0.8, PICTURE_HEIGHT))
	_portrait.texture = Portraits.texture("noah", saved_face())
	faces.add_child(_portrait.get_parent())
	shot = _picture(Vector2(PICTURE_HEIGHT * 16.0 / 9.0, PICTURE_HEIGHT))
	shot.name = "shot"
	shot.get_parent().visible = false
	shot.visible = false
	faces.add_child(shot.get_parent())
	_message = Ink.line(box, "", 17, Ink.GOLD)
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD  # длинная строка не раздвигает рамку (#348)
	_message.custom_minimum_size.x = 364
	_message.custom_minimum_size.y = 48
	_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_primary = _button(box)
	_secondary = _button(box)
	_primary.pressed.connect(_first)
	_secondary.pressed.connect(_second)
	# «Назад» в выборе пролога (#342, Ж5): с одной мышью из выбора тоже есть выход.
	back_button = _button(box, "back")
	back_button.text = "Назад"
	back_button.visible = false
	back_button.pressed.connect(func() -> void: SessionLog.menu("start", "back"))
	back_button.pressed.connect(_choices)
	settings_button = _button(box)
	settings_button.text = "Настройки"
	settings_button.pressed.connect(func() -> void: SessionLog.menu("start", "settings"))
	settings_button.pressed.connect(open_settings)
	exit_button = _button(box)
	exit_button.text = "Выход"
	exit_button.pressed.connect(func() -> void:
		SessionLog.menu("start", "exit")
		_leave_game())
	report_button = _button(box)
	report_button.text = "Помощь · сообщить об ошибке"
	report_button.add_theme_font_size_override("font_size", 16)
	report_button.custom_minimum_size.y = 34
	report_button.pressed.connect(func() -> void: SessionLog.menu("start", "report"))
	report_button.pressed.connect(report_bug)
	build_label = Label.new()
	build_label.name = "build"
	build_label.text = "сборка " + SessionLog.build_version()
	build_label.add_theme_font_size_override("font_size", 14)
	build_label.add_theme_color_override("font_color", Color("8a7a5c"))
	build_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	build_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	build_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	build_label.position -= Vector2(14, 10)
	page.add_child(build_label)
	# Управление — раздел в «Настройках» (#328), не памяткой здесь.
	_build_settings(center)
	_choices()


## Картинка в тонкой оправе; оправа — её родитель.
static func _picture(area: Vector2) -> TextureRect:
	var edge: PanelContainer = PanelContainer.new()
	edge.add_theme_stylebox_override("panel", Ink.panel(Ink.INK, Color("927144"), 3))
	edge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var picture: TextureRect = TextureRect.new()
	picture.custom_minimum_size = area
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	edge.add_child(picture)
	return picture


## Лицо Ноя по стрессу в сохранении — стадия та же, что в игре (высшая достигнутая); нет файла — спокойное.
static func saved_face() -> String:
	var head: Variant = SaveFile.read(LoopManager.save_path).get("head")
	var stages: Array = Growth.stages
	if not (head is Dictionary) or stages.is_empty():
		return "normal"
	var stress: Variant = (head as Dictionary).get("stress", 0)
	var top: Variant = (head as Dictionary).get("top_stage", -1)
	var index: int = 0
	for i: int in range(stages.size()):
		if (stress is float or stress is int) and int(stress) >= int((stages[i] as Dictionary)["from"]):
			index = i
	if top is float or top is int:
		index = clampi(maxi(index, int(top)), 0, stages.size() - 1)
	return str((stages[index] as Dictionary)["id"])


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
	sounds.attach(back, "back")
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
	var line: String = "Жизнь %d · %s день, %s" % [int(life), DayTasks.day_words(int(t["day"])),
			str(DayTasks.PARTS[Clock.day_part(int(step))])]
	var played: Variant = head.get("play_seconds", 0)
	var more: PackedStringArray = []
	if (played is float or played is int) and int(played) >= 60:
		more.append("в игре " + played_words(int(played)))
	var when: String = last_played_words()
	if when != "":
		more.append(when)
	return line if more.is_empty() else line + "\n" + " · ".join(more)


## «2 ч 05 мин», «14 мин».
static func played_words(seconds: int) -> String:
	var minutes: int = seconds / 60
	return "%d ч %02d мин" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d мин" % minutes


## Когда играли последний раз — время записи файла сохранения, по часам компьютера: «18.12.2026, 14:05».
static func last_played_words() -> String:
	var path: String = ProjectSettings.globalize_path(LoopManager.save_path)
	if not FileAccess.file_exists(path):
		return ""
	var unix: int = FileAccess.get_modified_time(path) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d: Dictionary = Time.get_datetime_dict_from_unix_time(unix)
	return "%02d.%02d.%d, %02d:%02d" % [int(d["day"]), int(d["month"]), int(d["year"]), int(d["hour"]), int(d["minute"])]


func _button(box: VBoxContainer, sound: String = "press") -> Button:
	var button: Button = Button.new()
	sounds.attach(button, sound)
	button.custom_minimum_size.y = 46
	Ink.style(button)
	button.add_theme_font_size_override("font_size", 21)
	button.add_theme_color_override("font_disabled_color", Color("9a9488"))
	button.add_theme_stylebox_override("disabled", Ink.panel(Ink.INK, Color("443e33"), 6))
	var focus: StyleBoxFlat = Ink.panel(Color.TRANSPARENT, Ink.GOLD, 6)
	focus.set_border_width_all(2)
	button.add_theme_stylebox_override("focus", focus)
	# Одна подсветка (#342, Ж1): мышь переводит фокус клавиатуры на себя.
	button.mouse_entered.connect(func() -> void:
		if not button.disabled and button.focus_mode != Control.FOCUS_NONE:
			button.grab_focus())
	box.add_child(button)
	return button


## Стрелки ходят по видимым кнопкам по кругу (#342, Ж1): с последней вниз — на первую.
static func ring(buttons: Array[Button]) -> void:
	var live: Array[Button] = []
	for b: Button in buttons:
		if b.visible and not b.disabled and b.focus_mode != Control.FOCUS_NONE:
			live.append(b)
	for i: int in live.size():
		var b: Button = live[i]
		b.focus_neighbor_bottom = b.get_path_to(live[(i + 1) % live.size()])
		b.focus_neighbor_top = b.get_path_to(live[(i - 1 + live.size()) % live.size()])
		b.focus_next = b.focus_neighbor_bottom
		b.focus_previous = b.focus_neighbor_top


## Вид кнопки меню: обычный или красный — для необратимого (#342, Ж4).
static func _plain(b: Button, risk: bool = false) -> void:
	Ink.style(b, risk)
	b.add_theme_font_size_override("font_size", 21)


func _ring() -> void:
	ring([_primary, _secondary, back_button, settings_button, exit_button, report_button])


func _choices() -> void:
	_confirming = false
	choosing_prologue = false
	var state: String = LoopManager.save_state()
	var available: bool = LoopManager.has_save_files() and state != "old"
	for b: Button in [_secondary, settings_button, exit_button, report_button]:
		b.disabled = false
		b.visible = true
	back_button.visible = false
	_plain(_primary)
	_primary.text = "Продолжить"
	_primary.disabled = not available
	# Без сохранений «Продолжить» не видна (#342, Ж3); у старого и битого — серая, есть что объяснить.
	_primary.visible = LoopManager.has_save_files()
	_primary.focus_mode = Control.FOCUS_ALL if available else Control.FOCUS_NONE
	_secondary.text = "Новая игра"
	_secondary.add_theme_color_override("font_color", Color("ffe2a5") if not available else Color("ebd9bb"))
	_portrait.texture = Portraits.texture("noah", saved_face() if available else "normal")
	var summary: String = save_summary() if available else ""
	_message.text = ("Игра сохраняется автоматически" if summary == "" else summary) if available \
			else ""
	if state == "old":
		_message.text = OLD_SAVE
	elif state == "broken":
		_message.text = BROKEN_SAVE
		_primary.disabled = true
		_primary.focus_mode = Control.FOCUS_NONE
		available = false
	elif LoopManager.backup_only():
		_message.text = BACKUP_SAVE
	elif _failed:
		_message.text = "Не удалось загрузить игру.\nСохранение не изменено."
	elif available and not FileAccess.file_exists(LoopManager.save_path):
		_message.text = "Доступна резервная копия"
	_show_shot(available and state == "ok" and not LoopManager.backup_only())
	_ring()
	(_primary if available else _secondary).grab_focus()


const BROKEN_SAVE: String = "Сохранение повреждено, продолжить нельзя.\nНачни новую игру — прежний файл сохранится копией. Пришли отчёт."
const BACKUP_SAVE: String = "Основное сохранение повреждено.\nБудет загружена резервная копия — более ранний миг."
const OLD_SAVE: String = "Сохранение от старой версии игры.\n«Новая игра» начнёт заново."
const PROLOGUE_ASK: String = "Пролог уже пройден.\nНачать с него или сразу в лагерь?"
const LOADING: String = "Загрузка…"


## Стоп-кадр места, где Ной остановился (#333, #340), рядом с портретом; нет кадра — один портрет.
func _show_shot(on: bool) -> void:
	var img: Image = null
	if on and FileAccess.file_exists(LoopManager.shot_path()):
		img = Image.load_from_file(LoopManager.shot_path())
	shot.visible = img != null and not img.is_empty()
	(shot.get_parent() as Control).visible = shot.visible
	if shot.visible:
		shot.texture = ImageTexture.create_from_image(img)


func _first() -> void:
	SessionLog.menu("start", first_code())  # что нажато (#345)
	if choosing_prologue:
		_begin(true, false)  # с пролога
	elif _confirming:
		_new_game()
	else:
		_begin(false, false)


## Новая игра: пролог уже пройден и в арке он есть — спросить, иначе сразу.
func _new_game() -> void:
	if Settings.prologue_seen and Prologue.enabled:
		choosing_prologue = true
		_confirming = false
		_message.text = PROLOGUE_ASK
		_primary.disabled = false
		_primary.focus_mode = Control.FOCUS_ALL
		_primary.visible = true
		_plain(_primary)
		_primary.text = "С пролога"
		_secondary.text = "Сразу в лагерь"
		back_button.visible = true
		for b: Button in [settings_button, exit_button, report_button]:
			b.visible = false
		_ring()
		_primary.grab_focus()
		return
	_begin(true, false)


## Выбор сделан: «Загрузка…», экран гаснет вместе с музыкой, потом главная сцена грузит мир.
func _begin(fresh: bool, skip: bool) -> void:
	skip_prologue = skip
	for b: Button in [_primary, _secondary, back_button, settings_button, exit_button, report_button]:
		b.disabled = true
	# Новая игра (#341): пока собирается мир, на чёрном — главное правило сохранений, двумя строками.
	var words: String = loading_words(fresh)
	_message.text = words if fade == null else ""  # надпись одна — на затухании, не поверх столбца
	backdrop.fade_music(ScreenFade.seconds())
	if fade == null:
		chosen.emit(fresh)
		return
	fade.eyes = not fresh  # «Продолжить» — пробуждение: экран откроется, как глаза (#347)
	fade.to_black(words, func() -> void: chosen.emit(fresh))


const SAVE_RULES: String = "Игра сохраняется сама. Запасных сохранений нет.\nСрочно уйти — выход на рабочий стол сохранит этот миг."


## Что написано на экране загрузки: у новой игры — ещё правило сохранений.
static func loading_words(fresh: bool) -> String:
	return LOADING + "\n\n" + SAVE_RULES if fresh else LOADING


## Выход: экран и музыка гаснут, потом игра закрывается.
func _leave_game() -> void:
	backdrop.fade_music(ScreenFade.seconds())
	if fade == null:
		_quit.call()
	else:
		fade.to_black("", func() -> void: _quit.call())


## «Сообщить об ошибке» (#333, #348): собрать архив на рабочем столе и сказать, кому прислать.
func report_bug() -> void:
	_message.text = BugReport.done_words(str(_report.call()))


## Код нажатой первой и второй кнопки для лога сессии (#345): одна кнопка — разный смысл по шагу.
func first_code() -> String:
	return "from_prologue" if choosing_prologue else ("replace_confirm" if _confirming else "continue")


func second_code() -> String:
	if choosing_prologue:
		return "skip_prologue"
	if _confirming:
		return "replace_cancel"
	return "new_game_ask" if LoopManager.has_save_files() and LoopManager.save_state() != "old" else "new_game"


func _second() -> void:
	SessionLog.menu("start", second_code())
	if choosing_prologue:
		_begin(true, true)  # сразу в лагерь
	elif _confirming:
		_choices()
	elif LoopManager.has_save_files() and LoopManager.save_state() != "old":
		# На месте «Новой игры» теперь отмена: двойной щелчок не сотрёт прохождение.
		_confirming = true
		_message.text = replace_words()
		_primary.disabled = false
		_primary.focus_mode = Control.FOCUS_ALL
		_primary.text = REPLACE
		_plain(_primary, true)
		_secondary.text = KEEP
		_ring()
		_secondary.grab_focus()
	else:
		_new_game()


const REPLACE: String = "Заменить и начать"
const KEEP: String = "Оставить"


## Что пропадёт при новой игре (#342, Ж4): «Начать заново?\nПрохождение заменится: жизнь 3, в игре 2 ч 05 мин».
static func replace_words() -> String:
	var data: Dictionary = SaveFile.read(LoopManager.save_path)
	var head: Dictionary = data.get("head", {}) if data.get("head") is Dictionary else {}
	var parts: PackedStringArray = []
	var life: Variant = head.get("life")
	if life is float or life is int:
		parts.append("жизнь %d" % int(life))
	var played: Variant = head.get("play_seconds", 0)
	if (played is float or played is int) and int(played) >= 60:
		parts.append("в игре " + played_words(int(played)))
	if parts.is_empty():
		return "Начать заново?\nТекущее прохождение заменится."
	return "Начать заново?\nПрохождение заменится: " + ", ".join(parts) + "."


func _input(event: InputEvent) -> void:
	if visible and not (settings_open() and settings.listening):
		sounds.nav(event)
	if settings_open():
		var key: InputEventKey = event as InputEventKey
		if settings.listening and key != null and key.pressed and not key.echo:
			get_viewport().set_input_as_handled()
			settings.rebind(key.keycode)
		elif event.is_action_pressed("ui_cancel"):
			get_viewport().set_input_as_handled()
			close_settings()
		return
	if (_confirming or choosing_prologue) and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_choices()


func load_failed() -> void:
	_failed = true
	_choices()
	if fade != null:
		fade.eyes = false
		fade.from_black()
