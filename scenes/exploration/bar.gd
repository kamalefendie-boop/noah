extends Control
## Подписи и обрамление мирного кадра. Позы, портрет, время и состояния остаются у сцены.
const MainScene = preload("res://scenes/main.gd")
const Print = preload("res://scenes/engraving.gd")
const Ink = preload("ink.gd")

signal sneak_pressed
## «Подождать» кнопкой, как «Красться» (#337; ревью UX 17.12, N6): то же, что Z.
signal wait_pressed

var _task: Label
var _caption: Label
var _time: Label
var _status: Label
var _light: Label
var _extra: Label
var _details: Label
var _gear: HBoxContainer
var _hands: Label
var _pockets: Label
var _knives: Label
var _mode: Button
var wait_button: Button
## Подписи клавиш на кнопках: после трёх нажатий тускнеют, но не пропадают (#337).
var _mode_key: Label
var _wait_key: Label
var _eye: Control
var _activity: Label
## В бою та же полоса Ноя (#85): портрет, раны, состояния, вещи — на тех же местах; без поручения,
## часов, света и кнопки «Красться».
var combat: bool = false
var nameplate: Label
var _em: Font = Ink.font()
var _panel: StyleBoxTexture = Print.plate()


func setup(source: Label, eye: Control) -> void:
	_eye = eye
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = _em
	_caption = Ink.line(self, "ПОРУЧЕНИЕ", 12, Ink.GOLD)
	_caption.add_theme_font_override("font", Lettering.caption())
	_caption.position = Vector2(64, 20)
	# Обозначение цели совпадает со знаком направления у края экрана.
	var flag: EdgeMarks = EdgeMarks.new()
	flag.mouse_filter = MOUSE_FILTER_IGNORE
	flag.marks.append({"pos": Vector2(-24, 12), "dir": Vector2.ZERO, "edge": false, "mark": "⚑"})
	_caption.add_child(flag)
	_task = source
	_task.resized.connect(queue_redraw)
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
	_time.add_theme_font_override("font", Print.BOLD)
	_time.position = Vector2(size.x - 225, 67)
	nameplate = Ink.line(self, "Ной", 26, Print.PALE)
	nameplate.add_theme_font_override("font", Print.BOLD)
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
	_extra.position = Vector2(131, size.y - 25)
	_extra.focus_mode = FOCUS_ALL
	_extra.focus_exited.connect(func() -> void: _details.hide())
	_extra.gui_input.connect(_condition_input)
	_details = Ink.line(self, "", 16)
	_details.mouse_filter = MOUSE_FILTER_IGNORE
	_details.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_details.add_theme_stylebox_override("normal", Ink.panel(Ink.INK, Ink.GOLD, 10))
	_details.z_index = 8
	_details.hide()
	_task.gui_input.connect(_task_input)
	_gear = HBoxContainer.new()
	_gear.mouse_filter = MOUSE_FILTER_STOP
	_gear.set_anchors_preset(PRESET_BOTTOM_LEFT)
	_gear.add_theme_constant_override("separation", 16)
	_gear.sort_children.connect(queue_redraw)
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
	_mode.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_mode.add_theme_constant_override("h_separation", 0)
	_mode.pressed.connect(func() -> void: sneak_pressed.emit())
	add_child(_mode)
	_mode_key = _key_label(_mode, "Ctrl")
	wait_button = Button.new()
	wait_button.set_anchors_preset(PRESET_BOTTOM_RIGHT)
	wait_button.focus_mode = FOCUS_NONE
	Ink.style(wait_button)
	wait_button.add_theme_font_size_override("font_size", 17)
	wait_button.text = "Подождать"
	wait_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	wait_button.tooltip_text = "Z — подождать, пока не случится что-то важное"
	wait_button.pressed.connect(func() -> void: wait_pressed.emit())
	add_child(wait_button)
	_wait_key = _key_label(wait_button, "Z")
	resized.connect(_layout)
	_layout()


## Ширина «Подождать»: длинные слова («Ждать до глубокой ночи») не залезают под букву клавиши (#545).
func _wait_width() -> float:
	var words: float = wait_button.get_theme_font("font").get_string_size(wait_button.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, wait_button.get_theme_font_size("font_size")).x
	var key: float = _wait_key.get_minimum_size().x - _wait_key.offset_right
	return maxf(184.0, ceilf(wait_button.get_theme_stylebox("normal").content_margin_left + words + key + 8.0))


