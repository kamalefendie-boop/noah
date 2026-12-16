class_name Hud
extends CanvasLayer
## Интерфейс поверх лагеря: кнопки на месте, вещи, журнал, разговор, бой и мини-игра,
## выбор навыка, срыв, конец игры. Только читает WorldState/Head и шлёт команды в World.

signal command(cmd: String)
## Нажатие подтверждено, в том числе когда открылся выбор из тайника или доза.
signal action_pressed(id: String)
## Выбор на экране итога арки: "next" — следующая арка, "new_game" — новое прохождение,
## "save_path" — (отладка) записать эту жизнь как путь к исходу.
signal arc_choice(choice: String)
## Короткое сообщение игроку (камп показывает его всплывающей строкой).
signal notice(text: String)
## «Повторить путь»: игрок выбрал жизнь в списке смертей (номер записи с текущей точки).
signal replay_life(rec: int)
## «Повтор боя по ходам»: та же жизнь, сразу к бою (до него — перемотка без отрисовки).
signal replay_fight(rec: int)

const FONT: int = 16
## Режим отладки (F3): подписи, журнал событий, счётчики. Игрок видит его выключенным.
static var debug: bool = false

## До пяти действий на месте. Для необратимых действий клавишу или кнопку нужно держать.
var _hold: ActionKeys = ActionKeys.new()
var buttons_box: HBoxContainer
var inventory: InventoryLine
var journal: PanelContainer
var pause_page: PausePage
var journal_text: RichTextLabel
var journal_facts: VBoxContainer
const DialoguePanel = preload("res://scenes/dialogue_panel.gd")
var _dialogue_body: DialoguePanel
var _dialogue_mood: Label
var dialogue: PanelContainer
var dialogue_text: RichTextLabel
var dialogue_options: VBoxContainer
var dialogue_portrait: TextureRect
var dialogue_portrait_stub: Label
var dialogue_name: Label
## История разговора (только интерфейс): строки BBCode.
var _history: Array[String] = []
var _current_lines: Array[Dictionary] = []
var _dialogue_font: SystemFont
var combat_bar: Label
var turn_strip: CombatHud.TurnStrip
var minigame: PanelContainer
var minigame_bar: ColorRect
var minigame_zone: ColorRect
var minigame_precise: ColorRect
var minigame_marker: ColorRect
var skill_panel: PanelContainer
## Срыв (#118): выбор глубины и кнопка добровольного срыва сразу после возврата.
var breakdown_panel: PanelContainer
var _breakdown_box: VBoxContainer
var _breakdown_key: String = ""
var break_button: Button
var skill_box: VBoxContainer
var _skill_shade: ColorRect
var _skill_cards: SkillCards
## Смерть и точка возврата словами Ноя. Лагерь заполняет строку и при загрузке раздачи.
var return_line: String = ""
var card_changes: String = ""
## Карты на столе: сколько уже перевёрнуто (переворачиваются по одной, только интерфейс).
var _cards_shown: int = 0
var _deal_for: String = ""
var _deal_key: String = ""
var _deal_turn: int = 0
## Страницы журнала: «Память», «Ной» и «Управление» (пауза).
var _journal_tabs: ButtonGroup = ButtonGroup.new()
var _journal_memory: ScrollContainer
var _journal_noah: ScrollContainer
## Страница «Люди» (#124): кого Ной встречал, грани их черт.
var people_page: PeoplePage
var _noah_box: VBoxContainer
var _show_old_leads: bool = false
var overlay: ColorRect
var overlay_text: Label
## Экран итога арки.
var arc_end_panel: ColorRect
var _arc_end_box: VBoxContainer

const PersonMenu = preload("res://scenes/exploration/person_menu.gd")
var person_menu: bool = false
var _buttons: Array[Dictionary] = []
var _focus_button: String = ""
var _focus_target: String = ""
## Мини-игра: цель, часть тела, ширина зоны, положение бегунка.
var _mg_target: String = ""
## Идёт показ хода остальных (камера и ввод ждут).
var playing: bool = false:
	set(value):
		if playing != value:
			playing = value
			if is_node_ready():
				_refresh_combat()
## Мини-игра идёт за хватку (щит из мяса), а не за бросок.
var _mg_grab: bool = false
## Полоса дозы (концепт, «Навыки» → «Доза»): какое действие сыплют; пусто — полоса броска/хватки.
var _mg_pour: String = ""
## Сколько секунд идёт стрелка дозы от нуля до конца при обычной скорости (Settings.needle_speed).
const POUR_SPAN: float = 12.0
var minigame_label: Label
var minigame_lethal: ColorRect
## Что Ной бросает в бою — выбор в полоске (интерфейс, не мир): knife или код вещи.
var throw_item: String = "knife"
## Переключатель «точный бросок» (ревью избыточности B9): объявляется до броска, после броска
## снимается. Клавиша — Settings.precise_key (по умолчанию E), кнопка — над нижней полоской.
var precise: bool = false
var _precise_btn: Button
## «Пригвоздить» (ПКМ) в интерфейсе демо скрыт (B9); код боя не тронут.
const PIN_IN_DEMO: bool = false
var _mg_part: String = "body"
var _mg_zone: float = 0.0
var _mg_t: float = 0.0
## Замах перед стрелкой (U16): стрелка стоит у края столько секунд; нажатие в замахе не считается.
const WINDUP_THROW: float = 0.35
const WINDUP_GRAB: float = 0.5
## Сколько промахов броска подряд — и предложить «медленную стрелку» (U16; раз за запуск игры).
const MISSES_FOR_SLOW_HINT: int = 3
var _throw_misses: int = 0
var _slow_hint_given: bool = false
var _mg_speed: float = 4.0
var _mg_opened_ms: int = 0
## Показ срыва: [{text}], текущий номер, время.
var _moments: Array = []
var _moment_i: int = -1
var _moment_left: float = 0.0


