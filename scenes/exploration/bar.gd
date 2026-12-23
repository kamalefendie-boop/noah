extends Control
## Обрамление кадра: поручение и день сверху, Ной снизу. С #581 — знаками: жизнь каплями, свет глазом,
## тело значками, вещи картинками, «ждать» и «красться» квадратами с клавишей. Слова — в подсказках.
## Позы, портрет, время и состояния остаются у сцены. В бою от полосы остаётся портрет (FightPanel).
const MainScene = preload("res://scenes/main.gd")
const Print = preload("res://scenes/engraving.gd")
const Ink = preload("ink.gd")
const SLOT: float = 54.0

signal sneak_pressed
## «Подождать» кнопкой, как «Красться» (#337; ревью UX 17.12, N6): то же, что Z.
signal wait_pressed

var combat: bool = false
var wait_button: Button
var _task: Label
## Срок поручения: часы и время; нет срока — пусто, флажок остаётся.
var _caption: Label
var _clock: TextureRect
var _time: Label
## Где лежит жизнь Ноя: место для подсказки словами.
var _life: Control
var _states: HBoxContainer
var _states_key: String = ""
var _gear: HBoxContainer
var _gear_key: String = ""
var _mode: Button
## Подписи клавиш на кнопках: после трёх нажатий тускнеют, но не пропадают (#337).
var _mode_key: Label
var _wait_key: Label
## До какого времени ждать: рассвет, полдень, закат, ночь, глухая ночь; флажок — до дела.
var _wait_badge: TextureRect
var _eye: Control
var _em: Font = Ink.font()
var _panel: StyleBoxTexture = Print.plate()


func setup(source: Label, eye: Control) -> void:
	_eye = eye
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	theme = Theme.new()
	theme.default_font = _em
	_caption = Ink.line(self, "", 15, Ink.GOLD)
	_caption.add_theme_font_override("font", Print.BOLD)
	_caption.position = Vector2(64, 18)
	# Обозначение цели совпадает со знаком направления у края экрана.
	var flag: EdgeMarks = EdgeMarks.new()
	flag.mouse_filter = MOUSE_FILTER_IGNORE
	flag.marks.append({"pos": Vector2(-24, 14), "dir": Vector2.ZERO, "edge": false, "mark": "⚑"})
	_caption.add_child(flag)
	_clock = _icon(_caption, "glass", 18)
	_clock.position = Vector2(0, 1)
	_task = source
	_task.resized.connect(queue_redraw)
	_task.add_theme_font_override("font", _em)
	_task.add_theme_font_size_override("font_size", 19)
	_task.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_task.max_lines_visible = 3
	_task.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_task.mouse_filter = MOUSE_FILTER_STOP
	_task.position = Vector2(64, 40)
	_task.gui_input.connect(_task_input)
	_time = Ink.line(self, "", 16)
	_time.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_time.set_anchors_preset(PRESET_TOP_RIGHT)
	_time.grow_horizontal = GROW_DIRECTION_BEGIN
	_time.size.x = 226
	_time.add_theme_font_override("font", Print.BOLD)
	_time.position = Vector2(size.x - 225, 67)
	_life = Control.new()
	_life.mouse_filter = MOUSE_FILTER_STOP
	_life.size = Vector2(56, 28)
	add_child(_life)
	_states = _row(6)
	_gear = _row(8)
	_mode = _button("hide", "Ctrl", func() -> void: sneak_pressed.emit())
	_mode_key = _mode.get_node("Key")
	wait_button = _button("glass", "Z", func() -> void: wait_pressed.emit())
	_wait_key = wait_button.get_node("Key")
	_wait_badge = _icon(wait_button, "noon", 19)
	_wait_badge.position = Vector2(3, 2)
	resized.connect(_layout)
	_layout()


func _row(gap: int) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", gap)
	add_child(row)
	return row


func _button(sign_name: String, key: String, action: Callable) -> Button:
	var b: Button = Button.new()
	b.focus_mode = FOCUS_NONE
	UiSigns.square(b, UiSigns.tex(sign_name), SLOT)
	UiSigns.key_cap(b, key)
	b.size = Vector2.ONE * SLOT
	b.pressed.connect(action)
	add_child(b)
	return b


func _icon(parent: Control, sign_name: String, side: float) -> TextureRect:
	var icon: TextureRect = TextureRect.new()
	icon.texture = UiSigns.tex(sign_name)
	icon.modulate = Ink.GOLD
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	icon.size = Vector2.ONE * side
	parent.add_child(icon)
	return icon


## Как в бою: Ной слева, вещи по центру, кнопки справа.
func _layout() -> void:
	_task.size = Vector2(clampf(size.x * 0.35, 240, 520), 0)
	var y: float = size.y - SLOT - 14.0
	_mode.position = Vector2(size.x - SLOT - 26.0, y)
	wait_button.position = Vector2(_mode.position.x - SLOT - 14.0, y)
	_life.position = Vector2(128, size.y - 118)
	_states.position = Vector2(131, size.y - 34)
	_gear.reset_size()
	_gear.size.y = SLOT
	_gear.position = Vector2(maxf(306.0, roundf((size.x - _gear.size.x) * 0.5)), y)
	queue_redraw()


func _task_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_task.max_lines_visible = 3 if _task.max_lines_visible == -1 else -1
		_task.size.y = 0
		_task.accept_event()


static func wait_words(step: int) -> String:
	if wait_sign(step) == "flag":
		return "Ждать до дела"
	var part: String = Clock.day_part(Clock.next_day_part_step(step))
	return "Ждать до " + str({"morning": "утра", "noon": "полудня", "evening": "вечера",
			"night": "ночи", "deep_night": "глубокой ночи"}[part])


