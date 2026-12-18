class_name PauseMenu
extends CanvasLayer
## Пауза по Esc (#324, решение автора 18.12): мир стоит, все застывают. Кнопки: продолжить, настройки,
## начать жизнь заново (к точке возврата — откатывается всё, и мир, и память Ноя), выйти в главное
## меню (так же — с пробуждения), выйти на рабочий стол (сохраняется миг выхода). Откат и меню —
## со второго нажатия. Оформление — потом. Только интерфейс: мира не меняет, кроме выбранного выхода.

const Ink = preload("res://scenes/exploration/ink.gd")

signal resumed
signal settings_wanted

const RESTART: String = "Начать жизнь заново"
const RESTART_SURE: String = "Да, заново"
const TO_MENU: String = "Выйти в главное меню"
const TO_MENU_SURE: String = "Да, в меню"
const ROLLBACK_WARNING: String = "Всё, что было после пробуждения, пропадёт: и в мире, и в памяти Ноя."
const QUIT_NOTE: String = "Нужно уйти срочно — выходи на рабочий стол: игра сохранит этот миг."

var continue_button: Button
var settings_button: Button
var restart_button: Button
var menu_button: Button
var quit_button: Button
var message: Label
## Какая кнопка ждёт подтверждения: "", "restart" или "menu".
var confirming: String = ""
## Затухание экрана перед выходом и откатом (#333); нет — без затухания.
var fade: ScreenFade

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


func _ready() -> void:
	layer = 35
	visible = false
	process_mode = Node.PROCESS_MODE_ALWAYS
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
	box.custom_minimum_size.x = 380
	box.add_theme_constant_override("separation", 10)
	frame.add_child(box)
	Ink.line(box, "Пауза", 40).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	continue_button = _button(box, "Продолжить", close)
	settings_button = _button(box, "Настройки", func() -> void:
		close()
		settings_wanted.emit())
	restart_button = _button(box, RESTART, func() -> void: choose("restart"))
	menu_button = _button(box, TO_MENU, func() -> void: choose("menu"))
	quit_button = _button(box, "Выйти на рабочий стол", func() -> void: _after_fade(_quit))
	message = Ink.line(box, "", 16, Ink.GOLD)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD
	message.custom_minimum_size = Vector2(380, 70)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func _button(box: VBoxContainer, text: String, act: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 44
	Ink.style(b)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(act)
	box.add_child(b)
	return b


func open() -> void:
	_reset()
	visible = true
	continue_button.grab_focus()


func close() -> void:
	if not visible:
		return
	visible = false
	_reset()
	resumed.emit()


## Откат жизни и выход в меню — только со второго нажатия, с предупреждением.
func choose(what: String) -> void:
	if confirming != what:
		_reset()
		confirming = what
		(restart_button if what == "restart" else menu_button).text = RESTART_SURE if what == "restart" else TO_MENU_SURE
		message.text = ROLLBACK_WARNING + "\n" + QUIT_NOTE
		return
	visible = false
	_after_fade((_restart if what == "restart" else _to_menu))


func _after_fade(act: Callable) -> void:
	if fade == null:
		act.call()
	else:
		fade.to_black("", act)


func _reset() -> void:
	confirming = ""
	restart_button.text = RESTART
	menu_button.text = TO_MENU
	message.text = ""


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key: InputEventKey = event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		if confirming != "":
			_reset()
		else:
			close()
