class_name ArenaMenu
extends CanvasLayer
## Список пробных боёв и итог боя (#528). Только интерфейс.

signal picked(id: String)
signal left

const SCENE: String = "res://scenes/arena/arena.tscn"
const Ink = preload("res://scenes/exploration/ink.gd")
const TITLE: String = "Пробные бои"
const HINT: String = "Проверка боя без прохождения. Твоё сохранение не меняется."
const RESULTS: Dictionary[String, String] = {
	"win": "Победа", "flee": "Ной ушёл из боя", "quiet": "Бой затих", "death": "Ной погиб"}

var buttons: Array[Button] = []
var _list: PanelContainer
var _result: PanelContainer
var _headline: Label
var _details: Label
var _again: Button
var _last: String = ""


## Кнопка в главном меню: отдельно от его раскладки, в углу.
static func offer(start: StartMenu) -> void:
	if not bool(ArenaSession.data().get("in_menu", false)):
		return
	var b: Button = Button.new()
	b.name = "arena"
	b.text = TITLE
	b.focus_mode = Control.FOCUS_NONE
	Ink.style(b)
	b.add_theme_font_override("font", Ink.font())
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size = Vector2(170, 40)
	b.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	b.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	b.position += Vector2(-18, 18)
	b.pressed.connect(func() -> void: start.get_tree().change_scene_to_file(SCENE))
	start.add_child(b)


func _ready() -> void:
	layer = 45
	process_mode = Node.PROCESS_MODE_ALWAYS
	var page: ColorRect = ColorRect.new()
	page.color = Color(0.05, 0.04, 0.03, 0.66)
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.theme = Theme.new()
	page.theme.default_font = Ink.font()
	add_child(page)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.add_child(center)
	_list = _frame(center)
	_build_list(_list.get_child(0) as VBoxContainer)
	_result = _frame(center)
	_build_result(_result.get_child(0) as VBoxContainer)
	hide()


func _frame(center: CenterContainer) -> PanelContainer:
	var frame: PanelContainer = PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Ink.Print.plate("cover", 18))
	center.add_child(frame)
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	frame.add_child(box)
	return frame


func _build_list(box: VBoxContainer) -> void:
	box.custom_minimum_size.x = 780
	Ink.line(box, TITLE, 34).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Ink.line(box, HINT, 15, Color("b8a37c")).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for f: Dictionary in ArenaSession.fights():
		var id: String = str(f["id"])
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		box.add_child(row)
		var b: Button = _button(row, "%d · %s" % [buttons.size() + 1, f["title"]], func() -> void: picked.emit(id))
		b.custom_minimum_size = Vector2(240, 48)
		b.name = id
		buttons.append(b)
		var note: Label = Ink.line(row, str(f["note"]), 15)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD
		note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		note.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_button(box, "В главное меню", func() -> void: left.emit())


func _build_result(box: VBoxContainer) -> void:
	box.custom_minimum_size.x = 440
	_headline = Ink.line(box, "", 36, Ink.GOLD)
	_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details = Ink.line(box, "", 17)
	_details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_details.autowrap_mode = TextServer.AUTOWRAP_WORD
	_again = _button(box, "Ещё раз", func() -> void: picked.emit(_last))
	_button(box, "Другой бой", show_list)
	_button(box, "В главное меню", func() -> void: left.emit())


func _button(box: Container, text: String, act: Callable) -> Button:
	var b: Button = Button.new()
	b.text = text
	b.custom_minimum_size.y = 42
	Ink.style(b)
	b.add_theme_font_size_override("font_size", 19)
	b.pressed.connect(act)
	box.add_child(b)
	return b


func show_list() -> void:
	_result.hide()
	_list.show()
	show()
	buttons[0].grab_focus()


func show_result(id: String, outcome: String, details: String) -> void:
	_last = id
	_headline.text = str(RESULTS.get(outcome, outcome))
	_details.text = details
	_list.hide()
	_result.show()
	show()
	_again.grab_focus()


## Цифры выбирают бой, пока список открыт.
func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not visible or not _list.visible or key == null or not key.pressed or key.echo:
		return
	var n: int = key.keycode - KEY_1
	if n >= 0 and n < buttons.size():
		get_viewport().set_input_as_handled()
		buttons[n].pressed.emit()