func _ready() -> void:
	# Общий родитель сохраняет видимость каждого элемента для текущего режима.
	var field: Control = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	buttons_box = HBoxContainer.new()
	buttons_box.anchor_left = 0.5
	buttons_box.anchor_right = 0.5
	buttons_box.anchor_top = 1.0
	buttons_box.anchor_bottom = 1.0
	buttons_box.offset_left = -360
	buttons_box.offset_right = 360
	buttons_box.offset_top = -96
	buttons_box.offset_bottom = -56
	buttons_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	buttons_box.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons_box.add_theme_constant_override("separation", 10)
	field.add_child(buttons_box)

	inventory = InventoryLine.new()
	field.add_child(inventory)
	_precise_btn = Button.new()
	_precise_btn.toggle_mode = true
	_precise_btn.anchor_left = 0.5
	_precise_btn.anchor_right = 0.5
	_precise_btn.anchor_top = 1.0
	_precise_btn.anchor_bottom = 1.0
	_precise_btn.offset_left = -70
	_precise_btn.offset_right = 70
	_precise_btn.offset_top = -86
	_precise_btn.offset_bottom = -54
	_precise_btn.focus_mode = Control.FOCUS_NONE
	_precise_btn.visible = false
	_precise_btn.toggled.connect(func(on: bool) -> void:
		precise = on
		_refresh_inventory())
	field.add_child(_precise_btn)

	turn_strip = CombatHud.TurnStrip.new()
	field.add_child(turn_strip)
	combat_bar = turn_strip.controls

	# За пределами любой вкладки мышь остаётся в журнале.
	var shade: ColorRect = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.03, 0.04, 0.6)
	shade.mouse_force_pass_scroll_events = false
	shade.visible = false
	add_child(shade)
	_dialogue_font = SystemFont.new()
	_dialogue_font.font_names = PackedStringArray(["Georgia", "Cambria", "PT Serif", "Times New Roman", "Liberation Serif", "DejaVu Serif"])
	journal = _panel(Vector2(0.12, 0.06), Vector2(0.88, 0.94))
	journal.mouse_force_pass_scroll_events = false
	journal.visibility_changed.connect(func() -> void:
		shade.visible = journal.visible
		field.visible = not journal.visible)
	var paper: StyleBoxFlat = journal.get_theme_stylebox("panel") as StyleBoxFlat
	paper.bg_color = Color("211e1b")
	paper.set_border_width_all(1)
	paper.border_color = Color("80694c")
	paper.set_content_margin_all(20)
	journal.theme = Theme.new()
	journal.theme.default_font = _dialogue_font
	journal.theme.set_font("normal_font", "RichTextLabel", _dialogue_font)
	journal.theme.set_font("bold_font", "RichTextLabel", _bold_font())
	journal.theme.set_font("italics_font", "RichTextLabel", _italic_font())
	journal.visible = false
	var pages: VBoxContainer = VBoxContainer.new()
	pages.add_theme_constant_override("separation", 14)
	journal.add_child(pages)
	var tabs: HBoxContainer = HBoxContainer.new()
	pages.add_child(tabs)
	for page: String in ["Память", "Ной", "Люди", "Управление"]:
		var tb: Button = Button.new()
		tb.text = page
		tb.custom_minimum_size = Vector2(124, 36)
		tb.add_theme_font_size_override("font_size", 18)
		tb.add_theme_color_override("font_hover_pressed_color", Color("f4d494"))
		for state: String in ["normal", "hover", "pressed", "hover_pressed"]:
			var tab: StyleBoxFlat = StyleBoxFlat.new()
			tab.bg_color = Color("382f26") if state != "normal" else Color.TRANSPARENT
			if state.contains("pressed"):
				tab.border_width_bottom = 2
				tab.border_color = Color("eac782")
			tb.add_theme_stylebox_override(state, tab)
		tb.toggle_mode = true
		tb.button_group = _journal_tabs
		tb.add_theme_color_override("font_pressed_color", Color(0.92, 0.78, 0.5))
		tb.pressed.connect(func() -> void: show_journal_page(page))
		tabs.add_child(tb)
	pause_page = PausePage.new()
	pause_page.visible = false
	pages.add_child(pause_page)
	pause_page.visibility_changed.connect(func() -> void:
		var paused: bool = pause_page.is_visible_in_tree()
		buttons_box.visible = not paused and not skill_panel.visible
		if paused:
			_precise_btn.visible = false
		else:
			_refresh_inventory()
			_refresh_combat())
	_journal_noah = ScrollContainer.new()
	_journal_noah.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_noah.visible = false
	_journal_noah.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(_journal_noah)
	_noah_box = VBoxContainer.new()
	_noah_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_noah_box.add_theme_constant_override("separation", 10)
	_journal_noah.add_child(_noah_box)
	people_page = PeoplePage.new(_dialogue_font)
	people_page.visible = false
	pages.add_child(people_page)
	# Обе страницы прокручиваются целиком, вкладки и подсказка остаются на месте.
	_journal_memory = ScrollContainer.new()
	_journal_memory.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_journal_memory.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	pages.add_child(_journal_memory)
	var jv: VBoxContainer = VBoxContainer.new()
	jv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_journal_memory.add_child(jv)
	journal_text = RichTextLabel.new()
	journal_text.bbcode_enabled = true
	journal_text.add_theme_constant_override("line_separation", 5)
	journal_text.add_theme_color_override("default_color", Color("efe6d6"))
	journal_text.fit_content = true
	journal_text.scroll_active = false
	journal_text.add_theme_font_size_override("normal_font_size", FONT)
	journal_text.meta_clicked.connect(func(meta: Variant) -> void:
		if str(meta) == "old_leads":
			_show_old_leads = not _show_old_leads
			_refresh_journal())
	jv.add_child(journal_text)
	journal_facts = VBoxContainer.new()
	journal_facts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	jv.add_child(journal_facts)
	var hint: Label = _label(14)
	hint.text = "J или Esc — закрыть."
	hint.add_theme_color_override("font_color", Color("c5b69e"))
	pages.add_child(hint)

	_build_dialogue()
	_build_arc_end()

	minigame = _panel(Vector2(0.3, 0.42), Vector2(0.7, 0.56))
	var mv: VBoxContainer = VBoxContainer.new()
	minigame.add_child(mv)
	var ml: Label = _label(15)
	ml.text = "Бросок: останови бегунок в светлой зоне (пробел или клик). Центр — точный бросок."
	ml.autowrap_mode = TextServer.AUTOWRAP_WORD
	mv.add_child(ml)
	minigame_label = ml
	minigame_bar = ColorRect.new()
	minigame_bar.color = Color(0.15, 0.15, 0.17)
	minigame_bar.custom_minimum_size = Vector2(0, 26)
	mv.add_child(minigame_bar)
	minigame_zone = ColorRect.new()
	minigame_zone.color = Color(0.6, 0.6, 0.55)
	minigame_bar.add_child(minigame_zone)
	minigame_precise = ColorRect.new()
	minigame_precise.color = Color(0.95, 0.9, 0.6)
	minigame_bar.add_child(minigame_precise)
	minigame_lethal = ColorRect.new()
	minigame_lethal.color = Color(0.55, 0.1, 0.1)
	minigame_lethal.visible = false
	minigame_bar.add_child(minigame_lethal)
	minigame_marker = ColorRect.new()
	minigame_marker.color = Color(1, 0.3, 0.25)
	minigame_bar.add_child(minigame_marker)
	minigame.visible = false

	_skill_shade = ColorRect.new()
	_skill_shade.color = Color(0.04, 0.035, 0.03, 0.78)
	_skill_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	_skill_shade.mouse_force_pass_scroll_events = false
	_skill_shade.hide()
	add_child(_skill_shade)
	skill_panel = _panel(Vector2(0.15, 0.03), Vector2(0.85, 0.92))
	skill_panel.mouse_force_pass_scroll_events = false
	skill_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	skill_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	get_viewport().size_changed.connect(_fit_skill_panel)
	_fit_skill_panel()
	var skill_outer: VBoxContainer = VBoxContainer.new()
	skill_panel.add_child(skill_outer)
	skill_box = VBoxContainer.new()
	skill_outer.add_child(skill_box)
	_skill_cards = SkillCards.new()
	_skill_cards.setup(_dialogue_font, _skill_art)
	_skill_cards.picked.connect(take_card)
	skill_box.add_child(_skill_cards)
	# Карту можно не брать (#120): очко остаётся в копилке до следующей смерти.
	var skip: Button = Button.new()
	skip.text = "Не брать — оставить на потом"
	skip.focus_mode = Control.FOCUS_NONE
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(skip_cards)
	skill_outer.add_child(skip)
	skill_panel.visible = false
	breakdown_panel = _panel(Vector2(0.3, 0.32), Vector2(0.7, 0.62))
	breakdown_panel.mouse_force_pass_scroll_events = false
	_breakdown_box = VBoxContainer.new()
	_breakdown_box.add_theme_constant_override("separation", 10)
	breakdown_panel.add_child(_breakdown_box)
	breakdown_panel.visible = false
	break_button = Button.new()
	break_button.text = "Сорваться"
	break_button.focus_mode = Control.FOCUS_NONE
	break_button.tooltip_text = "Слишком много раз подряд — сюда же. Сорваться и проснуться раньше: память откатится, тело — нет."
	break_button.anchor_left = 0.5
	break_button.anchor_right = 0.5
	break_button.anchor_top = 0.86
	break_button.anchor_bottom = 0.86
	break_button.position.x = -70
	break_button.custom_minimum_size = Vector2(140, 34)
	break_button.pressed.connect(func() -> void:
		Development.break_voluntarily()
		refresh())
	break_button.visible = false
	add_child(break_button)

	overlay = ColorRect.new()
	overlay.color = Color(0, 0, 0, 0.92)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(overlay)
	overlay_text = _label(24)
	overlay_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	overlay_text.autowrap_mode = TextServer.AUTOWRAP_WORD
	overlay.add_child(overlay_text)
	overlay.visible = false


func _label(size: int) -> Label:
	var l: Label = Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	return l


func _fit_skill_panel() -> void:
	SkillCards.fit_panel(skill_panel, get_viewport().get_visible_rect().size)


func _panel(from: Vector2, to: Vector2) -> PanelContainer:
	var p: PanelContainer = PanelContainer.new()
	p.anchor_left = from.x
	p.anchor_top = from.y
	p.anchor_right = to.x
	p.anchor_bottom = to.y
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.08, 0.09, 0.94)
	sb.set_content_margin_all(14)
	sb.set_corner_radius_all(4)
	p.add_theme_stylebox_override("panel", sb)
	add_child(p)
	return p


## Нужна ли пауза часов (журнал, мини-игра, выбор навыка, показ срыва).
func wants_pause() -> bool:
	return journal.visible or minigame.visible or skill_panel.visible or overlay.visible \
			or arc_end_panel.visible or Development.breakdown_running() or breakdown_panel.visible


## Где сейчас игрок — для лога сессии (SessionLog.screen).
func screen_name() -> String:
	if arc_end_panel.visible:
		return "arc_end"
	if overlay.visible:
		return "overlay"
	if skill_panel.visible:
		return "cards"
	if journal.visible:
		return "pause" if pause_page.visible else "journal"
	if minigame.visible:
		return "minigame"
	if Catches.offer_open():
		return "catch_offer"
	if Dialogues.is_open():
		return "dialogue"
	if not WorldState.combat.is_empty():
		return "combat"
	return "world"


func is_modal() -> bool:
	return wants_pause() or dialogue.visible


# --- обновление -----------------------------------------------------------

func refresh() -> void:
	# Кнопки на месте — не на каждый шаг мира: только когда сменилось то, от чего они зависят (клетка,
	# дело, вещи, окна, ход боя, жизнь), и раз в игровую минуту (аудит Fable 11 декабря 2026, П5).
	var key: String = _buttons_key_now()
	if key != _buttons_key:
		_buttons_key = key
		_refresh_buttons()
	_refresh_inventory()
	_refresh_dialogue()
	_refresh_combat()
	_maybe_grab_band()
	_refresh_skills()
	_refresh_breakdown()
	if journal.visible and _journal_memory.visible:
		_refresh_journal()


var _buttons_key: String = ""


func _buttons_key_now() -> String:
	return "%d,%d|%s|%s|%s|%s|%s|%s|%s|%d|%d|%d|%d|%d" % [WorldState.noah_x, WorldState.noah_y,
			WorldState.busy_action, str(WorldState.items), WorldState.sneak, Dialogues.is_open(),
			Catches.offer_open(), WorldState.combat.is_empty(), Combat.is_noah_turn(),
			WorldState.step / Clock.STEPS_PER_MINUTE, 0, Head.total_lives, Head.facts.size(),
			WorldState.path.size()]


func _refresh_buttons() -> void:
	var list: Array[Dictionary] = []
	if not Dialogues.is_open() and not Catches.offer_open() and WorldState.combat.is_empty():
		# Разговоров в ряду нет: заговорить — щелчок по человеку (решено автором 13 декабря 2026).
		var available: Array[Dictionary] = Actions.available_all()
		var opened: Array[Dictionary] = []
		for lead: Dictionary in Knowledge.leads:
			if Head.lead_order.has(lead["id"]) and not Rules.check(lead["closes"]):
				opened.append(lead)
		for a: Dictionary in available:
			# Действия с людьми не занимают места и клавиши нижнего ряда.
			if person_menu and PersonMenu.owner_of(str(a["id"])) != "":
				continue
			var entry: Dictionary = a.duplicate()
			var action: Dictionary = Actions.actions.get(a["id"], {})
			entry["target_key"] = Wayfinding.button_target(str(a["id"]), Actions.actions)
			if Wayfinding.has_lead(action, opened):
				entry["label"] = "✦ " + str(a["label"])
			entry["thought"] = Actions.thought(str(a["id"]))
			entry["hint"] = Actions.hint(str(a["id"])) if not str(a["id"]).begins_with("b:") else ""
			if a["id"] == "b:stone":
				entry["hint"] = "Камень летит, куда смотрю, на %d клеток." % Actions.STONE_RANGE
			list.append(entry)
	elif Combat.is_noah_turn():
		# В бою на экране одна кнопка: затаиться, а если Ноя держат — вырваться.
		if Combat.can_free():
			list.append({"id": "cfree", "label": "Вырваться"})
		elif Combat.can_hide():
			list.append({"id": "chide", "label": "Затаиться"})
	# До пяти кнопок в ряд, без листания (решено автором 13 декабря 2026). Больше — ошибка
	# наполнения: лишние не показываются, лог сессии пишет buttons_over.
	if list.size() > Actions.MAX_BUTTONS:
		SessionLog.buttons_over(list.size())
		list = list.slice(0, Actions.MAX_BUTTONS)
	ActionKeys.assign(list)
	var same: bool = list.size() == _buttons.size()
	if same:
		for i: int in range(list.size()):
			if list[i]["id"] != _buttons[i]["id"] or list[i]["label"] != _buttons[i]["label"] \
					or list[i]["hold"] != _buttons[i]["hold"] or list[i]["key"] != _buttons[i]["key"] \
					or str(list[i].get("thought", "")) != str(_buttons[i].get("thought", "")) \
					or str(list[i].get("hint", "")) != str(_buttons[i].get("hint", "")):
				same = false
	if same:
		return
	_hold.cancel()
	_buttons = list
	for c: Node in buttons_box.get_children():
		(c as Button).hide()
		c.queue_free()
	for i: int in range(list.size()):
		var b: Button = Button.new()
		var digit: int = int(list[i]["key"])
		b.text = ("%d  " % digit if digit > 0 else "") + str(list[i]["label"])
		# Мысль Ноя на кнопке (облегчение: сколько снимет сейчас, цена большой мести).
		var thought: String = str(list[i].get("thought", ""))
		if thought != "":
			b.text += "\n      «%s»" % thought
		# Мысль Ноя о результате (раздел 11) — при наведении; у облегчения ещё и его цена.
		var tips: Array[String] = []
		if str(list[i].get("hint", "")) != "":
			tips.append(str(list[i]["hint"]))
		if thought != "":
			tips.append(thought)
		b.tooltip_text = "\n".join(tips)
		b.add_theme_font_size_override("font_size", FONT)
		var id: String = str(list[i]["id"])
		if list[i]["hold"]:
			_bind_hold(b, list[i])
		else:
			b.pressed.connect(func() -> void: press_button_id(id))
		buttons_box.add_child(b)
		# Старые кнопки ждут queue_free() до конца кадра. Индексы новых уже совпадают с _buttons.
		buttons_box.move_child(b, i)
	_paint_focus()


