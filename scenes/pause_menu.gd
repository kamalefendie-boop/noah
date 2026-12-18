class_name PauseMenu
extends CanvasLayer
## Пауза по Esc (#324, решение автора 18.12): мир стоит, все застывают. Кнопки: продолжить, настройки,
## выйти на рабочий стол (сохраняется миг выхода), вернуться к пробуждению и выйти в меню (оба —
## откат мира и памяти Ноя к последнему возврату), собрать отчёт об ошибке.
## Аудит 18.12 (#348): откат подтверждается отдельной кнопкой, а на месте нажатой встаёт «Отмена» —
## двойной щелчок или Enter-Enter ничего не откатывают; предупреждение называет, сколько пропадёт;
## нет точки возврата или с пробуждения меньше минуты — подтверждать нечего.
## Оформление — потом. Только интерфейс: мира не меняет, кроме выбранного выхода.

const Ink = preload("res://scenes/exploration/ink.gd")

signal resumed
signal settings_wanted

const RESTART: String = "Вернуться к пробуждению"
const TO_MENU: String = "Выйти в меню — с пробуждения"
const TO_MENU_PLAIN: String = "Выйти в главное меню"
const QUIT: String = "Выйти на рабочий стол"
const QUIT_NOTE: String = "Игра сохранит этот миг — можно уйти срочно."
const CANCEL: String = "Отмена"
const RESTART_SURE: String = "Да, вернуться к пробуждению"
const TO_MENU_SURE: String = "Да, выйти в меню"
const REPORT: String = "Собрать отчёт об ошибке"
## Меньше этого с пробуждения — потерь нет, подтверждение не спрашиваем.
const FREE_SECONDS: int = 60

var continue_button: Button
var settings_button: Button
var quit_button: Button
var restart_button: Button
var menu_button: Button
var report_button: Button
var confirm_button: Button
var message: Label
## Какая кнопка ждёт подтверждения: "", "restart" или "menu".
var confirming: String = ""
## Затухание экрана перед выходом и откатом (#333); нет — без затухания.
var fade: ScreenFade
## Что пропадёт при откате (LoopManager.rollback_loss) — читается при открытии; подменяется в тестах.
var loss: Dictionary = {}
var _loss_of: Callable = func() -> Dictionary: return LoopManager.rollback_loss()

## Выходы. Подменяются в тестах.
var _restart: Callable = func() -> void: LoopManager.restart_from_point()
var _to_menu: Callable = func() -> void:
	LoopManager.leave_to_menu()
	Clock.running = false
	LoopManager.booted = false
	get_tree().reload_current_scene()
var _quit: Callable = func() -> void:
	LoopManager.save()
	get_tree().quit()
var _report: Callable = func() -> String:
	var path: String = BugReport.collect()
	BugReport.show(path)
	return path
## Звуки кнопок (#344), как в главном меню.
var sounds: MenuSounds


func _ready() -> void:
	layer = 35
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	sounds = MenuSounds.new()
	add_child(sounds)
	var shade: ColorRect = ColorRect.new()
	shade.color = Color(0.06, 0.05, 0.04, 0.72)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.theme = Theme.new()
	shade.theme.default_font = Ink.font()
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Ink.panel(Ink.INK, Color("927144"), 18))
	center.add_child(frame)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = 400
	box.add_theme_constant_override("separation", 8)
	frame.add_child(box)
	Ink.line(box, "Пауза", 40).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	continue_button = _button(box, "Продолжить", func() -> void: close("continue"))
	settings_button = _button(box, "Настройки", func() -> void:
		close("settings")
		settings_wanted.emit())
	_gap(box)
	quit_button = _button(box, QUIT, func() -> void:
		SessionLog.pause_closed("desktop")
		_after_fade(_quit))
	var note: Label = Ink.line(box, QUIT_NOTE, 15, Color("b8a37c"))
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gap(box)
	restart_button = _button(box, RESTART, func() -> void: choose("restart"))
	menu_button = _button(box, TO_MENU, func() -> void: choose("menu"))
	message = Ink.line(box, "", 16, Ink.GOLD)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(400, 0)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	confirm_button = _button(box, "", confirm)
	Ink.style(confirm_button, true)
	confirm_button.add_theme_font_size_override("font_size", 18)
	confirm_button.visible = false
	_gap(box)
	report_button = _button(box, REPORT, func() -> void:
		SessionLog.menu("pause", "report")
		message.text = BugReport.done_words(str(_report.call())))
	report_button.add_theme_font_size_override("font_size", 16)
	report_button.custom_minimum_size.y = 34


