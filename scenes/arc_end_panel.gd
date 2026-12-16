class_name ArcEndPanel
extends ColorRect
## Итог арки (вынесено из hud.gd, #198): исход, текст, эпилог по условиям, исходы арки (найденные —
## названием, остальные — силуэтом) и выбор, что дальше. Только интерфейс: читает запись летописи
## и LoopManager, выбор отдаёт сигналом.

signal choice(kind: String)

## Шрифт с засечками (Hud задаёт свой).
var font: Font
var _box: VBoxContainer


func _init() -> void:
	color = Color(0.04, 0.035, 0.03, 0.97)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_box = VBoxContainer.new()
	_box.custom_minimum_size = Vector2(760, 0)
	_box.add_theme_constant_override("separation", 12)
	center.add_child(_box)
	visible = false


func show_record(record: Dictionary, debug: bool) -> void:
	for c: Node in _box.get_children():
		c.queue_free()
	var ink: Color = Color(0.88, 0.82, 0.7)
	_box.add_child(_serif(ArcData.arc_title(str(record["arc"])), 17, Color(0.6, 0.55, 0.45)))
	if bool(record.get("limit", false)):
		_box.add_child(_serif("Ной больше не может.", 19, Color(0.7, 0.45, 0.4)))
	_box.add_child(_serif(str(record["title"]), 34, Color(0.92, 0.78, 0.5)))
	if str(record["text"]) != "":
		_box.add_child(_serif(str(record["text"]), 20, ink))
	for line: Variant in record["epilogue"]:
		_box.add_child(_serif(str(line), 19, Color(0.78, 0.74, 0.66)))
	_box.add_child(HSeparator.new())
	_box.add_child(_serif("Чем это могло кончиться", 15, Color(0.55, 0.5, 0.42)))
	for o: Dictionary in Outcomes.board(str(record["outcome"])):
		var text: String = str(o["title"]) if bool(o["found"]) else "· · · · · ·"
		var c2: Color = Color(0.92, 0.78, 0.5) if bool(o["current"]) else (ink if bool(o["found"]) else Color(0.4, 0.37, 0.32))
		_box.add_child(_serif(text, 18, c2))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_box.add_child(row)
	var go: Button = Button.new()
	go.text = "Дальше" if LoopManager.has_next_arc() else "Новое прохождение"
	go.pressed.connect(func() -> void: choice.emit("next" if LoopManager.has_next_arc() else "new_game"))
	row.add_child(go)
	if LoopManager.can_restart_arc():
		_button(row, "Начать арку заново", "restart_arc")
	if LoopManager.can_forgive():
		_button(row, "Назад на неделю", "forgive")
	if debug:
		_button(row, "Сохранить путь (отладка)", "save_path")
	visible = true


func _button(row: HBoxContainer, text: String, kind: String) -> void:
	var b: Button = Button.new()
	b.text = text
	b.pressed.connect(func() -> void: choice.emit(kind))
	row.add_child(b)


func _serif(text: String, font_size: int, c: Color) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(760.0, 0)
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", c)
	return l