func hovered_button_target(control: Control) -> String:
	if control == null or control.get_parent() != buttons_box or control.is_queued_for_deletion():
		return ""
	return str(_buttons[control.get_index()].get("target_key", ""))


func zone_target_at(cell: Vector2i) -> String:
	for entry: Dictionary in _buttons:
		var key: String = str(entry.get("target_key", ""))
		if key.begins_with("zone:") and Rules.in_zone(cell, key.trim_prefix("zone:")):
			return key
	return ""


func focus_target(key: String) -> void:
	if key != _focus_target:
		_focus_target = key
		_paint_focus()


func focus_button(id: String) -> void:
	if id != _focus_button:
		_focus_button = id
		_paint_focus()


## Подсвечиваем одну из существующих кнопок, сохраняя раскладку и удержание.
func _paint_focus() -> void:
	for i: int in range(_buttons.size()):
		var b: Button = buttons_box.get_child(i)
		if _buttons[i]["id"] == _focus_button or (_focus_target != "" and _buttons[i].get("target_key") == _focus_target):
			b.add_theme_color_override("font_color", PrologueView.GOLD)
			b.add_theme_color_override("font_hover_color", PrologueView.GOLD)
		else:
			b.remove_theme_color_override("font_color")
			b.remove_theme_color_override("font_hover_color")


func _bind_hold(b: Button, entry: Dictionary) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.text += "\nУдерживать 0,6 с"
	var bar: ColorRect = ColorRect.new()
	bar.color = Color("f2b35f")
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.anchor_top = 1
	bar.anchor_bottom = 1
	bar.offset_top = -4
	b.add_child(bar)
	entry["bar"] = bar
	var id: String = str(entry["id"])
	b.button_down.connect(func() -> void: _hold.begin(id, 0, bar))
	var release: Callable = func() -> void:
		if _hold.key == 0 and _hold.id == id:
			_hold.cancel()
	b.button_up.connect(release)
	b.mouse_exited.connect(release)


func press_button(index: int) -> void:
	if index < 0 or is_modal():
		return
	_hold.cancel()
	for entry: Dictionary in _buttons:
		if int(entry["key"]) != index + 1:
			continue
		if entry["hold"]:
			_hold.begin(str(entry["id"]), index + 1, entry["bar"])
		else:
			press_button_id(str(entry["id"]))
		return


func _input(event: InputEvent) -> void:
	if _hold.key > 0 and event is InputEventKey and not event.pressed \
			and int(event.keycode) == KEY_1 + _hold.key - 1:
		_hold.cancel()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_hold.cancel()


func _update_hold(now: int) -> void:
	if _hold.id == "":
		return
	if is_modal() or playing or WorldState.noah_frozen():
		_hold.cancel()
		return
	var id: String = _hold.advance(now)
	if id != "" and Actions.can_start(id):
		press_button_id(id)


var _cache_menu: PopupMenu = null


## «Тайник»: выбор, что положить или взять (Actions.cache_choices); выбор — обычная команда action:.
func open_cache() -> void:
	var choices: Array[Dictionary] = Actions.cache_choices()
	if choices.is_empty():
		return
	if _cache_menu == null:
		_cache_menu = PopupMenu.new()
		_cache_menu.add_theme_font_size_override("font_size", FONT)
		add_child(_cache_menu)
		_cache_menu.index_pressed.connect(func(i: int) -> void:
			var cid: String = str(_cache_menu.get_item_metadata(i))
			if Actions.can_start(cid):
				command.emit("action:" + cid))
	_cache_menu.clear()
	for i: int in range(choices.size()):
		# Клавиши 1–9 выбирают прямо в открытом окне тайника.
		_cache_menu.add_item("%d  %s" % [i + 1, choices[i]["label"]], -1, (KEY_1 + i) if i < 9 else KEY_NONE)
		_cache_menu.set_item_metadata(i, str(choices[i]["id"]))
	var at: Vector2 = buttons_box.global_position
	_cache_menu.reset_size()
	_cache_menu.popup(Rect2i(Vector2i(int(at.x), int(at.y) - int(_cache_menu.size.y) - 8), Vector2i.ZERO))


var _talk_menu: PopupMenu = null


## С человеком несколько разговоров — выбрать какой (щелчок по человеку, camp._start_talk).
func choose_talk(talks: Array[Dictionary]) -> void:
	if _talk_menu == null:
		_talk_menu = PopupMenu.new()
		_talk_menu.add_theme_font_size_override("font_size", FONT)
		add_child(_talk_menu)
		_talk_menu.index_pressed.connect(func(i: int) -> void:
			command.emit(str(_talk_menu.get_item_metadata(i))))
	_talk_menu.clear()
	for i: int in range(talks.size()):
		_talk_menu.add_item("%d  %s" % [i + 1, talks[i]["label"]], -1, (KEY_1 + i) if i < 9 else KEY_NONE)
		_talk_menu.set_item_metadata(i, str(talks[i]["id"]))
	_talk_menu.reset_size()
	_talk_menu.popup(Rect2i(Vector2i(get_viewport().get_mouse_position()), Vector2i.ZERO))


## Отправка уже подтверждённого действия. Физический ввод идёт через press_button или _bind_hold.
func press_button_id(id: String) -> void:
	action_pressed.emit(id)
	if id == Actions.CACHE_BUTTON:
		open_cache()
		return
	if id == "cfree" or id == "chide":
		command.emit(id)
		return
	if not id.begins_with("talk:") and Actions.dose_of(id) != "":
		_start_pour(id)
		return
	command.emit(id if id.begins_with("talk:") else "action:" + id)


## Доза: Ной сыплет, стрелка идёт от нуля, игрок останавливает (пробел или клик). Деления —
## только с «Травами и ранами» 2 и когда сыплют одному человеку (Actions.dose_marks):
## в самый раз — светлое, много — жёлтое, слишком много — тёмно-красное. Дошла до конца — высыпал всё.
func _start_pour(id: String) -> void:
	_mg_grab = false
	_mg_pour = id
	_mg_t = 0.0
	_mg_speed = Settings.needle_speed() * Development.pour_speed_factor()  # «Кухня»: за ступень медленнее
	LoopManager.open_strip("action:%s%s0" % [id, Actions.DOSE_SEP])
	_mg_opened_ms = Time.get_ticks_msec()
	minigame.visible = true
	var marks: Array = Actions.dose_marks(id)
	_mg_zone = 0.0
	minigame_label.text = "Сыплешь: останови, когда хватит (пробел или клик)." if not marks.is_empty() \
			else "Сыплешь… сколько — не знаешь. Останови, когда решишь (пробел или клик)."
	var w: float = 400.0
	minigame_bar.custom_minimum_size = Vector2(w, 26)
	minigame_zone.visible = not marks.is_empty()
	minigame_precise.visible = not marks.is_empty()
	minigame_lethal.visible = not marks.is_empty()
	if not marks.is_empty():
		var r: float = float(marks[0]) / 100.0
		var h: float = float(marks[1]) / 100.0
		var l: float = float(marks[2]) / 100.0
		_mg_zone = h - r
		minigame_zone.position = Vector2(w * r, 0)
		minigame_zone.size = Vector2(w * (h - r), 26)
		minigame_precise.position = Vector2(w * h, 0)
		minigame_precise.size = Vector2(w * (l - h), 26)
		minigame_lethal.position = Vector2(w * l, 0)
		minigame_lethal.size = Vector2(w * (1.0 - l), 26)
	minigame_marker.size = Vector2(4, 26)
	minigame_marker.position = Vector2(-2, 0)


func _pour_pos() -> float:
	return clampf(_mg_t * _mg_speed / POUR_SPAN, 0.0, 1.0)


func _refresh_inventory() -> void:
	var throwing: String = ""
	if not WorldState.combat.is_empty():
		var can: Array[String] = Combat.throwables()
		if not can.has(throw_item):
			throw_item = "knife" if can.is_empty() else can[0]
		if not can.is_empty():
			throwing = "бросать: %s (Q)%s" % ["нож" if throw_item == "knife" else ArcData.item_name(throw_item),
					" — точно" if precise and throw_item == "knife" else ""]
	# Переключатель точного броска — только для ножа и только в ход Ноя.
	var show_precise: bool = Combat.is_noah_turn() and throw_item == "knife" and Combat.throwables().has("knife")
	if not show_precise and precise:
		precise = false
	_precise_btn.visible = show_precise
	_precise_btn.set_pressed_no_signal(precise)
	_precise_btn.text = "Точно (%s)" % OS.get_keycode_string(Settings.precise_keycode())
	var wounds: String = wounds_text(WorldState.noah_wounds)
	if not WorldState.combat.is_empty():
		wounds += " из " + wounds_text(Combat.NOAH_WOUNDS_MAX)
	inventory.refresh(wounds, throwing)


## Полураны словами: 0, ½, 1, 1½, 2.
static func wounds_text(halves: int) -> String:
	var whole: int = halves / Combat.WOUND_HALVES
	var half: bool = halves % Combat.WOUND_HALVES != 0
	if whole == 0:
		return "½" if half else "0"
	return "%d%s" % [whole, "½" if half else ""]


# --- журнал ---------------------------------------------------------------

func toggle_journal() -> void:
	if journal.visible:
		journal.visible = false
	else:
		show_journal_page("Память")


