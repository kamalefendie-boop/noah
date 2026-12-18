extends Control
## Подписи и обрамление мирного кадра. Позы, портрет, время и состояния остаются у сцены.
const MainScene = preload("res://scenes/main.gd")
const Ink = preload("ink.gd")

signal sneak_pressed

var _task: Label
var _caption: Label
var _time: Label
var _status: Label
var _light: Label
var _extra: Label
var _gear: HBoxContainer
var _hands: Label
var _pockets: Label
var _knives: Label
var _mode: Button
var _eye: Control
var _activity: Label
## В бою та же полоса Ноя (#85): портрет, раны, состояния, вещи — на тех же местах; без поручения,
## часов, света и кнопки «Красться».
var combat: bool = false
var _em: Font = Ink.font()


func setup(source: Label, eye: Control, wait_hint: Label) -> void:
	_eye = eye
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = _em
	_caption = Ink.line(self, "П О Р У Ч Е Н И Е", 12, Ink.GOLD)
	_caption.position = Vector2(64, 20)
	# Та же отрисовка, что и у края кадра, только без стрелки направления.
	var flag: EdgeMarks = EdgeMarks.new()
	flag.mouse_filter = MOUSE_FILTER_IGNORE
	flag.marks.append({"pos": Vector2(-24, 12), "dir": Vector2.ZERO, "edge": false, "mark": "⚑"})
	_caption.add_child(flag)
	_task = source
	_task.add_theme_font_override("font", _em)
	_task.add_theme_font_size_override("font_size", 19)
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task.max_lines_visible = 3
	_task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_task.mouse_filter = MOUSE_FILTER_STOP
	_task.position = Vector2(64, 40)
	_time = Ink.line(self, "", 16)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.set_anchors_preset(PRESET_TOP_RIGHT)
	_time.grow_horizontal = GROW_DIRECTION_BEGIN
	_time.size.x = 226
	_time.position = Vector2(size.x - 225, 67)
	# Дуга остаётся свободной на всём пути солнца и месяца.
	wait_hint.text = "Z — подождать"
	wait_hint.add_theme_font_override("font", _em)
	wait_hint.add_theme_font_size_override("font_size", 15)
	wait_hint.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	wait_hint.position.y = 83
	wait_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var nameplate: Label = Ink.line(self, "Ной", 24)
	nameplate.set_anchors_preset(PRESET_BOTTOM_LEFT)
	nameplate.position = Vector2(131, size.y - 115)
	_status = Ink.line(self, "", 16)
	_light = Ink.line(self, "", 16)
	_extra = Ink.line(self, "", 15, Ink.GOLD)
	for l: Label in [_status, _light, _extra]:
		l.set_anchors_preset(PRESET_BOTTOM_LEFT)
		l.mouse_filter = MOUSE_FILTER_STOP
	_status.position = Vector2(160, size.y - 72)
	_light.position = Vector2(160, size.y - 44)
	_extra.position = Vector2(131, size.y - 21)
	_gear = HBoxContainer.new()
	_gear.mouse_filter = MOUSE_FILTER_STOP
	_gear.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_gear.add_theme_constant_override("separation", 16)
	add_child(_gear)
	_hands = _slot("Руки", 1.0)
	_pockets = _slot("Карманы", 1.5)
	_knives = _slot("Ножи", 0.4)
	_activity = Ink.line(self, "", 14, Ink.GOLD)
	_activity.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_activity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_activity.grow_horizontal = GROW_DIRECTION_BEGIN
	_activity.position = Vector2(size.x - 244, size.y - 80)
	_activity.size.x = 220
	for label: Label in [_activity, _extra]:
		label.clip_text = true
		label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		label.mouse_filter = MOUSE_FILTER_STOP
	_mode = Button.new()
	_mode.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	_mode.focus_mode = FOCUS_NONE
	Ink.style(_mode)
	_mode.add_theme_font_size_override("font_size", 17)
	_mode.pressed.connect(func() -> void: sneak_pressed.emit())
	add_child(_mode)
	resized.connect(_layout)
	_layout()