static func wait_sign(step: int) -> String:
	if Errands.wait_target(step) != Clock.next_day_part_step(step):
		return "flag"
	return Clock.day_part(Clock.next_day_part_step(step))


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
	return Rect2(12, 10, minf(_task.size.x, w) + 76.0, _task.position.y + _task.size.y + 2.0)


func refresh(words: String) -> void:
	var task: String = fit_task()
	if _caption.visible != (task != ""):
		_caption.visible = task != ""
		queue_redraw()
	var current: Dictionary = Errands.current()
	_clock.visible = not current.is_empty()
	_caption.text = "" if current.is_empty() else "      " + Clock.format_step(int(current["to"])).get_slice(" ", 1)
	_task.position.y = 22.0 if current.is_empty() else 40.0
	_task.mouse_filter = MOUSE_FILTER_IGNORE if task.is_empty() else MOUSE_FILTER_STOP
	_time.text = words
	refresh_noah()


## В бою — только портрет: остальное рисует FightPanel (#548).
func set_combat(on: bool) -> void:
	if combat == on:
		return
	combat = on
	for c: Control in [_time, _life, _states, _gear, _mode, wait_button]:
		c.visible = not on
	if on:
		_caption.visible = false
	queue_redraw()


## Раны, состояния, вещи и кнопки. Меняется только то, что изменилось: зовётся каждый кадр.
func refresh_noah() -> void:
	if combat:
		return
	var life: String = "Без ран" if WorldState.noah_wounds == 0 else "Раны: %s из %s" % [LifeWords.wounds_text(WorldState.noah_wounds),
			LifeWords.wounds_text(Combat.NOAH_WOUNDS_MAX)]
	if _life.tooltip_text != life:
		_life.tooltip_text = life
		queue_redraw()
	_states_key = FightPanel.fill_states(_states, _states_now(), _states_key)
	var gear: String = str([WorldState.items["hands"], WorldState.items["pockets"], WorldState.items["knives"]])
	if gear != _gear_key:
		_gear_key = gear
		_fill_gear()
	if _mode.has_meta("on") != WorldState.sneak:
		if WorldState.sneak:
			_mode.set_meta("on", true)
		else:
			_mode.remove_meta("on")
		UiSigns.press(_mode, WorldState.sneak)
	_mode.tooltip_text = ("Крадусь" if WorldState.sneak else "Красться") + " · Ctrl"
	_mode.disabled = WorldState.noah_frozen()
	_mode_key.modulate.a = MainScene.key_alpha("Ctrl")
	_wait_badge.texture = UiSigns.tex(wait_sign(WorldState.step))
	wait_button.tooltip_text = wait_words(WorldState.step) + " · Z\nВремя пойдёт быстрее. Событие поблизости прервёт ожидание."
	wait_button.visible = Errands.can_wait()
	wait_button.disabled = WorldState.noah_frozen()
	_wait_key.modulate.a = MainScene.key_alpha("Z")


## К знакам тела (как в бою) — чем Ной занят.
func _states_now() -> Array[Array]:
	var list: Array[Array] = FightPanel.states()
	if WorldState.follow != "":
		list.append(["watch", UiSigns.JADE, "Слежу за целью"])
	if WorldState.busy_action != "":
		list.append(["glass", UiSigns.GOLD, Actions.label_of(WorldState.busy_action)])
	return list


func _fill_gear() -> void:
	for c: Node in _gear.get_children():
		_gear.remove_child(c)
		c.queue_free()
	var count: int = int(WorldState.items["knives"])
	var knives: PanelContainer = FightPanel.thing(Combat.KNIFE_ITEM if count > 0 else "", "strike", "Ножей нет")
	if count > 0:
		knives.tooltip_text = "Ножи: %d" % count
		knives.add_child(FightPanel.count_label(count))
	_gear.add_child(knives)
	var gap: Control = Control.new()
	gap.custom_minimum_size.x = 6
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_gear.add_child(gap)
	FightPanel.fill_things(_gear)
	_layout()


func _draw() -> void:
	var h: float = size.y
	for i: int in range(72):
		var fade: float = pow(1.0 - float(i) / 72, 1.7)
		if not combat:  # сверху в бою — очередь хода, её не затемняем
			draw_rect(Rect2(0, i * 2, size.x, 2), Color(0.035, 0.035, 0.03, 0.75 * fade))
		draw_rect(Rect2(0, h - (i + 1) * 2.5, size.x, 2.5), Color(0.025, 0.03, 0.03, 0.97 * fade))
	var gold: Color = Print.GOLD
	draw_style_box(_panel,Rect2(10,h-134,104,126))
	for side: float in [13.0, 111.0]:
		Print.jewel(self,Vector2(side,h-71),5)
	draw_rect(Rect2(19, h - 124, 86, 106), Ink.INK)
	draw_rect(Rect2(19, h - 124, 86, 106), gold, false, 1)
	draw_rect(Rect2(16, h - 127, 92, 112), Color("bf995476"), false, 1)
	if combat:
		return
	FightPanel.draw_back(self, 74.0)
	FightPanel.draw_life(self)
	if _caption.visible:
		draw_style_box(_panel, task_plate())
	var center: float = size.x-112
	Print.stamp(self, Print.sprig(),Rect2(center-106,50,67,21),gold)
	Print.stamp(self, Print.sprig(),Rect2(center+39,50,67,21),gold,true)
	Print.rule(self,Vector2(center-62,92),124,Print.LINE)
	Print.jewel(self,Vector2(center,92),5)