## Управление пользуется паузой журнала. Обязательные решения не закрываем за игрока.
func show_journal_page(page: String) -> void:
	if page == "Управление" and not journal.visible and is_modal():
		return
	if page != "Управление":
		SessionLog.journal(page)
	if not journal.visible:
		_show_old_leads = false
		_journal_memory.scroll_vertical = 0
		_journal_noah.scroll_vertical = 0
	for tab: BaseButton in _journal_tabs.get_buttons():
		if (tab as Button).text == page:
			tab.button_pressed = true
	_journal_memory.visible = page == "Память"
	_journal_noah.visible = page == "Ной"
	people_page.visible = page == "Люди"
	pause_page.visible = page == "Управление"
	journal.visible = true
	if not _journal_memory.visible:
		_size_journal(false)
	if pause_page.visible:
		pause_page.refresh()
	elif _journal_noah.visible:
		_refresh_noah_page()
	elif people_page.visible:
		people_page.refresh()
	else:
		_refresh_journal()


# --- страница «Ной» -------------------------------------------------------

## Без чисел: портрет по стадии (после срыва — с трещиной), навыки карточками с насечками,
## шрамы строками, смерти словами Ноя. Только читает Head.
func _refresh_noah_page() -> void:
	for c: Node in _noah_box.get_children():
		c.queue_free()
	var top: HBoxContainer = HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	_noah_box.add_child(top)
	var frame: Control = Control.new()
	frame.custom_minimum_size = Vector2(180, 225)  # 4:5
	top.add_child(frame)
	var face: TextureRect = TextureRect.new()
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face.texture = portrait_texture("noah", str(Development.stage()["id"]))
	frame.add_child(face)
	if Head.cracked:
		var crack: CrackOverlay = CrackOverlay.new()
		crack.set_anchors_preset(Control.PRESET_FULL_RECT)
		frame.add_child(crack)
	if Development.on_edge():
		frame.add_child(edge_mark(Head.deaths.size()))
	var right: VBoxContainer = VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(right)
	var title: Control = Control.new()
	title.custom_minimum_size = Vector2(520, 44)
	right.add_child(title)
	title.add_child(_serif("Ной", 26, Color(0.92, 0.78, 0.5), 520.0))
	if Settings.test_build_on() and Head.beyond_limit():
		right.add_child(_serif("за пределом — тестовая сборка", 16, Color(0.92, 0.78, 0.5), 520.0))
	# Глубокая точка известна заранее (#118): куда уведёт срыв.
	if not Head.cracked and Head.current_point != "":
		var depths: Dictionary = Development.breakdown_depths()
		right.add_child(_serif("Если сорвусь — проснусь %s." % DayTasks.moment_words(maxi(0, Snapshots.point_step(str(depths["far"])))),
				16, Color(0.6, 0.55, 0.45), 520.0))
	# Прозвище по Молве (#125): зеркало того, что обо мне говорят в этой жизни.
	var nick: String = Relations.nickname_line()
	if nick != "":
		var nick_label: Label = _serif(nick, 18, Color(0.88, 0.82, 0.7), 520.0)
		nick_label.name = "nickname"
		right.add_child(nick_label)
	var scars: Array[Dictionary] = Development.scar_list()
	if not scars.is_empty():
		right.add_child(_serif("Шрамы", 16, Color(0.6, 0.55, 0.45), 520.0))
	for sc: Dictionary in scars:
		right.add_child(_serif("%s.  + %s  − %s" % [sc["name"], sc["plus"], sc["minus"]], 16, Color(0.82, 0.77, 0.68), 520.0))
	if not Head.deaths.is_empty():
		_noah_box.add_child(_serif("Смерти", 16, Color(0.6, 0.55, 0.45), 300.0))
	var replayable: Array[int] = Replay.lives_here()
	for i: int in range(Head.deaths.size() - 1, maxi(-1, Head.deaths.size() - 31), -1):
		var d: Dictionary = Head.deaths[i]
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		# Цена смерти задним числом (раздел 16; один знак — один смысл, ревью избыточности B8):
		# тяжёлая — жирной строкой, повторная без нового — бледной. Кляксы и зачёркивания здесь нет.
		var stale: bool = bool(d.get("stale", false))
		var dl: Label = _serif(death_line(d), 16, Color(0.78, 0.74, 0.66, 0.65 if stale else 1.0), 680.0)
		if bool(d.get("heavy", false)):
			dl.add_theme_font_override("font", _bold_font())
		line.add_child(dl)
		# «В этот раз — дальше» (раздел 16): рукой Ноя — в той жизни дожил в бою до нового хода или
		# увидел новую цепочку.
		if bool(d.get("further", false)):
			var fl: Label = _serif("«%s»" % further_mark(), 15, Color(0.85, 0.66, 0.42), 220.0)
			fl.add_theme_font_override("font", _italic_font())
			line.add_child(fl)
		# «Повторить путь»: жизни с той точки, где Ной сейчас, — пока он ещё ничего не сделал.
		# В демо выбор скрыт (ревью избыточности B10): только последняя жизнь — клавиша R.
		var rec: int = int(d.get("rec", -1))
		if LIFE_PICKER and str(d.get("arc", Head.arc)) == Head.arc and str(d["from"]) == Head.current_point and replayable.has(rec):
			var b: Button = Button.new()
			b.text = "повторить"
			b.disabled = not Replay.can_start()
			b.tooltip_text = "Проиграть эту жизнь до последнего решения" if not b.disabled \
					else "Только сразу после возврата: в первую минуту, пока Ной ничего не сделал"
			b.pressed.connect(func() -> void:
				journal.visible = false
				replay_life.emit(rec))
			line.add_child(b)
			if Replay.has_fight(rec):
				var fb: Button = Button.new()
				fb.text = "повтор боя"
				fb.disabled = b.disabled
				fb.tooltip_text = "Сразу к бою той жизни и дальше ход за ходом; клик или клавиша — дальше сам" \
						if not fb.disabled else b.tooltip_text
				fb.pressed.connect(func() -> void:
					journal.visible = false
					replay_fight.emit(rec))
				line.add_child(fb)
		_noah_box.add_child(line)
	# Что Ной сделал (раздел 16): первый раз каждого вида поступка, словами Ноя (deeds.json).
	if not Head.deeds.is_empty():
		_noah_box.add_child(_serif("Что Ной сделал", 16, Color(0.6, 0.55, 0.45), 300.0))
		for k: String in Head.deeds:
			_noah_box.add_child(_serif(str(ArcData.deeds().get(k, k)), 16, Color(0.78, 0.74, 0.66), 680.0))
	_noah_box.add_child(_serif("Навыки", 16, Color(0.6, 0.55, 0.45), 300.0))
	var grid: GridContainer = GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_noah_box.add_child(grid)
	# Взятые навыки — первыми. Рубашкой остаются только незнакомые.
	var ids: Array = Development.skills.keys()
	ids.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ra: bool = Head.skill_rank(str(a)) > 0
		var rb: bool = Head.skill_rank(str(b)) > 0
		return str(a) < str(b) if ra == rb else ra)
	for id: Variant in ids:
		var back: bool = Head.skill_rank(str(id)) == 0 and not Head.seen_skills.has(str(id))
		grid.add_child(_skill_card(str(id), back, 126.0))


## Выбор старой жизни для «Повторить путь» в списке смертей. В демо выключен (ревью избыточности
## B10: старые записи расходятся с миром рано); включить, если лог покажет спрос.
const LIFE_PICKER: bool = false


## Одна и та же запись на странице «Ной» и при наведении на пятно смерти.
static func death_line(d: Dictionary) -> String:
	var text: String = "«%s»" % ArcData.death_words(str(d["cause"]))
	if str(d.get("arc", Head.arc)) == Head.arc:
		var parts: PackedStringArray = []
		var place: String = _place_of(int(d.get("x", -1)), int(d.get("y", -1)))
		if place != "":
			parts.append(place)
		var killer: String = Relations.nameless_name(Head.death_by_of(d))
		if killer != "":
			parts.append(killer)  # прозвище безымянного убийцы (#125)
		for p: Dictionary in ArcData.return_points():
			if p["id"] == d.get("to", "") and str(p.get("label", "")) != "":
				parts.append(str(p["label"]))
				break
		if not parts.is_empty():
			text += " — " + ", ".join(parts)
	if Head.is_breakdown(d):
		return text
	return "%s (%s)" % [text, return_summary(d)]


## Где умер, словами: самая маленькая зона с подписью, в которую попадает клетка.
static func _place_of(x: int, y: int) -> String:
	var best: String = ""
	var best_area: int = 1 << 30
	var zones: Dictionary = ArcData.zones()
	for z: Variant in zones:
		var zd: Dictionary = zones[z]
		var r: Array = zd.get("rect", [])
		if r.size() < 4 or not zd.has("label"):
			continue
		var area: int = int(r[2]) * int(r[3])
		if x >= int(r[0]) and y >= int(r[1]) and x < int(r[0]) + int(r[2]) and y < int(r[1]) + int(r[3]) and area < best_area:
			best = str(zd["label"])
			best_area = area
	return best


## Арт интерфейса: карты навыков (400×610, внизу пустая полоса под насечки) и кляксы
## (512×512, чёрное с альфой, цвет задаёт движок). Нет файла — серая заглушка.
const CARD_ART: String = "res://art/ui/cards/skill_card_%s.png"
const BLOT_ART: String = "res://art/ui/blots/ink_blot_%s_%s.png"
const INK: Color = Color(0.12, 0.09, 0.07)
const INK_ON_DARK: Color = Color(0.62, 0.53, 0.4)


static func card_texture(sid: String) -> Texture2D:
	var path: String = CARD_ART % sid
	return load(path) if ResourceLoader.exists(path) else null


## Клякса по виду и номеру: варианты a/b чередуются. Один знак — один смысл (ревью
## избыточности B8): в игре только smear — порченая запись в памяти — и small — пятна смерти
## на земле. Остальные файлы в art/ui/blots лежат, но не используются.
static func blot_texture(kind: String, n: int = 0) -> Texture2D:
	var ids: Dictionary = {"round": 1, "splash": 2, "drips": 3, "small": 4, "smear": 5, "thumbprint": 6,
			"ring": 7, "spatter": 8, "scribble": 9}
	var path: String = BLOT_ART % ["%d_%s" % [ids.get(kind, 1), kind], "a" if n % 2 == 0 else "b"]
	return load(path) if ResourceLoader.exists(path) else null