## Длинное название сокращается только в своей колонке. Подсказка сохраняет полный список.
func _slot(title: String, weight: float) -> Label:
	var slot: VBoxContainer = VBoxContainer.new()
	slot.alignment = BoxContainer.ALIGNMENT_CENTER
	slot.size_flags_horizontal = SIZE_EXPAND_FILL
	slot.size_flags_stretch_ratio = weight
	slot.add_theme_constant_override("separation", 0)
	_gear.add_child(slot)
	var heading: Label = Ink.line(slot, title, 14, Ink.GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var value: Label = Ink.line(slot, "", 16)
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	value.clip_text = true
	value.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	value.mouse_filter = MOUSE_FILTER_STOP
	return value


func _layout() -> void:
	_task.size = Vector2(clampf(size.x * 0.35, 240, 520), 0)
	_gear.size = Vector2(clampf(size.x - 620, 280, 640), 40)
	_gear.position = Vector2((size.x - _gear.size.x) * 0.5, size.y - 61)
	_extra.size.x = maxf(120, _gear.position.x - 143)
	_mode.size = Vector2(154, 36)
	_mode.position = Vector2(size.x - 177, size.y - 57)
	queue_redraw()


func refresh(words: String) -> void:
	var task: String = _task.text.trim_prefix("Поручение: ")
	if task != _task.text:
		_task.text = task
		_task.size.y = 0
		if _task.get_line_count() > _task.max_lines_visible:
			_task.tooltip_text += "\n" + task
	if _caption.visible != (task != ""):
		_caption.visible = task != ""
		queue_redraw()
	_task.mouse_filter = MOUSE_FILTER_IGNORE if task.is_empty() else MOUSE_FILTER_STOP
	_time.text = words
	refresh_noah()


## В бою — только сам Ной: поручение, часы, свет и «Красться» прячутся, у ран — предел (#85).
func set_combat(on: bool) -> void:
	if combat == on:
		return
	combat = on
	for c: Control in [_time, _light, _mode, _activity]:
		c.visible = not on
	if on:
		_caption.visible = false
	queue_redraw()


## Раны, состояния и вещи Ноя — в лагере и в бою одинаково.
func refresh_noah() -> void:
	var wounds: String = LifeWords.wounds_text(WorldState.noah_wounds)
	if combat:
		wounds += " из " + LifeWords.wounds_text(Combat.NOAH_WOUNDS_MAX)
	_status.text = "Без ран" if WorldState.noah_wounds == 0 else "Раны  " + wounds
	var level: int = _eye.get("level")
	_light.text = "Спрятался" if level < 0 else ["В темноте", "В полумраке", "На свету"][level]
	var body: Array[String] = []
	for icon: String in [Combat.noah_tired_icon(), Body.hunger_icon(), Body.sleep_icon()]:
		if icon != "":
			body.append(icon)
	if WorldState.noah_poison > 0:
		body.append("Рана отравлена")
	_extra.text = " · ".join(body)
	_extra.tooltip_text = _extra.text
	var hands: String = str(WorldState.items["hands"])
	var pockets: Array[String] = []
	for item: Variant in WorldState.items["pockets"]:
		pockets.append(ArcData.item_name(str(item)))
	_hands.text = ArcData.item_name(hands) if hands != "" else "Свободны"
	_pockets.text = ", ".join(pockets) if not pockets.is_empty() else "Пусто"
	_knives.text = str(WorldState.items["knives"])
	_hands.tooltip_text = _hands.text
	_pockets.tooltip_text = _pockets.text
	# Иконка рядом с названием (#109): слово остаётся, подсказка — полным списком.
	var pocket_codes: Array[String] = []
	for item: Variant in WorldState.items["pockets"]:
		pocket_codes.append(str(item))
	var held: Array[String] = []
	if hands != "":
		held.append(hands)
	var knives: Array[String] = []
	if int(WorldState.items["knives"]) > 0:
		knives.append("knife")
	UiArt.set_label_icons(_hands, held)
	UiArt.set_label_icons(_pockets, pocket_codes)
	UiArt.set_label_icons(_knives, knives)
	var action: String = "Крадусь" if WorldState.sneak else "Красться"
	if Clock.speed > 1:
		action += "  ×%d" % Clock.speed
	_mode.text = action + ("   Ctrl" if Settings.needs_hint("Ctrl") else "")
	_mode.tooltip_text = "Ctrl — переключить скрытность"
	_mode.disabled = WorldState.noah_frozen()
	var doing: Array[String] = []
	if WorldState.hidden:
		doing.append("В укрытии")
	if WorldState.follow != "":
		doing.append("Слежу за целью")
	if WorldState.busy_action != "":
		doing.append(Actions.label_of(WorldState.busy_action))
	_activity.text = "  ·  ".join(doing)
	_activity.tooltip_text = _activity.text


func _draw() -> void:
	var h: float = size.y
	for i: int in range(72):
		var fade: float = pow(1.0 - float(i) / 72, 1.7)
		if not combat:  # сверху в бою — очередь хода, её не затемняем
			draw_rect(Rect2(0, i * 2, size.x, 2), Color(0.035, 0.035, 0.03, 0.75 * fade))
		draw_rect(Rect2(0, h - (i + 1) * 2.5, size.x, 2.5), Color(0.025, 0.03, 0.03, 0.97 * fade))
	var gold: Color = Ink.GOLD
	var faint: Color = Color("bf995476")
	draw_rect(Rect2(19, h - 124, 86, 106), Ink.INK)
	draw_rect(Rect2(19, h - 124, 86, 106), gold, false, 1)
	draw_rect(Rect2(16, h - 127, 92, 112), faint, false, 1)
	draw_line(Vector2(131, h - 80), Vector2(249, h - 80), faint)
	var p: Vector2 = Vector2(141, h - 62)
	draw_polyline(PackedVector2Array([p + Vector2(-8,-2), p + Vector2(-6,-6), p + Vector2(-3,-6), p + Vector2(0,-3), p + Vector2(3,-6), p + Vector2(6,-6), p + Vector2(8,-2), p + Vector2(0,7), p + Vector2(-8,-2)]), gold, 1.3, true)
	for y: float in [h - 62, h - 21]:
		draw_line(Vector2(_gear.position.x, y), Vector2(_gear.position.x + _gear.size.x, y), faint)
	if _caption.visible:
		draw_line(Vector2(194, 28), Vector2(262, 28), faint)
