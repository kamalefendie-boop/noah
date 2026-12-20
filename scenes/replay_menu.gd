class_name ReplayMenu
extends CanvasLayer
## Выбор границы не начинает новую запись. До подтверждения можно просто вернуться в игру.

signal chosen(record: int, target: Replay.Target)
signal closed

var _record: int = -1
var _buttons: Array[Button] = []


func _ready() -> void:
	layer = 30
	hide()
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.025, 0.02, 0.55)
	add_child(shade)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel: PanelContainer = PanelContainer.new()
	var paper: StyleBoxFlat = StyleBoxFlat.new()
	paper.bg_color = Color(0.08, 0.065, 0.05, 0.98)
	paper.border_color = Color(0.64, 0.49, 0.29)
	paper.set_border_width_all(1)
	paper.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", paper)
	center.add_child(panel)
	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = 310
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title: Label = Label.new()
	title.text = "Повторить путь"
	title.add_theme_color_override("font_color", Color(0.95, 0.8, 0.54))
	title.add_theme_font_size_override("font_size", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var help: Label = Label.new()
	help.text = "Остановись в любой момент кликом или клавишей."
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 15)
	box.add_child(help)
	for caption: String in ["До ночи", "До утра", "До боя", "До последнего решения"]:
		var button: Button = Button.new()
		var index: int = _buttons.size()
		button.text = "  %d    %s" % [index + 1, caption]
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.custom_minimum_size.y = 36
		button.pressed.connect(choose.bind(index))
		box.add_child(button)
		_buttons.append(button)
	var cancel: Button = Button.new()
	cancel.text = "Esc    Отмена"
	cancel.flat = true
	cancel.pressed.connect(dismiss)
	box.add_child(cancel)


func open(record: int) -> void:
	_record = record
	_buttons[Replay.Target.FIGHT].visible = Replay.has_fight(record)
	show()


func dismiss() -> void:
	hide()
	closed.emit()


func choose(index: int) -> void:
	if not visible or index < 0 or index >= _buttons.size() or not _buttons[index].visible:
		return
	dismiss()
	chosen.emit(_record, index as Replay.Target)


func key(event: InputEventKey) -> void:
	if not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		dismiss()
	elif event.keycode >= KEY_1 and event.keycode <= KEY_4:
		choose(event.keycode - KEY_1)