## Один рисунок и одна пропорция для раздачи и страницы «Ной».
func _skill_art(sid: String, face_down: bool, blot: bool, w: float) -> CardArt:
	var card: CardArt = CardArt.new()
	card.custom_minimum_size = Vector2(w, w * 610.0 / 400.0)
	card.tex = card_texture("back" if face_down else sid)
	card.rank = -1 if face_down else Head.skill_rank(sid)
	card.max_rank = Development.MAX_RANK
	if blot:
		var crack: CrackOverlay = CrackOverlay.new()
		crack.set_anchors_preset(Control.PRESET_FULL_RECT)
		crack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(crack)
	return card


## На странице «Ной» видны только уже изученные ступени знакомой карты.
func _skill_card(sid: String, face_down: bool, w: float) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.add_child(_skill_art(sid, face_down, false, w))
	if face_down:
		return box
	var sd: Dictionary = Development.skills.get(sid, {})
	var rank: int = Head.skill_rank(sid)
	var ranks: Array = sd.get("ranks", [])
	box.add_child(_serif(str(sd.get("name", sid)), 17 if w >= 180.0 else 15, Color(0.9, 0.8, 0.6), w))
	if str(sd.get("each_rank", "")) != "":
		box.add_child(_serif("С каждой ступенью: " + str(sd["each_rank"]), 13, Color(0.62, 0.7, 0.55), w))
	for r: int in range(mini(rank, ranks.size())):
		box.add_child(_serif("· " + str(ranks[r]), 13, Color(0.72, 0.67, 0.58), w))
	return box


## Цифра и кнопка выбирают только уже открывшуюся для выбора карту.
func skip_cards() -> void:
	if not skill_panel.visible:
		return
	Development.skip_cards()
	_deal_for = ""
	refresh()


func take_card(i: int) -> void:
	if not skill_panel.visible or not _skill_cards.can_pick(i):
		return
	var sid: String = Development.choose_card(i)
	if sid == "":
		return
	var sd: Dictionary = Development.skills.get(sid, {})
	var ranks: Array = sd.get("ranks", [])
	var r: int = Head.skill_rank(sid) - 1
	notice.emit("Навык: %s — %s" % [sd.get("name", sid), ranks[r] if r >= 0 and r < ranks.size() else ""])
	_deal_for = ""  # Ещё одна раздача может совпасть с прошлой по составу и состояниям.
	refresh()


## Хранится лишь последняя жизнь, в которой добавился обрывок каждой реплики.
## Вблизи реплика могла уже сложиться целиком, не меняя эту отметку.
static func _new_fragment(life: int) -> bool:
	for id: String in Head.fragment_lives:
		var last: Array = Head.fragment_lives[id]
		if int(last[0]) != life or not Timeline.line_text.has(id):
			continue
		var got: Array = Head.fragments.get(id, [])
		if got.has(int(last[1])) and got.size() < str(Timeline.line_text[id]).split("|").size():
			return true
	return false


## Только последнюю запись можно прямо сопоставить с предыдущей жизнью.
## Срыв тоже меняет номер жизни. Старым записям не приписываем конкретную находку.
static func return_summary(d: Dictionary) -> String:
	var latest: bool = not Head.deaths.is_empty() and is_same(d, Head.deaths.back()) \
			and str(d.get("arc", Head.arc)) == Head.arc
	var fragment: bool = latest and _new_fragment(Head.total_lives - 1)
	var fresh: bool = bool(d.get("fresh", false))
	var stale: bool = bool(d.get("stale", false))
	var heavy: bool = bool(d.get("heavy", false))
	var notes: PackedStringArray = []
	if fragment:
		notes.append("запомнил обрывок")
	if fresh:
		notes.append("было и новое открытие" if fragment else "узнал новое")
	elif latest and Head.fragments.is_empty() and stale and not heavy:
		notes.append("опять то же. И ничего нового")
	else:
		notes.append("повтор без открытия" if stale else "без открытия")
	if heavy:
		notes.append("тяжёлая")
	if stale or heavy:
		notes[-1] += " — вдвое больше стресса"
	else:
		notes.append("обычная цена")
	return ", ".join(notes)  # очков смерть не даёт: они копятся в жизни (копилка, #120)


static func return_mark() -> String:
	var d: Dictionary = Head.last_death()
	if d.is_empty() or str(d.get("arc", Head.arc)) != Head.arc:
		return ""
	return "Прошлая смерть — %s." % return_summary(d)


func _size_journal(compact: bool) -> void:
	var inset: float = 0.23 if compact else 0.12
	journal.anchor_left = inset
	journal.anchor_right = 1.0 - inset
	journal.anchor_top = 0.23 if compact else 0.06
	journal.anchor_bottom = 1.0 - journal.anchor_top


func _refresh_journal() -> void:
	var t: String = ""
	if _new_fragment(Head.total_lives):
		t += "В этой жизни я запомнил обрывок"
		t += " и узнал новое.\n" if Head.saw_new_this_life() else ". Для открытия нужна вся фраза.\n"
	elif Head.saw_new_this_life():
		t += "В этой жизни я уже узнал новое\n"
	elif not Head.fragments.is_empty():
		t += "В этой жизни пока без открытий\n"
	else:
		t += "В этой жизни пока ничего нового\n"
	var mark: String = return_mark()
	if mark != "":
		t += "[i]%s[/i]\n" % mark
	var leads: Array[Dictionary] = Knowledge.open_leads(0)
	if not leads.is_empty():
		t += "\n[color=#eac782][b]Зацепки[/b][/color]\n"
	for i: int in range(leads.size()):
		if i == Knowledge.MAX_LEADS_SHOWN:
			var more: String = "и ещё %d — давние" % (leads.size() - i)
			t += "[url=old_leads]%s[/url]\n" % ("свернуть давние" if _show_old_leads else more)
			if not _show_old_leads:
				break
		t += "• %s\n" % leads[i]["text"]
	var e: Dictionary = Errands.current()
	if not e.is_empty():
		t += "\n[color=#eac782][b]Поручение[/b][/color] · %s (%s)\n" % [e["text"], _errand_status()]
	# Цепочки (раздел 11): «звено → звено → …» — что Ной видел цепью, без пометки «факт».
	if not Head.chains.is_empty():
		t += "\n[b]Цепочки[/b]\n"
		for c: Variant in Head.chains:
			t += "• %s\n" % Knowledge.chain_line(c)
	var unfinished: Array[String] = Knowledge.unfinished_lines()
	if not unfinished.is_empty():
		t += "\n[b]Недослышанное[/b]\n"
		for phrase: String in unfinished:
			t += "• %s\n" % phrase.replace("[", "[lb]")
	if not Head.facts.is_empty():
		t += "\n[b]Записи[/b] (%d)" % Head.facts.size()
	_size_journal(Head.facts.is_empty() and Head.chains.is_empty() and unfinished.is_empty()
			and not _show_old_leads)
	journal_text.text = t
	for c: Node in journal_facts.get_children():
		journal_facts.remove_child(c)
		c.queue_free()
	# Новое — в начале каждого раздела. Внутри обеих групп сохраняется порядок открытия.
	var groups: Dictionary = {}
	for i: int in range(Head.facts.size()):
		var category: String = ArcData.fact_category(Head.facts[i])
		if not groups.has(category):
			groups[category] = []
		groups[category].append(i)
	for category: String in groups:
		var title: Label = Label.new()
		title.text = _category(category)
		title.add_theme_color_override("font_color", Color("eac782"))
		journal_facts.add_child(title)
		for fresh: bool in [true, false]:
			for i: int in groups[category]:
				if (i >= Head.facts_at_life_start) == fresh:
					_add_fact_row(i, fresh)
	# Забытое при срыве (#118): размытые записи — почти не видно, что там было. Не клякса: клякса —
	# только испорченная запись (один знак — один смысл).
	if not Head.forgotten.is_empty():
		var lost: Label = Label.new()
		lost.text = "Забытое"
		lost.add_theme_color_override("font_color", Color(0.6, 0.55, 0.45))
		journal_facts.add_child(lost)
		for f: String in Head.forgotten:
			var faded: RichTextLabel = RichTextLabel.new()
			faded.bbcode_enabled = true
			faded.fit_content = true
			faded.scroll_active = false
			faded.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			faded.text = "[i]%s[/i]" % fact_line(f)
			faded.modulate = Color(1, 1, 1, 0.22)
			journal_facts.add_child(faded)


func _add_fact_row(i: int, is_new: bool) -> void:
	var f: String = Head.facts[i]
	var row: HBoxContainer = HBoxContainer.new()
	var line: RichTextLabel = RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var fresh: String = "[color=#eac782][b]Новое · [/b][/color]" if is_new else ""
	line.text = fresh + fact_line(f)
	row.add_child(line)
	if Head.corrupted.has(f):
		# Неуверенная запись: размазанная клякса у строки.
		var blot: TextureRect = TextureRect.new()
		blot.texture = blot_texture("smear", i)
		blot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		blot.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		blot.custom_minimum_size = Vector2(46, 22)
		blot.modulate = INK_ON_DARK
		row.add_child(blot)
	journal_facts.add_child(row)


## Что закрывает клякса в испорченной записи: blur из данных, иначе первое имя (слово с большой
## буквы не в начале), иначе самое длинное слово. Только показ.
static func blot_part(text: String, blur: String) -> String:
	if blur != "" and text.contains(blur):
		return blur
	var words: PackedStringArray = text.split(" ", false)
	var longest: String = ""
	for i: int in range(words.size()):
		var w: String = words[i].strip_edges().trim_suffix(",").trim_suffix(".").trim_suffix(":").trim_suffix(";")
		if w == "":
			continue
		if i > 0 and w.substr(0, 1) != w.substr(0, 1).to_lower():
			return w
		if w.length() > longest.length():
			longest = w
	return longest


## Строка факта в журнале. Догадка, которую Ной проверил, — правка его рукой: подтвердилась —
## обведена, опровергнута — зачёркнута (раздел 8, «Проверенная догадка»). Только читает Head.
static func fact_line(f: String) -> String:
	var body: String = ArcData.fact_text(f).replace("[", "[lb]")
	if Head.corrupted.has(f):
		# Порча памяти (раздел 8; ревью избыточности B12): клякса закрывает часть записи — имя, время
		# или место; ложного текста нет, остальное читается.
		var part: String = blot_part(ArcData.fact_text(f), ArcData.fact_blur(f)).replace("[", "[lb]")
		if part != "":
			body = body.replace(part, "[bgcolor=#1b1510][color=#1b1510]%s[/color][/bgcolor]" % part)
	var text: String = body
	match str(Head.guess_marks.get(f, "")):
		"confirmed":
			text = "[color=#d8c08a]◯ %s[/color] [i](обвёл)[/i]" % text
		"refuted":
			text = "[s]%s[/s] [i](зачеркнул)[/i]" % text
	if Knowledge.is_impossible(f):
		text += " [color=#bcb4a8][i](в этой жизни не слышал)[/i][/color]"
	return text