func _button(box: VBoxContainer, text: String, act: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	Ink.style(b)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(act)
	sounds.attach(b)
	b.mouse_entered.connect(func() -> void:  # одна подсветка (#342, Ж1)
		if not b.disabled and b.visible:
			b.grab_focus())
	box.add_child(b)
	return b


func _ring() -> void:
	StartMenu.ring([continue_button, settings_button, quit_button, restart_button, menu_button,
			confirm_button, report_button])


func _gap(box: VBoxContainer) -> void:
	var c: Control = Control.new()
	c.custom_minimum_size.y = 8
	box.add_child(c)


func open(why: String = "esc") -> void:
	SessionLog.pause_opened(why)  # сколько раз открыта, отчего и чем закрыта (#345)
	loss = _loss_of.call()
	_reset()
	visible = true
	continue_button.grab_focus()


## how — чем закрыта, для лога сессии (#345): continue, esc, settings.
func close(how: String = "continue") -> void:
	if not visible:
		return
	SessionLog.pause_closed(how)
	visible = false
	_reset()
	resumed.emit()


## Откат подтверждать не нужно: точки нет (выход в меню сохранит миг) или с пробуждения меньше минуты.
func free_rollback() -> bool:
	return not bool(loss.get("point", false)) or int(loss.get("seconds", 0)) < FREE_SECONDS


## Что пропадёт — словами: «23 мин игры, с утра второго дня».
func loss_words() -> String:
	var minutes: int = maxi(1, int(loss.get("seconds", 0)) / 60)
	var played: String = StartMenu.played_words(minutes * 60)
	var step: int = int(loss.get("step", -1))
	if step < 0:
		return "Пропадёт всё с пробуждения: %s игры — и в мире, и в памяти Ноя." % played
	var t: Dictionary = Clock.step_to_time(step)
	return "Пропадёт всё с пробуждения (%s день, %s): %s игры — и в мире, и в памяти Ноя." % [
			DayTasks.day_words(int(t["day"])), str(DayTasks.PARTS[Clock.day_part(step)]), played]


## Первое нажатие — предупреждение: на месте нажатой кнопки «Отмена», подтверждение — отдельной кнопкой
## ниже, остальные кнопки гаснут. Второе нажатие на то же место — отмена.
func choose(what: String) -> void:
	if confirming != "":
		SessionLog.rollback_cancelled(confirming)  # читают ли предупреждение (#345)
		_reset()  # нажата «Отмена» на месте кнопки
		(restart_button if what == "restart" else menu_button).grab_focus()
		return
	SessionLog.menu("pause", what)
	if free_rollback():
		_go(what)
		return
	confirming = what
	var asked: Button = restart_button if what == "restart" else menu_button
	asked.text = CANCEL
	for b: Button in [continue_button, settings_button, quit_button, restart_button, menu_button, report_button]:
		b.disabled = b != asked
	message.text = loss_words()  # что срочный выход сохраняет миг — уже написано под «Выйти на рабочий стол»
	confirm_button.text = RESTART_SURE if what == "restart" else TO_MENU_SURE
	confirm_button.visible = true
	_ring()
	asked.grab_focus()


func confirm() -> void:
	if confirming != "":
		_go(confirming)


func _go(what: String) -> void:
	SessionLog.pause_closed(what)
	visible = false
	_after_fade((_restart if what == "restart" else _to_menu))


func _after_fade(act: Callable) -> void:
	if fade == null:
		act.call()
	else:
		fade.to_black("", act)


func _reset() -> void:
	confirming = ""
	var point: bool = bool(loss.get("point", false))
	restart_button.text = RESTART
	restart_button.visible = point  # нет точки — возвращаться некуда
	menu_button.text = TO_MENU if point else TO_MENU_PLAIN
	for b: Button in [continue_button, settings_button, quit_button, restart_button, menu_button, report_button]:
		b.disabled = false
	confirm_button.visible = false
	message.text = ""
	_ring()


func _input(event: InputEvent) -> void:
	if not visible:
		return
	sounds.nav(event)
	if event.is_action_pressed("ui_cancel"):  # действие, не клавиша (#342, Ж9)
		get_viewport().set_input_as_handled()
		if confirming != "":
			SessionLog.rollback_cancelled(confirming)
			_reset()
		else:
			close("esc")