## Клавиша у правого края кнопки.
func _key_label(b: Button, key: String) -> Label:
	var l: Label = Ink.line(b, key, 13, Ink.GOLD)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	l.set_anchors_preset(PRESET_CENTER_RIGHT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.grow_horizontal = GROW_DIRECTION_BEGIN
	l.offset_left = -40
	l.offset_right = -14
	l.offset_top = -10
	l.offset_bottom = 10
	return l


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
	_mode.size = Vector2(154, 36)
	_mode.position = Vector2(size.x - 177, size.y - 57)
	wait_button.size = Vector2(_wait_width(), 36)
	wait_button.position = Vector2(_mode.position.x - wait_button.size.x - 8, size.y - 57)
	# Вещи — между строкой состояния Ноя и кнопками справа (#337: появилась «Подождать»).
	var left: float = 310.0
	var right: float = wait_button.position.x - 14.0
	_gear.size = Vector2(clampf(right - left, 260, 640), 40)
	_gear.position = Vector2(left + maxf(0.0, (right - left - _gear.size.x) * 0.5), size.y - 61)
	_extra.size.x = maxf(150, _gear.position.x - 143)
	_position_details()
	queue_redraw()


func _task_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_task.max_lines_visible = 3 if _task.max_lines_visible == -1 else -1
		_task.size.y = 0
		_task.accept_event()


func _condition_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT \
			or event.is_action_pressed("ui_accept"):
		_details.visible = not _details.visible and not _extra.text.is_empty()
		_position_details()
		_extra.accept_event()
	elif event.is_action_pressed("ui_cancel") and _details.visible:
		_details.hide()
		_extra.accept_event()


func _position_details() -> void:
	_details.reset_size()
	_details.position = Vector2(14, size.y - 128 - _details.size.y)


static func wait_words(step: int) -> String:
	if Errands.wait_target(step) != Clock.next_day_part_step(step):
		return "Ждать до дела"
	var part: String = Clock.day_part(Clock.next_day_part_step(step))
	return "Ждать до " + str({"morning": "утра", "noon": "полудня", "evening": "вечера",
			"night": "ночи", "deep_night": "глубокой ночи"}[part])


func select_item(item: String) -> void:
	var held: String = str(WorldState.items["hands"])
	for slot: Label in [_knives, _hands, _pockets]:
		var active: bool = combat and item != "" and (slot == _knives if item == "knife" else
				(slot == _hands if item == held else slot == _pockets))
		slot.modulate = Color("ffcc79") if active else Color.WHITE


## Строка поручения без повтора слова «Поручение» и рамка по ней. Зовётся на каждый шаг мира: в показе
## смерти полоса не обновляется, а строка — да (#487).
func fit_task() -> String:
	var task: String = _task.text.trim_prefix("Поручение: ")
	if task != _task.text:
		_task.max_lines_visible = 3
		_task.text = task
		_task.size.y = 0
		queue_redraw()  # рамка — по новому тексту, даже если высота строки прежняя (#487)
		if _task.get_line_count() > _task.max_lines_visible:
			_task.tooltip_text += "\n" + task
	return task


## Плашка поручения; пусто — её нет.
func task_plate() -> Rect2:
	if not _caption.visible:
		return Rect2()
	var w: float = _task.get_theme_font("font").get_string_size(_task.text, HORIZONTAL_ALIGNMENT_LEFT, -1, _task.get_theme_font_size("font_size")).x
	return Rect2(12, 10, maxf(306.0, minf(_task.size.x, w) + 76.0), maxf(66, _task.size.y + 40))


func refresh(words: String) -> void:
	var task: String = fit_task()
	if _caption.visible != (task != ""):
		_caption.visible = task != ""
		queue_redraw()
	var current: Dictionary = Errands.current()
	_caption.text = "ПОРУЧЕНИЕ" if current.is_empty() else "ПОРУЧЕНИЕ  ·  до " + Clock.format_step(int(current["to"])).get_slice(" ", 1)
	_task.mouse_filter = MOUSE_FILTER_IGNORE if task.is_empty() else MOUSE_FILTER_STOP
	_time.text = words
	refresh_noah()


## В бою — только сам Ной: поручение, часы, свет и «Красться» прячутся, у ран — предел (#85).
func set_combat(on: bool) -> void:
	if combat == on:
		return
	combat = on
	# Раны, состояния и вещи в бою рисует FightPanel знаками (#548), от полосы остаётся портрет.
	for c: Control in [_time, _light, _mode, _activity, wait_button, nameplate, _status, _extra, _gear]:
		c.visible = not on
	if on:
		_caption.visible = false
		_details.hide()
	queue_redraw()


## Раны, состояния и вещи Ноя — в лагере и в бою одинаково.
func refresh_noah() -> void:
	if _extra.get_theme_font_size("font_size") != Settings.reading_size(15):
		_extra.add_theme_font_size_override("font_size", Settings.reading_size(15))
		_details.add_theme_font_size_override("font_size", Settings.reading_size(16))
		_task.add_theme_font_size_override("font_size", Settings.reading_size(19))
		_extra.position.y = size.y - Settings.reading_size(22)
		_light.position.y = _extra.position.y - 22
		_status.position.y = _light.position.y - 26
	var wounds: String = LifeWords.wounds_text(WorldState.noah_wounds)
	if combat:
		wounds += " из " + LifeWords.wounds_text(Combat.NOAH_WOUNDS_MAX)
	_status.text = "Без ран" if WorldState.noah_wounds == 0 else "Раны  " + wounds
	var level: int = _eye.get("level")
	_light.text = "Спрятался" if level < 0 else ["В темноте", "В полумраке", "На свету"][level]
	_light.tooltip_text = "Освещение места. В темноте тоже могут заметить."
	if level < 0:
		_light.tooltip_text = "Видно только вблизи. Движение выдаст тебя."
		if Perception.frozen() and not WorldState.hidden:
			_light.text = "Замер в тени"
	var body: Array[String] = []
	for icon: String in [Combat.noah_tired_icon(), Body.hunger_icon(), Body.sleep_icon()]:
		if icon != "":
			body.append(icon)
	var poison: bool = WorldState.noah_poison > 0
	if poison:
		body.push_front("Рана отравлена")
	var full: String = " · ".join(body)
	var short: String = "! Отравлен" if poison else ("" if body.is_empty() else body[0])
	if not poison and Body.tiredness() == Body.COLLAPSING:
		short = "Нет сил"
	var font: Font = _extra.get_theme_font("font")
	var fits: bool = font.get_string_size(full, HORIZONTAL_ALIGNMENT_LEFT, -1, _extra.get_theme_font_size("font_size")).x <= _extra.size.x
	var compact: String = short + ("  +%d" % (body.size() - 1) if body.size() > 1 else "")
	_extra.text = full if fits and not poison else compact
	_extra.add_theme_color_override("font_color", Color("ffac83") if poison else Ink.GOLD)
	_extra.tooltip_text = full
	_extra.visible = not body.is_empty()
	if _details.text != "\n".join(body):
		_details.text = "\n".join(body)
		_position_details()
	if body.is_empty():
		_details.hide()
	var hands: String = str(WorldState.items["hands"])
	var pockets: Array[String] = []
	for item: Variant in WorldState.items["pockets"]:
		pockets.append(ArcData.item_name(str(item)))
	_hands.text = ArcData.item_name(hands) if hands != "" else "Свободны"
	_pockets.text = ", ".join(pockets) if not pockets.is_empty() else "Пусто"
	_knives.text = str(WorldState.items["knives"])
	_hands.tooltip_text = _hands.text
	_pockets.tooltip_text = _pockets.text
	# До первой раскладки ширина равна ширине заголовка. Учитываем долю колонки.
	var available: float = _pockets.size.x
	if available < 80:
		available = (_gear.size.x - 32) * 1.5 / 2.9
	if pockets.size() > 1 and _em.get_string_size(_pockets.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, _pockets.get_theme_font_size("font_size")).x > available - 20:
		var first: String = pockets[0]
		var tail: String = "  +%d" % (pockets.size() - 1)
		while first.length() > 1 and _em.get_string_size(first + "…" + tail, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x > available - 32:
			first = first.left(-1)
		_pockets.text = first + ("…" if first != pockets[0] else "") + tail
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
	UiArt.set_label_icons(_pockets, pocket_codes.slice(0, 1) if _pockets.text != _pockets.tooltip_text else pocket_codes)
	UiArt.set_label_icons(_knives, knives)
	var action: String = "Крадусь" if WorldState.sneak else "Красться"
	if Clock.speed > 1:
		action += "  ×%d" % Clock.speed
	if _mode.text != action:
		_mode.add_theme_stylebox_override("normal", Print.plate("wax" if WorldState.sneak else "black"))
		_mode.get_theme_stylebox("normal").content_margin_left = 11
		_mode.get_theme_stylebox("normal").content_margin_right = 11
	_mode.text = action
	_mode.tooltip_text = "Ctrl — переключить скрытность"
	_mode.disabled = WorldState.noah_frozen()
	_mode_key.modulate.a = MainScene.key_alpha("Ctrl")
	var words: String = wait_words(WorldState.step)
	if wait_button.text != words:
		wait_button.text = words
		wait_button.add_theme_font_size_override("font_size", 15 if words.length() > 16 else 17)
		_layout()
	wait_button.tooltip_text = "Время пойдёт быстрее. Событие поблизости прервёт ожидание."
	wait_button.visible = not combat and Errands.can_wait()
	wait_button.disabled = WorldState.noah_frozen()
	_wait_key.modulate.a = MainScene.key_alpha("Z")
	var doing: Array[String] = []
	if poison and Body.tiredness() == Body.COLLAPSING:
		doing.append("! Валюсь с ног")
	_activity.visible = not combat or not doing.is_empty()
	_activity.position.y = size.y - (64 if combat else 80)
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
	var gold: Color = Print.GOLD
	var faint: Color = Color("bf995476")
	draw_style_box(_panel,Rect2(10,h-134,104,126))
	for side: float in [13.0, 111.0]:
		Print.jewel(self,Vector2(side,h-71),5)
	if combat:
		_draw_face_frame(h, gold, faint)
		return
	Print.stamp(self, Print.sprig(), Rect2(195,h-118,82,28), gold)
	Print.rule(self,Vector2(130,h-80),146)
	# Общий корешок для предметов с разделителями по фактической ширине колонок.
	var row: Rect2 = _gear.get_rect().grow_individual(11, 4, 11, 6)
	draw_style_box(_panel, row)
	for i: int in [1,2]:
		var x: float = _gear.position.x + (_gear.get_child(i) as Control).position.x - 8
		for yy: float in [-1.0, 1.0]:
			draw_line(Vector2(x, row.get_center().y + 6*yy),Vector2(x,row.get_center().y + 18*yy), faint, 1, true)
		Print.jewel(self, Vector2(x, row.get_center().y), 4)
	for flip: bool in [false,true]:
		var at: float = row.end.x + 4 if flip else row.position.x - 74
		if at > 314 and at + 70 < wait_button.position.x:
			Print.stamp(self,Print.sprig(),Rect2(at,h-55,70,24),gold,flip)
	if _caption.visible:
		var plate: Rect2 = task_plate()
		draw_style_box(_panel, plate)
		Print.stamp(self,Print.feather(),Rect2(31,47,18,24),gold)
		Print.rule(self,Vector2(270,29),plate.size.x-278,Print.LINE)
	if not combat:
		var center: float = size.x-112
		Print.stamp(self, Print.sprig(),Rect2(center-106,50,67,21),gold)
		Print.stamp(self, Print.sprig(),Rect2(center+39,50,67,21),gold,true)
		Print.rule(self,Vector2(center-62,92),124,Print.LINE)
		Print.jewel(self,Vector2(center,92),5)
	_draw_face_frame(h, gold, faint)
	var p: Vector2 = Vector2(141, h - 62)
	draw_polyline(PackedVector2Array([p + Vector2(-8,-2), p + Vector2(-6,-6), p + Vector2(-3,-6), p + Vector2(0,-3), p + Vector2(3,-6), p + Vector2(6,-6), p + Vector2(8,-2), p + Vector2(0,7), p + Vector2(-8,-2)]), gold, 1.3, true)


func _draw_face_frame(h: float, gold: Color, faint: Color) -> void:
	draw_rect(Rect2(19, h - 124, 86, 106), Ink.INK)
	draw_rect(Rect2(19, h - 124, 86, 106), gold, false, 1)
	draw_rect(Rect2(16, h - 127, 92, 112), faint, false, 1)