static func _category(c: String) -> String:
	return str({"fact": "Факты", "secret": "Тайны", "routine": "Распорядок", "word": "Слова", "guess": "Догадки"}.get(c, c))


func _errand_status() -> String:
	return str({"active": "идёт", "done": "сделано", "abandoned": "брошено"}.get(str(WorldState.errand.get("status", "")), ""))


# --- разговор -------------------------------------------------------------

const LEVER_NAMES: Dictionary = {"fact": "ФАКТ", "lie": "ЛОЖЬ", "favor": "УСЛУГА", "leverage": "СЛАБОСТЬ", "fear": "СТРАХ"}
## Пометка жестокого ответа (#cruel, #cruel_of) в окне разговора.
const CRUEL_MARK: String = "ЖЕСТОКО"
const COLOR_NPC: String = "#d9b779"
const COLOR_NOAH: String = "#9fb4c7"
const COLOR_HEARD: String = DialoguePanel.HEARD_HEX
const COLOR_TEXT: String = "#e8e2d6"
const COLOR_CURRENT: String = "#fff1d2"
const COLOR_FAMILIAR: String = "#d7d4cc"
const COLOR_PAST: String = "#aba599"


## Окно разговора как в Disco Elysium: колонка справа, портрет, история реплик, ответы.
func _build_dialogue() -> void:
	dialogue = PanelContainer.new()
	dialogue.anchor_left = 0.64
	dialogue.anchor_right = 1.0
	dialogue.anchor_top = 0.0
	dialogue.anchor_bottom = 1.0
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = DialoguePanel.BACKGROUND
	sb.border_color = Color("b38f53")
	sb.border_width_left = 2
	sb.content_margin_left = 26
	sb.content_margin_right = 22
	sb.content_margin_top = 20
	sb.content_margin_bottom = 20
	dialogue.add_theme_stylebox_override("panel", sb)
	add_child(dialogue)
	_dialogue_body = DialoguePanel.new()
	dialogue.add_child(_dialogue_body)
	var head: HBoxContainer = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	var frame: PanelContainer = PanelContainer.new()
	frame.custom_minimum_size = Vector2(132, 165)  # 4:5, как портреты для игры (480×600)
	var fsb: StyleBoxFlat = StyleBoxFlat.new()
	fsb.bg_color = Color(0.12, 0.11, 0.1)
	fsb.border_color = Color("d8ad66")
	fsb.set_border_width_all(1)
	fsb.set_content_margin_all(4)
	frame.add_theme_stylebox_override("panel", fsb)
	head.add_child(frame)
	dialogue_portrait = TextureRect.new()
	dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	frame.add_child(dialogue_portrait)
	dialogue_portrait_stub = Label.new()
	dialogue_portrait_stub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialogue_portrait_stub.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialogue_portrait_stub.add_theme_font_override("font", _dialogue_font)
	dialogue_portrait_stub.add_theme_font_size_override("font_size", 54)
	dialogue_portrait_stub.add_theme_color_override("font_color", Color(0.85, 0.72, 0.48))
	frame.add_child(dialogue_portrait_stub)
	var person: VBoxContainer = VBoxContainer.new()
	person.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	person.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_child(person)
	dialogue_name = Label.new()
	dialogue_name.add_theme_font_override("font", _dialogue_font)
	dialogue_name.add_theme_font_size_override("font_size", 29)
	dialogue_name.add_theme_color_override("font_color", DialoguePanel.GOLD)
	dialogue_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	person.add_child(dialogue_name)
	_dialogue_mood = Label.new()
	_dialogue_mood.add_theme_font_override("font", _italic_font())
	_dialogue_mood.add_theme_font_size_override("font_size", 17)
	_dialogue_mood.add_theme_color_override("font_color", Color("d5c5a7"))
	_dialogue_mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	person.add_child(_dialogue_mood)
	dialogue_text = RichTextLabel.new()
	dialogue_text.bbcode_enabled = true
	dialogue_text.scroll_following = true
	dialogue_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dialogue_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dialogue_text.add_theme_font_override("normal_font", _dialogue_font)
	dialogue_text.add_theme_font_override("bold_font", _dialogue_font)
	dialogue_text.add_theme_font_size_override("normal_font_size", 18)
	dialogue_text.add_theme_font_size_override("bold_font_size", 18)
	dialogue_text.add_theme_constant_override("line_separation", 6)
	dialogue_options = VBoxContainer.new()
	_dialogue_body.setup(head, dialogue_text, dialogue_options, _dialogue_font)
	dialogue.visible = false
	Dialogues.node_shown.connect(func(_d: String, _n: String) -> void: _append_node())
	Dialogues.closed.connect(_archive_node)
	LoopManager.world_restored.connect(func(info: Dictionary) -> void:
		if str(info["reason"]) in ["death", "next_arc", "new_game"]:
			_history.clear()
			_current_lines.clear()
			dialogue_text.clear())


## Портрет: res://art/portraits/<код>/<выражение>.png (код — npcs.json → portrait, иначе код
## человека: Лия и Пия — одно лицо). Выражение — из тега реплики [#mood=…] (рычаг «страх» —
## afraid), иначе: зол или ловил Ноя в этой жизни дважды и больше — angry (пьяный — drunk_angry);
## ловил раз или насторожен — wary; пьян — drunk (в стельку — drunk2), иначе calm (ревью
## избыточности B2: лицо — по поимкам, отдельного подозрения нет). Нет такого файла — ближайшее (PORTRAIT_FALLBACK), потом calm;
## нет и его — буква-заглушка.
func _portrait(who: String, mood: String) -> String:
	var expr: String = portrait_expr(who, mood)
	var tex: Texture2D = portrait_texture(who, expr)
	dialogue_portrait.texture = tex
	dialogue_portrait_stub.visible = tex == null
	dialogue_portrait_stub.text = ArcData.npc_name(who).substr(0, 1)
	return expr


## Выражение лица собеседника (см. _portrait). Только читает WorldState.
static func portrait_expr(who: String, mood: String) -> String:
	var expr: String = mood
	if expr == "":
		expr = "calm"
		var drunk: int = int(WorldState.npc_state(who, "drunk"))
		var caught: int = int(WorldState.npcs[who]["catches"]) if WorldState.npcs.has(who) else 0
		# Ной ударил его жестоким словом (hurt) — зол до конца жизни, даже если данные успокоили mood.
		if str(WorldState.npc_state(who, "mood")) == "angry" or int(WorldState.npc_state(who, "hurt")) == 1 \
				or caught >= 2:
			expr = "drunk_angry" if drunk >= 1 else "angry"
		elif caught == 1 or int(WorldState.npc_state(who, "alert")) == 1:
			expr = "wary"
		elif drunk >= 2:
			expr = "drunk2"
		elif drunk >= 1:
			expr = "drunk"
	return expr


## Нет лица для выражения — какое взять вместо (по порядку), потом calm.
const PORTRAIT_FALLBACK: Dictionary = {"drunk_angry": ["angry", "drunk"], "drunk2": ["drunk"]}


static func portrait_texture(who: String, expr: String) -> Texture2D:
	var face: String = who
	if who != "noah" and ArcData.npcs().has(who):
		face = str((ArcData.npcs()[who] as Dictionary).get("portrait", who))
	var tries: Array = [expr]
	tries.append_array(PORTRAIT_FALLBACK.get(expr, []))
	tries.append("calm")
	for e: Variant in tries:
		for ext: String in ["png", "jpg", "webp"]:
			var path: String = "res://art/portraits/%s/%s.%s" % [face, e, ext]
			if ResourceLoader.exists(path):
				return load(path)
	return null


func _speaker(who: String) -> String:
	return "НОЙ" if who == "noah" else ArcData.npc_name(who).to_upper()


func _remember_line(who: String, text: String) -> void:
	_history.append("[color=%s]%s[/color] [color=%s]— %s[/color]" % [
			COLOR_NOAH if who == "noah" else COLOR_NPC, _speaker(who), COLOR_PAST, text])


## В истории собеседник может уже не совпадать с портретом.
func _archive_node() -> void:
	for line: Dictionary in _current_lines:
		_remember_line(line["who"], line["text"])
	_current_lines.clear()


func _append_node() -> void:
	_archive_node()
	_current_lines = Dialogues.current_lines()


func _transcript(who: String) -> String:
	var text: String = ""
	var previous: String = ""
	for line: Dictionary in _current_lines:
		var speaker: String = line["who"]
		if not text.is_empty():
			text += "\n" if previous == speaker else "\n\n"
		# Первый говорящий уже назван в шапке. После смены голоса подписываем и его.
		if speaker != previous and (speaker != who or previous != ""):
			text += "[color=%s]%s — [/color]" % [COLOR_NOAH if speaker == "noah" else COLOR_NPC, _speaker(speaker)]
		var color: String = COLOR_CURRENT if Dialogues.fresh_keys.has(line["key"]) else COLOR_FAMILIAR
		text += "[font_size=20][color=%s]%s[/color][/font_size]" % [color, line["text"]]
		previous = speaker
	# Длинную историю соединяем с репликой один раз, после оформления всех строк.
	var paragraphs: PackedStringArray = PackedStringArray(_history)
	if not text.is_empty():
		paragraphs.append(text)
	return "\n\n".join(paragraphs)


func _refresh_dialogue() -> void:
	var was_open: bool = dialogue.visible
	if Catches.offer_open():
		_refresh_catch_offer()
		return
	dialogue.visible = Dialogues.is_open()
	if not dialogue.visible:
		return
	var d: Dictionary = WorldState.dialogue
	var who: String = str(Dialogues.dialogues[d["id"]]["who"])
	if not was_open and _history.is_empty() and _current_lines.is_empty():
		_append_node()  # открыли после загрузки — показать текущий узел
	var last_mood: String = ""
	for l: Dictionary in Dialogues.current_lines():
		if l["who"] == who and str(l["mood"]) != "":
			last_mood = str(l["mood"])
	var expr: String = _portrait(who, last_mood)
	# Подпись под именем — настроение портрета (без чисел).
	var faces: Dictionary = {"calm": "спокоен", "wary": "насторожен", "angry": "зол", "afraid": "напуган",
			"drunk": "пьян", "drunk2": "пьян в стельку", "drunk_angry": "пьян и зол"}
	var caption: String = str(faces.get(expr, ""))
	dialogue_name.text = ArcData.npc_name(who)
	_dialogue_mood.text = caption
	_dialogue_body.update_text(_transcript(who))
	var opts: Array[Dictionary] = Dialogues.options()
	if not _dialogue_body.replace_options(opts):
		return
	for i: int in range(opts.size()):
		var o: Dictionary = opts[i]
		var tags: Array[String] = []
		if bool(o.get("cruel", false)):
			tags.append(CRUEL_MARK)
		if LEVER_NAMES.has(str(o["type"])):
			tags.append(LEVER_NAMES[o["type"]])
		_dialogue_body.add_reply(i, o, tags, _choose.bind(str(o["id"]), str(o["text"])))


func _choose(oid: String, text: String) -> void:
	_archive_node()
	if text != "…":
		_remember_line("noah", text)
	command.emit("say:" + oid)


## Поймали, и тот берёт вино (Catches): то же окно справа — кто поймал и три ответа.
func _refresh_catch_offer() -> void:
	var by: String = str(WorldState.catch_offer["by"])
	dialogue.visible = true
	inventory.visible = false
	_portrait(by, "angry")
	dialogue_name.text = ArcData.npc_name(by)
	_dialogue_mood.text = "поймал"
	_dialogue_body.update_text("[color=%s]%s[/color] [color=#a39987]—[/color] [color=%s]%s[/color]" % [
			COLOR_NPC, _speaker(by), COLOR_TEXT, Catches.offer_line(by)])
	var opts: Array[Dictionary] = Catches.options()
	if not _dialogue_body.replace_options(opts):
		return
	for i: int in range(opts.size()):
		var oid: String = str(opts[i]["id"])
		_dialogue_body.add_reply(i, opts[i], [], func() -> void: command.emit("bribe:" + oid))


## Пробел в «Откуда знаешь?» — тот же ответ, что в прошлый раз.
func say_repeat() -> void:
	var oid: String = Dialogues.repeat_option()
	for o: Dictionary in Dialogues.options():
		if str(o["id"]) == oid:
			_choose(oid, str(o["text"]))
			return


func say_option(index: int) -> void:
	if Catches.offer_open():
		var offer: Array[Dictionary] = Catches.options()
		if index < offer.size():
			command.emit("bribe:" + str(offer[index]["id"]))
		return
	var opts: Array[Dictionary] = Dialogues.options()
	if index < opts.size():
		_choose(str(opts[index]["id"]), str(opts[index]["text"]))


# --- бой ------------------------------------------------------------------

func _refresh_combat() -> void:
	turn_strip.refresh(playing)


## Бросок: вещь — сразу; нож без брони или из укрытия — сразу; иначе мини-игра.
## part: body / arm / leg / precise (точный объявляется до броска — полоса сужается).
func throw_at(uid: String, part: String) -> void:
	var item: String = throw_item
	if item != "knife":
		precise = false
		command.emit("cthrow:%s,body,auto,%s" % [uid, item])
		return
	var zone: float = Combat.throw_zone(uid, part)
	if zone == 0.0:
		SessionLog.blocked("cthrow", "no_zone")
		notice.emit("Нож не возьмёт")
		return
	precise = false  # объявлен на этот бросок
	if zone < 0.0 or Combat.sure_hit():
		command.emit("cthrow:%s,%s,auto" % [uid, part])
		return
	_mg_grab = false
	_mg_target = uid
	_mg_part = part
	LoopManager.open_strip("cthrow:%s,%s,miss" % [uid, part])
	_show_band(zone)


## Переключить точный бросок (клавиша Settings.precise_key).
func toggle_precise() -> void:
	if Combat.is_noah_turn() and throw_item == "knife":
		precise = not precise
		_refresh_inventory()


## Следующая вещь для броска (Q).
func next_throwable() -> void:
	var can: Array[String] = Combat.throwables()
	if can.is_empty():
		return
	throw_item = can[(can.find(throw_item) + 1) % can.size()]
	_refresh_inventory()


## Хватка: та же полоса. Центр — не схватили, полоса — слабо, мимо — крепко.
func _maybe_grab_band() -> void:
	# В повторе ответ на хватку уже записан (cgrab) — полосу не показывать, время не останавливать.
	if Combat.is_grab() and not minigame.visible and not playing and not Replay.active:
		_mg_grab = true
		LoopManager.open_strip("cgrab:miss")
		_show_band(Combat.grab_zone())


## Стрелка ходит ровно: стресс только сужает полосу (это видно до броска), дрожь — только в
## анимации. Скорость — Settings.needle_speed() («медленная стрелка», F8), берётся на весь бросок.
func _show_band(zone: float) -> void:
	_mg_zone = zone
	_mg_pour = ""
	_mg_t = -(WINDUP_GRAB if _mg_grab else WINDUP_THROW)
	_mg_speed = Settings.needle_speed()
	_mg_opened_ms = Time.get_ticks_msec()
	minigame.visible = true
	minigame_label.text = "Хватка: останови бегунок в центре (пробел или клик)." if _mg_grab \
			else "Бросок: останови бегунок в светлой зоне (пробел или клик)."
	minigame_zone.visible = true
	minigame_lethal.visible = false
	var w: float = 400.0
	minigame_bar.custom_minimum_size = Vector2(w, 26)
	minigame_zone.position = Vector2(w * (0.5 - zone / 2.0), 0)
	minigame_zone.size = Vector2(w * zone, 26)
	# Центр полосы нужен только хватке; точный бросок объявляется до броска.
	var pw: float = zone * Combat.GRAB_CENTER_SHARE
	minigame_precise.visible = _mg_grab
	minigame_precise.position = Vector2(w * (0.5 - pw / 2.0), 0)
	minigame_precise.size = Vector2(w * pw, 26)
	minigame_marker.size = Vector2(4, 26)


func stop_minigame() -> void:
	if not minigame.visible or (_mg_pour == "" and _mg_t < 0.0):
		return  # в замахе нажатие не считается
	var elapsed_ms: int = Time.get_ticks_msec() - _mg_opened_ms
	minigame.visible = false
	LoopManager.close_strip()
	if _mg_pour != "":
		var dose: int = roundi(_pour_pos() * 100.0)
		SessionLog.minigame("dose", _mg_zone, dose, 1, elapsed_ms)
		command.emit("action:%s%s%d" % [_mg_pour, Actions.DOSE_SEP, dose])
		_mg_pour = ""
		return
	var phase: float = _mg_t * _mg_speed
	var pass_number: int = floori(phase / PI) + 1
	var pos: float = 0.5 - 0.5 * cos(phase)
	var off: float = absf(pos - 0.5)
	if _mg_grab:
		var grab: String = "miss"
		if off <= _mg_zone * Combat.GRAB_CENTER_SHARE / 2.0:
			grab = "center"
		elif off <= _mg_zone / 2.0:
			grab = "band"
		SessionLog.minigame("grab", _mg_zone, grab, pass_number, elapsed_ms)
		command.emit("cgrab:" + grab)
		return
	# Промах по таймингу — обычный результат, как без мини-игры.
	var result: String = "hit" if _mg_zone > 0.0 and off <= _mg_zone / 2.0 else "miss"
	_throw_misses = _throw_misses + 1 if result == "miss" else 0
	if _throw_misses >= MISSES_FOR_SLOW_HINT and not Settings.slow_needle and not _slow_hint_given:
		_slow_hint_given = true
		notice.emit("Не успеваешь за стрелкой? F8 — медленная стрелка (есть и в паузе)")
	SessionLog.minigame("throw", _mg_zone, result, pass_number, elapsed_ms)
	command.emit("cthrow:%s,%s,%s" % [_mg_target, _mg_part, result])


func _process(delta: float) -> void:
	_update_hold(Time.get_ticks_msec())
	if minigame.visible:
		_mg_t += delta
		var w: float = minigame_bar.size.x
		if _mg_pour != "":
			minigame_marker.position = Vector2(_pour_pos() * w - 2.0, 0)
			if _pour_pos() >= 1.0:
				stop_minigame()  # высыпал всё
		else:
			# Стрелка стартует с края шкалы, а не из центра зоны (ревью Fable 11.12, П5).
			minigame_marker.position = Vector2((0.5 - 0.5 * cos(maxf(_mg_t, 0.0) * _mg_speed)) * w - 2.0, 0)
	if _moment_i >= 0:
		_moment_left -= delta
		if _moment_left <= 0.0:
			_next_moment()


# --- навыки, срыв, конец игры --------------------------------------------

## Срыв (#118): ждёт выбора глубины — окно с одной или двумя точками; сразу после возврата, если
## можно сорваться добровольно, — кнопка «Сорваться».
func _refresh_breakdown() -> void:
	var choice: Dictionary = Head.breakdown_choice
	breakdown_panel.visible = not choice.is_empty() and not overlay.visible and not arc_end_panel.visible
	break_button.visible = choice.is_empty() and not overlay.visible and not skill_panel.visible \
			and not Recorder.has_non_look and Development.can_break_voluntarily()
	var key: String = JSON.stringify(choice)
	if key == _breakdown_key:
		return
	_breakdown_key = key
	for ch: Node in _breakdown_box.get_children():
		ch.queue_free()
	if choice.is_empty():
		return
	_breakdown_box.add_child(_serif("Больше не могу." if not bool(choice.get("voluntary", false)) else "Хватит.", 22, Color(0.92, 0.78, 0.5), 480.0))
	_breakdown_box.add_child(_serif("Где проснуться? Всё, что было после, забудется. Руки и шрамы — останутся.", 16, Color(0.82, 0.77, 0.68), 480.0))
	var options: Array = [["near", "Ближе"], ["far", "Глубже"]]
	if str(choice["near"]) == str(choice["far"]):
		options = [["near", "Проснуться"]]
	for o: Array in options:
		var point: String = str(choice[o[0]])
		var b: Button = Button.new()
		b.text = "%s — %s, %s" % [o[1], DayTasks.moment_words(maxi(0, Snapshots.point_step(point))), Snapshots.point_label(point)]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(Development.choose_breakdown.bind(str(o[0])))
		_breakdown_box.add_child(b)

## Три карты после смерти: ложатся рубашкой вверх и переворачиваются по одной.
## Закрытые стадией остаются рубашкой (берутся вслепую), под кляксой — не берутся.
func _refresh_skills() -> void:
	var visible_now: bool = not Head.skill_deal.is_empty() and Head.skill_points > 0 and not overlay.visible \
			and not arc_end_panel.visible
	skill_panel.visible = visible_now
	_skill_shade.visible = visible_now
	buttons_box.visible = not visible_now and not pause_page.is_visible_in_tree()
	inventory.visible = not dialogue.visible and not visible_now and (not person_menu or debug or not WorldState.combat.is_empty())
	if not inventory.visible:
		_precise_btn.visible = false
	if not visible_now:
		_deal_key = ""
		_deal_for = ""
		return
	var deal: String = JSON.stringify(Head.skill_deal)
	if deal != _deal_for:
		_deal_for = deal
		_deal_key = ""
		_cards_shown = 0
		_deal_turn += 1
		_skill_cards.start_deal(Head.skill_deal.size())
		_flip_next(_deal_turn)
	_skill_cards.reveal(Head.skill_deal, _cards_shown)
	var key: String = "%s|%s" % [return_line, card_changes]
	if key == _deal_key:
		return
	_deal_key = key
	for child: Node in skill_box.get_children():
		if child != _skill_cards:
			skill_box.remove_child(child)
			child.queue_free()
	if return_line != "":
		skill_box.add_child(_serif(return_line, 18, Color(0.92, 0.84, 0.66)))
	if card_changes != "":
		skill_box.add_child(_serif(card_changes, 16, Color(0.92, 0.78, 0.5)))
	skill_box.add_child(_serif("Возьми карту. Две — от того, как я умер.", 21, Color(0.92, 0.78, 0.5)))
	skill_box.move_child(_skill_cards, -1)


## Перевернуть следующую карту через мгновение (только интерфейс, мир стоит).
func _flip_next(turn: int) -> void:
	if _cards_shown >= Head.skill_deal.size():
		return
	get_tree().create_timer(0.45).timeout.connect(func() -> void:
		if turn != _deal_turn or not skill_panel.visible:
			return
		_cards_shown += 1
		_refresh_skills()
		_flip_next(turn))


## Срыв ещё считается (Development.breakdown_tick): затемнение без текста, моменты — потом.
func show_breakdown_wait() -> void:
	if overlay.visible and _moment_i < 0 and overlay_text.text == "…":
		return
	_moments = []
	_moment_i = -1
	overlay_text.text = "…"
	overlay.visible = true


func play_breakdown(moments: Array) -> void:
	_moments = moments
	_moment_i = -1
	overlay.visible = true
	_next_moment()


func _next_moment() -> void:
	_moment_i += 1
	if _moment_i >= _moments.size():
		_moment_i = -1
		overlay.visible = false
		return
	var m: Dictionary = _moments[_moment_i]
	overlay_text.text = "%s\n\n%s" % [DayTasks.moment_words(int(m["at"])), m["text"]]
	_moment_left = 4.0


# --- итог арки ------------------------------------------------------------

func _build_arc_end() -> void:
	arc_end_panel = ColorRect.new()
	arc_end_panel.color = Color(0.04, 0.035, 0.03, 0.97)
	arc_end_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc_end_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(arc_end_panel)
	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	arc_end_panel.add_child(center)
	_arc_end_box = VBoxContainer.new()
	_arc_end_box.custom_minimum_size = Vector2(760, 0)
	_arc_end_box.add_theme_constant_override("separation", 12)
	center.add_child(_arc_end_box)
	arc_end_panel.visible = false


## Надпись «В этот раз — дальше» (stress.json → further_mark).
static func further_mark() -> String:
	return str(ArcData.stress_data().get("further_mark", "В этот раз — дальше"))


## Наклонный вариант шрифта с засечками («рукой Ноя»).
func _italic_font() -> Font:
	var f: FontVariation = FontVariation.new()
	f.base_font = _dialogue_font
	f.variation_transform = Transform2D(Vector2(1.0, 0.0), Vector2(0.22, 1.0), Vector2.ZERO)
	return f


## Жирный вариант шрифта с засечками (тяжёлая смерть в списке).
func _bold_font() -> Font:
	var f: FontVariation = FontVariation.new()
	f.base_font = _dialogue_font
	f.variation_embolden = 0.9
	return f


## Знак на портрете Ноя: следующая смерть может довести до предела (раздел 16, «Последнее
## предупреждение»). Рамка цвета запёкшейся крови — не клякса: клякса только у порченой записи
## (ревью избыточности B8).
## Копилка словами-знаками (#120): готовые очки — «●» (больше пяти — числом), путь к следующему —
## четверть круга «○ ◔ ◑ ◕». Чисел понимания игрок не видит.
static func bank_marks(points: int, bank: int, threshold: int) -> String:
	var full: String = "●".repeat(mini(points, 5)) + ("+%d" % (points - 5) if points > 5 else "")
	var part: String = ["○", "◔", "◑", "◕"][clampi(bank * 4 / maxi(1, threshold), 0, 3)]
	return full + part


static func edge_mark(_n: int = 0) -> Panel:
	var p: Panel = Panel.new()
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = Color(0.5, 0.06, 0.05, 0.95)
	sb.set_border_width_all(4)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


func _serif(text: String, size: int, color: Color, width: float = 760.0) -> Label:
	var l: Label = Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.custom_minimum_size = Vector2(width, 0)
	l.add_theme_font_override("font", _dialogue_font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


## Итог: исход, текст, эпилог по условиям, исходы арки (найденные — названием, остальные — силуэтом).
func show_arc_end(record: Dictionary) -> void:
	for c: Node in _arc_end_box.get_children():
		c.queue_free()
	var ink: Color = Color(0.88, 0.82, 0.7)
	_arc_end_box.add_child(_serif(ArcData.arc_title(str(record["arc"])), 17, Color(0.6, 0.55, 0.45)))
	if bool(record.get("limit", false)):
		_arc_end_box.add_child(_serif("Ной больше не может.", 19, Color(0.7, 0.45, 0.4)))
	_arc_end_box.add_child(_serif(str(record["title"]), 34, Color(0.92, 0.78, 0.5)))
	if str(record["text"]) != "":
		_arc_end_box.add_child(_serif(str(record["text"]), 20, ink))
	for line: Variant in record["epilogue"]:
		_arc_end_box.add_child(_serif(str(line), 19, Color(0.78, 0.74, 0.66)))
	_arc_end_box.add_child(HSeparator.new())
	_arc_end_box.add_child(_serif("Чем это могло кончиться", 15, Color(0.55, 0.5, 0.42)))
	for o: Dictionary in Outcomes.board(str(record["outcome"])):
		var text: String = str(o["title"]) if bool(o["found"]) else "· · · · · ·"
		var color: Color = Color(0.92, 0.78, 0.5) if bool(o["current"]) else (ink if bool(o["found"]) else Color(0.4, 0.37, 0.32))
		_arc_end_box.add_child(_serif(text, 18, color))
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_arc_end_box.add_child(row)
	var go: Button = Button.new()
	go.text = "Дальше" if LoopManager.has_next_arc() else "Новое прохождение"
	go.pressed.connect(func() -> void: arc_choice.emit("next" if LoopManager.has_next_arc() else "new_game"))
	row.add_child(go)
	if LoopManager.can_restart_arc():
		var again: Button = Button.new()
		again.text = "Начать арку заново"
		again.pressed.connect(func() -> void: arc_choice.emit("restart_arc"))
		row.add_child(again)
	if LoopManager.can_forgive():
		var back: Button = Button.new()
		back.text = "Назад на неделю"
		back.pressed.connect(func() -> void: arc_choice.emit("forgive"))
		row.add_child(back)
	if debug:
		var rec: Button = Button.new()
		rec.text = "Сохранить путь (отладка)"
		rec.pressed.connect(func() -> void: arc_choice.emit("save_path"))
		row.add_child(rec)
	arc_end_panel.visible = true


## Момент возврата после смерти: экран заливает чернилом и оно тает (только интерфейс).
## Не клякса — клякса только у порченой записи (ревью избыточности B8). Это запасная подача:
## когда есть стоп-кадры, вместо неё — флешбек (DeathShow, раздел 5, «Подача смерти и возврата»).
func splash_death(_n: int = 0) -> Tween:
	var r: ColorRect = ColorRect.new()
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.color = Color(0.02, 0.02, 0.03, 0.0)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(r)
	var tw: Tween = create_tween()
	tw.tween_property(r, "color:a", 0.95, 0.25)
	tw.tween_interval(0.35)
	tw.tween_property(r, "color:a", 0.0, 0.8)
	tw.tween_callback(r.queue_free)
	return tw


func hide_arc_end() -> void:
	arc_end_panel.visible = false



## Трещина поверх портрета Ноя после срыва — как на расколотой гравюрной доске.
class CrackOverlay extends Control:
	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		var main: PackedVector2Array = [Vector2(w * 0.62, 0), Vector2(w * 0.55, h * 0.18), Vector2(w * 0.6, h * 0.33),
				Vector2(w * 0.47, h * 0.52), Vector2(w * 0.52, h * 0.7), Vector2(w * 0.4, h)]
		draw_polyline(main, Color(0.05, 0.04, 0.03), 3.0)
		draw_polyline(PackedVector2Array([Vector2(w * 0.6, h * 0.33), Vector2(w * 0.78, h * 0.42), Vector2(w, h * 0.4)]),
				Color(0.05, 0.04, 0.03), 2.0)
		draw_polyline(PackedVector2Array([Vector2(w * 0.47, h * 0.52), Vector2(w * 0.28, h * 0.6), Vector2(w * 0.12, h * 0.58)]),
				Color(0.05, 0.04, 0.03), 2.0)


## Карта навыка: арт и насечки ступеней в нижней полосе (трещина — отдельным слоем сверху).
class CardArt extends Control:
	var tex: Texture2D
	var rank: int = -1
	var max_rank: int = 3

	func _draw() -> void:
		var r: Rect2 = Rect2(Vector2.ZERO, size)
		if tex != null:
			draw_texture_rect(tex, r, false)
		else:
			draw_rect(r, Color(0.3, 0.27, 0.22))
		if rank >= 0:
			# Полоса внизу карты — примерно 84–96 % высоты.
			var band_y: float = size.y * 0.865
			var band_h: float = size.y * 0.075
			var notch_w: float = size.x * 0.06
			var gap: float = size.x * 0.06
			var total: float = max_rank * notch_w + (max_rank - 1) * gap
			var x0: float = (size.x - total) / 2.0
			for i: int in range(max_rank):
				var nr: Rect2 = Rect2(x0 + i * (notch_w + gap), band_y, notch_w, band_h)
				if i < rank:
					draw_rect(nr, Color(0.1, 0.07, 0.05))
				else:
					draw_rect(nr, Color(0.1, 0.07, 0.05, 0.85), false, 1.5)
