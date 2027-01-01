class_name Hud
extends CanvasLayer
## Интерфейс поверх лагеря: кнопки на месте, вещи, журнал, разговор, бой и мини-игра,
## выбор навыка, срыв, конец игры. Только читает WorldState/Head и шлёт команды в World.

signal command(cmd: String)
signal rehearse_throw(uid: String, part: String)
## Нажатие подтверждено, в том числе когда открылся выбор из тайника или доза.
signal action_pressed(id: String)
## Выбор на экране итога арки: "next" — следующая арка, "new_game" — новое прохождение,
## "save_path" — (отладка) записать эту жизнь как путь к исходу.
signal arc_choice(choice: String)
## Короткое сообщение игроку (камп показывает его всплывающей строкой).
signal notice(text: String)
## Шаги отменены (#648): мир уже прежний, шага мира не было.
signal undone
## Служебная строка программы (#337): клавиши и настройки — в угол, не в строку Ноя.
signal service(text: String)
## «Бросить камень» — включить прицел (#357).
signal stone_aim
## «Повторить путь»: игрок выбрал жизнь в списке смертей (номер записи с текущей точки).
signal replay_life(rec: int)
## «Повтор боя по ходам»: та же жизнь, сразу к бою (до него — перемотка без отрисовки).
signal replay_fight(rec: int)

const Print = preload("res://scenes/engraving.gd")
const FONT: int = 16
## Режим отладки (F3): подписи, журнал событий, счётчики. Игрок видит его выключенным.
static var debug: bool = false

## До пяти действий на месте. Для необратимых действий клавишу или кнопку нужно держать.
var _hold: ActionKeys = ActionKeys.new()
## Удержание кнопки «Сорваться»: не действие мира, в запись жизни не идёт.
const BREAK_HOLD: String = "break_down"
var buttons_box: HBoxContainer
## Предсказание Ноя над кнопкой ряда — сразу по наведению (#337).
var hover_line: HoverLine
## Знак действия по открытой зацепке — тот же, что у раздела «Зацепки» в журнале (#337; ревью UX 17.12,
## N13). «✦» остаётся только за «на человека действует известное слово».
const LEAD_MARK: String = "?"
## Вкладка журнала с настройками (#337; раньше «Управление» — так теперь зовётся раздел клавиш в ней).
const SETTINGS_TAB: String = "Настройки"
var inventory: InventoryLine
var journal: PanelContainer
var pause_page: PausePage
var journal_text: RichTextLabel
var journal_facts: VBoxContainer
## Окно разговора (DialogueView); ссылки на его части — для лагеря и тестов.
var dialogue: DialogueView
var dialogue_text: RichTextLabel
var dialogue_options: VBoxContainer
var dialogue_portrait: TextureRect
var dialogue_portrait_stub: Label
var dialogue_name: Label
var _dialogue_font: Font = Lettering.TEXT
var combat_bar: Label
var turn_strip: CombatHud.TurnStrip
var minigame: MinigameBand
var skill_panel: PanelContainer
## Срыв (#118): выбор глубины и кнопка добровольного срыва сразу после возврата.
var breakdown_panel: BreakdownChoice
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
var _journal_memory: MemoryPage
var _sketch := preload("res://scenes/afterlife/book.gd").new()
var noah_page: NoahPage
## Страница «Люди» (#124): кого Ной встречал, грани их черт.
var people_page: PeoplePage
var death_album: DeathAlbum
## Экран итога арки.
var arc_end_panel: ArcEndPanel

const PersonMenu = preload("res://scenes/exploration/person_menu.gd")
var person_menu: bool = false
var _buttons: Array[Dictionary] = []
var cover_on_eye: String = ""
var _focus_button: String = ""
var _focus_target: String = ""
## Идёт показ хода остальных (камера и ввод ждут).
var playing: bool = false:
	set(value):
		if playing != value:
			playing = value
			if is_node_ready():
				_refresh_combat()
## Что Ной бросает в бою — выбор в полоске (интерфейс, не мир): knife или код вещи.
var throw_item: String = "knife"
var melee_only := false
## Переключатель «точный бросок» (ревью избыточности B9): объявляется до броска, после броска
## снимается. Клавиша — Settings.precise_key (по умолчанию E), кнопка — над нижней полоской.
var precise: bool = false
var _precise_btn: Button
var _dressed: bool = false
## Буква на кнопке точного броска: клавишу меняют в настройках (#573).
var _precise_cap: Label
## Бой (#222, ревью UX 17.12): «Конец хода · Пробел» — ярче, когда ход потрачен; бросаемая вещь — кнопкой (Q).
var end_turn_btn: Button
## Ход вот-вот кончится сам (#511): полоска под кнопкой тает.
var _end_left: ColorRect
var throw_btn: Button
## Отмена шага (#648): гаснет, когда отменить нельзя; почему — подсказкой.
var undo_btn: Button
## Прогноз толчка (#642).
var push: PushPreview
## Удар по Ною ждёт ответа (#641): клетки, куда уйти.
var dodge: DodgePrompt
## Крался ли Ной до того, как нажали Ctrl: в Ctrl+Z эта клавиша — не «красться».
var _sneak_was: bool = false
var _print_trace := Control.new()
var _trace_fade: Tween


func _sketch_notice() -> void:
	if wants_pause() or World.skipping or Replay.active or DeathMark.pending():
		return
	if _trace_fade!=null and _trace_fade.is_valid():
		_trace_fade.kill()
	_print_trace.modulate = Color(Print.IVORY,0.)
	_trace_fade = create_tween()
	_trace_fade.tween_property(_print_trace,"modulate:a",.84,.18)
	_trace_fade.tween_interval(float(InkRecord.cfg.sketch.trace_seconds)*.55)
	_trace_fade.tween_property(_print_trace,"modulate:a",0.,.68)


func _ready() -> void:
	# Общий родитель сохраняет видимость каждого элемента для текущего режима.
	var field: Control = Control.new()
	field.set_anchors_preset(Control.PRESET_FULL_RECT)
	field.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(field)
	var thumb := CardArt.blot_texture("thumbprint",1)
	_print_trace.draw.connect(func() -> void:
		if thumb==null:
			return
		# Тёплый потёртый край отделяет уголь от тёмной земли.
		for i: int in 9:
			_print_trace.draw_circle(Vector2(28,27),27.-i*1.35,Color(Print.IVORY,.13),true,-1.,true)
		_print_trace.draw_texture_rect(thumb,Rect2(0,0,54,54),false))
	_print_trace.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_print_trace.modulate.a = 0.
	field.add_child(_print_trace)
	_print_trace.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_print_trace.offset_left = -72.
	_print_trace.offset_right = -18.
	_print_trace.offset_top = -105.
	_print_trace.offset_bottom = -51.
	Head.sketch_added.connect(_sketch_notice)
	dodge = DodgePrompt.new()
	dodge.command.connect(func(cmd: String) -> void: command.emit(cmd))
	field.add_child(dodge)
	push = PushPreview.new()
	field.add_child(push)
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
	hover_line = HoverLine.new(HoverLine.RIGHT)  # сбоку: над рядом — строки сообщений
	field.add_child(hover_line)

	inventory = InventoryLine.new()
	field.add_child(inventory)
	_precise_btn = Button.new()
	_precise_btn.toggle_mode = true
	_precise_btn.anchor_left = 0.5
	_precise_btn.anchor_right = 0.5
	_precise_btn.anchor_top = 1.0
	_precise_btn.anchor_bottom = 1.0
	_precise_btn.offset_left = -96
	_precise_btn.offset_right = 96
	_precise_btn.offset_top = -86
	_precise_btn.offset_bottom = -54
	_precise_btn.focus_mode = Control.FOCUS_NONE
	_precise_btn.visible = false
	_precise_btn.pressed.connect(toggle_precise)
	field.add_child(_precise_btn)
	end_turn_btn = _combat_button(104, 290)
	end_turn_btn.text = "Конец хода · Пробел"
	end_turn_btn.pressed.connect(func() -> void:
		if Combat.is_noah_turn() and not playing and not is_modal():
			command.emit("cend"))
	field.add_child(end_turn_btn)
	_end_left = ColorRect.new()
	_end_left.color = PrologueView.GOLD
	_end_left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_end_left.anchor_top = 1.0
	_end_left.anchor_bottom = 1.0
	_end_left.offset_top = -4
	_end_left.hide()
	end_turn_btn.add_child(_end_left)
	throw_btn = _combat_button(-290, -104)
	throw_btn.add_theme_constant_override("icon_max_width", UiArt.px("items"))
	throw_btn.toggle_mode = true
	throw_btn.pressed.connect(toggle_melee)
	field.add_child(throw_btn)
	undo_btn = _combat_button(300, 354)
	undo_btn.pressed.connect(undo_steps)
	field.add_child(undo_btn)
	for action: Button in [throw_btn, _precise_btn, end_turn_btn, undo_btn]:
		Print.button(action, false, 16, 4)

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
	journal = _panel(Vector2(0.12, 0.06), Vector2(0.88, 0.94))
	journal.mouse_force_pass_scroll_events = false
	journal.grow_horizontal = Control.GROW_DIRECTION_BOTH
	journal.visibility_changed.connect(func() -> void:
		shade.visible = journal.visible
		field.visible = not journal.visible
		if journal.visible:  # поверх разговора и карт: они созданы позже журнала (#545)
			shade.move_to_front()
			journal.move_to_front())
	journal.add_theme_stylebox_override("panel", Print.plate("cover", 23))
	journal.draw.connect(Print.binding.bind(journal))
	journal.theme = Theme.new()
	journal.theme.default_font = _dialogue_font
	journal.theme.set_font("normal_font", "RichTextLabel", _dialogue_font)
	journal.theme.set_font("bold_font", "RichTextLabel", Lettering.BOLD)
	journal.theme.set_font("italics_font", "RichTextLabel", Lettering.ITALIC)
	journal.visible = false
	var pages: VBoxContainer = VBoxContainer.new()
	pages.add_theme_constant_override("separation", 14)
	journal.add_child(pages)
	var tabs: HBoxContainer = HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", 5)
	pages.add_child(tabs)
	for page: String in ["Память", "Ной", "Люди", "Смерти", "Наброски", SETTINGS_TAB]:
		var tb: Button = Button.new()
		tb.text = page
		tb.custom_minimum_size = Vector2(108, 36)
		Print.button(tb, false, 17, 5)
		tb.add_theme_stylebox_override("pressed", Print.plate("page"))
		tb.add_theme_stylebox_override("hover_pressed", Print.plate("page"))
		tb.add_theme_color_override("font_hover_pressed_color", MemoryPage.OCHRE)
		# Значок рядом с подписью (#109; ui_icons.json → tabs), подпись остаётся.
		var glyph: String = UiArt.glyph_for("tabs", page)
		if glyph != "" and UiArt.glyph_texture(glyph) != null:
			tb.custom_minimum_size.x = 122  # значок и слово целиком
			tb.icon = UiArt.light_glyph(glyph)
			tb.add_theme_constant_override("icon_max_width", UiArt.px("tabs"))
			tb.add_theme_color_override("icon_normal_color", MemoryPage.PAPER)
			tb.add_theme_color_override("icon_hover_color", MemoryPage.PAPER)
			tb.add_theme_color_override("icon_pressed_color", MemoryPage.INK)
			tb.add_theme_color_override("icon_hover_pressed_color", MemoryPage.OCHRE)
		tb.toggle_mode = true
		tb.button_group = _journal_tabs
		tb.add_theme_color_override("font_pressed_color", MemoryPage.INK)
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
	noah_page = NoahPage.new(_dialogue_font)
	noah_page.replay.connect(func(rec: int, fight: bool) -> void:
		journal.visible = false
		if fight:
			replay_fight.emit(rec)
		else:
			replay_life.emit(rec))
	pages.add_child(noah_page)
	people_page = PeoplePage.new(_dialogue_font)
	people_page.visible = false
	pages.add_child(people_page)
	death_album = DeathAlbum.new(_dialogue_font)  # альбом смертей (#121)
	death_album.visible = false
	pages.add_child(death_album)
	# Обе страницы прокручиваются целиком, вкладки и подсказка остаются на месте.
	_journal_memory = MemoryPage.new()
	pages.add_child(_journal_memory)
	pages.add_child(_sketch)
	_sketch.hide()
	journal_text = _journal_memory.notes
	journal_facts = _journal_memory.facts
	journal_text.meta_clicked.connect(func(meta: Variant) -> void:
		if str(meta) == "old_leads":
			_journal_memory.show_old_leads = not _journal_memory.show_old_leads
			_refresh_journal()
		else:
			_open_person(str(meta)))
	_journal_memory.person_opened.connect(_open_person)
	var hint: Label = _label(14)
	hint.add_theme_font_override("font", Print.FONT)
	hint.text = "J или Esc — закрыть."
	hint.add_theme_color_override("font_color", Color("c5b69e"))
	pages.add_child(hint)

	_build_dialogue()
	_build_arc_end()

	minigame = MinigameBand.new()  # бросок и доза — отдельный узел (#198)
	minigame.command.connect(func(cmd: String) -> void: command.emit(cmd))
	minigame.notice.connect(func(text: String) -> void: service.emit(text))
	add_child(minigame)
	minigame.visibility_changed.connect(func() -> void:
		if minigame.visible:
			for button: Button in [throw_btn, _precise_btn, end_turn_btn, undo_btn]:
				button.hide()
		elif is_inside_tree():
			_refresh_inventory())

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
	_skill_cards.setup(_dialogue_font, CardArt.make)
	_skill_cards.picked.connect(take_card)
	skill_box.add_child(_skill_cards)
	# Карту можно не брать (#120): очко остаётся в копилке до следующей раздачи.
	var skip: Button = Button.new()
	skip.text = "Не брать — оставить на потом"
	skip.focus_mode = Control.FOCUS_NONE
	skip.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	skip.pressed.connect(skip_cards)
	skill_outer.add_child(skip)
	skill_panel.visible = false
	breakdown_panel = BreakdownChoice.new(_dialogue_font)
	add_child(breakdown_panel)
	break_button = Button.new()
	break_button.text = "Сорваться"
	break_button.focus_mode = Control.FOCUS_NONE
	## Цена словами Ноя, без чисел (#219): куда проснётся, что забудет, что станет тяжелее.
	break_button.tooltip_text = "Хватит. Проснусь раньше, а что было после — забуду. Кроме того, что узнал в трёх жизнях. Руки и шрамы останутся. Только тяжелее станет."
	# Над портретом Ноя: посередине внизу стоят действия и строки о возврате (#604).
	break_button.anchor_top = 1.0
	break_button.anchor_bottom = 1.0
	break_button.offset_left = 12
	break_button.offset_right = 152
	break_button.offset_top = -206
	break_button.offset_bottom = -154
	# Необратимое — удержанием (#481): один случайный щелчок после череды смертей не открывает срыв.
	_bind_hold(break_button, {"id": BREAK_HOLD})
	break_button.visible = false
	add_child(break_button)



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
	return journal.visible or minigame.visible or skill_panel.visible \
			or arc_end_panel.visible or Development.breakdown_running() or breakdown_panel.visible


## Где сейчас игрок — для лога сессии (SessionLog.screen).
func screen_name() -> String:
	if arc_end_panel.visible:
		return "arc_end"
	if breakdown_panel.visible:
		return "breakdown"  # выбор глубины срыва (#373)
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
	_refresh_skills()
	_refresh_breakdown()
	if journal.visible and _journal_memory.visible:
		_refresh_journal()


var _buttons_key: String = ""


func _buttons_key_now() -> String:
	return _fight_key() + "%d,%d|%s|%s|%s|%s|%s|%s|%s|%d|%d|%d|%d|%d" % [WorldState.noah_x, WorldState.noah_y,
			WorldState.busy_action, str(WorldState.items), WorldState.sneak, Dialogues.is_open(),
			Catches.offer_open(), WorldState.combat.is_empty(), Combat.is_noah_turn(),
			WorldState.step / Clock.STEPS_PER_MINUTE, int(WorldState.hidden), Head.total_lives, Head.facts.size(),
			WorldState.path.size()]


## В бою время стоит, а кнопки зависят от сил, действия и хватки.
func _fight_key() -> String:
	var c: Dictionary = WorldState.combat
	return "" if c.is_empty() else str([c["phase"], c["acted"], c["moves"], CombatForce.left(c), c["held"], playing, WorldState.hidden,
			Combat.unit_ids(c).filter(CombatPush.can_push)])


## Кнопки боя (#640): схватили — ответ, в свой ход — вырваться, отдышаться, затаиться.
func _fight_buttons() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if playing or Replay.active:
		return out
	var c: Dictionary = WorldState.combat
	if Combat.is_grab():
		out.append({"id": "cgrab:free", "label": "Вырваться · силы −%d" % CombatForce.free_cost()})
		out.append({"id": "cgrab:hold", "label": "Не вырываться: пусть держит"})
	elif CombatDodge.is_asking():
		var dies: bool = CombatDodge.kills(c, CombatDodge.striker())
		out.append({"id": "cdodge:no", "label": "Принять удар: %s" % ("смерть" if dies else "сил не тратить")})
	elif Combat.is_noah_turn():
		if CombatForce.can_rest():
			out.append({"id": "crest", "label": "Отдышаться · действие, силы +%d" % CombatForce.rest_gain(c)})
		elif CombatForce.coughs():
			out.append({"id": "crest", "label": "Не отдышаться: в дыму кашель", "off": true})
		for uid: String in Combat.unit_ids(c):
			if CombatPush.can_push(uid) and Combat.noah_sees(uid):
				out.append({"id": "cpush:" + uid, "label": "Толкнуть: %s · ПКМ по врагу рядом" % Combat.unit_name(c, uid)})
		if Combat.can_free():
			out.append({"id": "cfree", "label": "Вырваться · силы −%d" % CombatForce.free_cost()})
		elif Combat.can_hide():
			out.append({"id": "chide", "label": "Затаиться", "hidden": WorldState.hidden})
	return out


## Кнопка боя под курсором — нижняя полоса показывает её цену до щелчка.
func hovered_action() -> String:
	var control: Control = get_viewport().gui_get_hovered_control()
	if control == null or control.get_parent() != buttons_box or control.is_queued_for_deletion():
		return ""
	return str(_buttons[control.get_index()]["id"])


func action_button(id: String) -> Control:
	for i: int in _buttons.size():
		if _buttons[i]["id"] == id:
			return buttons_box.get_child(i) as Control
	return null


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
				entry["label"] = LEAD_MARK + " " + str(a["label"])
			entry["thought"] = Actions.thought(str(a["id"]))
			entry["hint"] = Actions.hint(str(a["id"])) if not str(a["id"]).begins_with("b:") else ""
			if a["id"] == "b:stone":
				entry["hint"] = ""  # куда долетит — видно в прицеле (#357)
			list.append(entry)
	else:
		list = _fight_buttons()
	# До пяти кнопок без листания. В журнал идёт общее число доступных действий,
	# даже когда управление укрытием удаётся вынести на глаз у портрета.
	cover_on_eye = ""
	if list.size() > Actions.MAX_BUTTONS:
		SessionLog.buttons_over(list.size())
		for i: int in list.size():
			if list[i]["id"] in ["b:hide", "b:unhide"]:
				cover_on_eye = list[i]["id"]
				list.remove_at(i)
				break
		list = list.slice(0, Actions.MAX_BUTTONS)
	ActionKeys.assign(list)
	var same: bool = list.size() == _buttons.size()
	if same:
		for i: int in range(list.size()):
			if list[i]["id"] != _buttons[i]["id"] or list[i]["label"] != _buttons[i]["label"] \
					or list[i]["hold"] != _buttons[i]["hold"] or list[i]["key"] != _buttons[i]["key"] \
					or str(list[i].get("thought", "")) != str(_buttons[i].get("thought", "")) \
					or str(list[i].get("hint", "")) != str(_buttons[i].get("hint", "")) \
					or list[i].get("hidden", false) != _buttons[i].get("hidden", false):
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
		# Мысль Ноя о результате (раздел 11) — строкой сразу по наведению (#337); цена уже на кнопке.
		hover_line.bind(b, str(list[i].get("hint", "")))
		b.add_theme_font_size_override("font_size", FONT)
		var id: String = str(list[i]["id"])
		b.disabled = bool(list[i].get("off", false))
		preload("res://scenes/interactions/glyphs.gd").decorate(b, id)
		if list[i]["hold"]:
			_bind_hold(b, list[i])
		else:
			b.pressed.connect(func() -> void: press_button_id(id))
		if _dressed and _action_sign(id) != "":
			_dress_action(b, id, str(list[i]["label"]))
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
		if entry.get("off", false):
			return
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
	# Сорваться можно и пока Ной застыл после возврата: это выбор головы, а не действие в мире.
	if _hold.id == BREAK_HOLD:
		if _hold.advance(now) == BREAK_HOLD:
			Development.break_voluntarily()
			refresh()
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
	if id == "b:stone":
		stone_aim.emit()  # бросок — прицелом (#357), команда уйдёт после щелчка по клетке
		return
	if id == Actions.CACHE_BUTTON:
		open_cache()
		return
	if _action_sign(id) != "":
		command.emit(id)
		return
	if not id.begins_with("talk:") and Actions.dose_of(id) != "":
		minigame.start_pour(id)
		return
	command.emit(id if id.begins_with("talk:") else "action:" + id)


## Кнопки боя — квадратами со знаком и клавишей (#548): слова уходят в подсказку, место даёт FightPanel.
func dress_combat_buttons(side: float) -> void:
	_dressed = true
	for pair: Array in [[throw_btn, "Q"], [_precise_btn, OS.get_keycode_string(Settings.precise_keycode())], [end_turn_btn, "Space"],
			[undo_btn, "Ctrl+Z"]]:
		var b: Button = pair[0]
		b.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		UiSigns.square(b, null, side)
		b.size = Vector2.ONE * side
		var cap: Label = UiSigns.key_cap(b, pair[1])
		if b == _precise_btn:
			_precise_cap = cap
	throw_btn.icon = CardArt.combat_icon("knife_close", UiArt.item_texture("knife"))
	for state: String in ["pressed", "hover_pressed"]:
		throw_btn.add_theme_color_override("icon_%s_color" % state, UiSigns.JADE)
	_precise_btn.icon = CardArt.combat_icon("throwing", UiSigns.tex("aim"))
	_precise_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_precise_btn.add_theme_color_override("icon_pressed_color", UiSigns.JADE)
	_precise_btn.add_theme_color_override("icon_hover_pressed_color", UiSigns.JADE)
	throw_btn.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	end_turn_btn.icon = UiSigns.tex("end")
	undo_btn.icon = FightPanel.undo_sign()
	end_turn_btn.add_theme_color_override("icon_normal_color", UiSigns.GOLD)
	_refresh_inventory()


## at — левый верхний угол на экране размером screen; якорь — низ слева, чтобы не ехало при смене окна.
func place_combat_button(b: Button, at: Vector2, screen: Vector2) -> void:
	b.offset_left = at.x
	b.offset_right = at.x + b.custom_minimum_size.x
	b.offset_top = at.y - screen.y
	b.offset_bottom = b.offset_top + b.custom_minimum_size.y


func precise_btn() -> Button:
	return _precise_btn


## Дела боя кнопками — такими же знаками, слово и цена — подсказкой: команда -> знак.
const ACTION_SIGNS: Dictionary[String, String] = {"chide": "hide", "cfree": "free", "crest": "breath", "cgrab:free": "free", "cgrab:hold": "grab", "cdodge:no": "drop"}


static func _action_sign(id: String) -> String:
	return "push" if id.begins_with("cpush:") else str(ACTION_SIGNS.get(id, ""))


## Кого толкнёт щелчок: кнопка под курсором или враг рядом под ним.
func pushed(view: WorldView) -> String:
	if not Combat.is_noah_turn() or playing:
		return ""
	var id: String = hovered_action()
	if id.begins_with("cpush:"):
		return id.trim_prefix("cpush:")
	return view.sector_uid if get_viewport().gui_get_hovered_control() == null else ""


func _dress_action(b: Button, id: String, label: String) -> void:
	var digit: String = b.text.get_slice(" ", 0) if b.text.left(1).is_valid_int() else ""
	b.tooltip_text = label
	var icon := UiSigns.tex("death" if id == "cdodge:no" and CombatDodge.kills(WorldState.combat, CombatDodge.striker()) else _action_sign(id))
	if id == "chide":
		icon = CardArt.combat_icon("stealth", icon)
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	UiSigns.square(b, icon, 54.0)
	if id == "chide":
		if WorldState.hidden:
			UiSigns.press(b, true)
			for state: String in ["hover", "pressed", "hover_pressed", "focus"]:
				b.add_theme_color_override("icon_%s_color" % state, UiSigns.JADE)
	else:
		b.add_theme_color_override("icon_normal_color", UiSigns.BLOOD if id in ["cgrab:hold", "cdodge:no"] else UiSigns.JADE)
	if digit != "":
		UiSigns.key_cap(b, digit)


func _combat_button(left: float, right: float) -> Button:
	var b: Button = Button.new()
	b.anchor_left = 0.5
	b.anchor_right = 0.5
	b.anchor_top = 1.0
	b.anchor_bottom = 1.0
	b.offset_left = left
	b.offset_right = right
	b.offset_top = -86
	b.offset_bottom = -54
	b.focus_mode = Control.FOCUS_NONE
	b.visible = false
	return b


func _can_undo() -> bool:
	return not is_modal() and not Replay.active and World.queue.is_empty() and CombatUndo.can_undo()


## Вернуть Ноя туда, откуда он пошёл (#648). Не команда: в запись жизни не попадает.
func undo_steps() -> void:
	if not _can_undo() or not CombatUndo.undo():
		return
	_sneak_was = WorldState.sneak
	undone.emit()
	World.ticked.emit()  # экран перечитывает мир


## Ctrl+Z. Сама Ctrl в игре — «красться», её команда уже ушла: отмена вернёт и её, а отменять нечего — вернём здесь.
func _unhandled_key_input(event: InputEvent) -> void:
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.keycode == KEY_CTRL:
		_sneak_was = WorldState.sneak
	elif key.keycode == KEY_Z and key.ctrl_pressed and is_processing() and Combat.is_noah_turn() and not is_modal():
		get_viewport().set_input_as_handled()
		if _can_undo():
			undo_steps()
		elif WorldState.sneak != _sneak_was:
			command.emit("sneak:on" if _sneak_was else "sneak:off")


## Сколько осталось до конца хода: 1 — весь отсчёт, 0 — отсчёта нет.
func show_turn_ending(left: float) -> void:
	_end_left.visible = left > 0.0
	_end_left.anchor_right = clampf(left, 0.0, 1.0)


## Надпись кнопки броска: что бросать и как переключить.
static func throw_words(item: String, is_precise: bool, multiple: bool = false) -> String:
	var title: String = "Нож" if item == "knife" else ArcData.item_name(item)
	return title + (" · предметы внизу" if multiple else "") + (" •" if is_precise and item == "knife" else "")


func _refresh_inventory() -> void:
	var own := can_select_attack()
	var stay: bool = _dressed and not WorldState.combat.is_empty()
	var knives := int(WorldState.items["knives"]) > 0
	if not own or not Combat.throwables().has(throw_item):
		throw_item = Combat.KNIFE_ITEM
		melee_only = false
		precise = false
	throw_btn.visible = own or stay
	throw_btn.disabled = not own or not knives or not Combat.action_ready(WorldState.combat)
	throw_btn.set_pressed_no_signal(melee_only)
	throw_btn.text = "" if _dressed else "Ближний бой [Q]"
	throw_btn.tooltip_text = "Ближний бой · Q\nПодойти и ударить ножом. Повторно — выбор по расстоянию."
	if _dressed:
		end_turn_btn.tooltip_text = "Конец хода · Пробел"
	end_turn_btn.visible = own and not Combat.is_grab() or stay
	end_turn_btn.disabled = _dressed and (not own or Combat.is_grab())
	end_turn_btn.modulate = PrologueView.GOLD if own and Combat.noah_turn_spent() else Color.WHITE
	# Пока Ной идёт, отменить уже можно: промах видно сразу.
	undo_btn.visible = stay and not minigame.visible
	undo_btn.disabled = not _can_undo()
	undo_btn.tooltip_text = "\n".join(PackedStringArray(["Отменить шаг · Ctrl+Z", str(CombatUndo.REASONS.get(CombatUndo.reason(), ""))])).strip_edges()
	# Переключатель точного броска — только для ножа и только в ход Ноя.
	var show_precise: bool = own and knives and Combat.holder() == "" and (Combat.action_ready(WorldState.combat) or bool(WorldState.combat["second_knife"]))
	if not show_precise and precise:
		precise = false
	_precise_btn.visible = show_precise or stay
	_precise_btn.disabled = _dressed and not show_precise
	_precise_btn.set_pressed_no_signal(precise)
	if _precise_cap != null:
		_precise_cap.text = OS.get_keycode_string(Settings.precise_keycode())
	_precise_btn.text = "" if _dressed else ("✓ " if precise else "") + "Точный бросок [%s]" % OS.get_keycode_string(Settings.precise_keycode())
	_precise_btn.tooltip_text = ("Точный бросок\n" if _dressed else "") + "Готового врага не ранит, а открывает. Мимо — нож зря."
	var wounds: String = LifeWords.wounds_text(WorldState.noah_wounds)
	if not WorldState.combat.is_empty():
		wounds += " из " + LifeWords.wounds_text(Combat.NOAH_WOUNDS_MAX)
	inventory.refresh(wounds, "" if _dressed or not own else throw_words(throw_item, precise))


# --- журнал ---------------------------------------------------------------

func toggle_journal() -> void:
	if journal.visible:
		journal.visible = false
	else:
		show_journal_page("Память")


## Имя в «Памяти» — ссылка на карточку «Людей» (#337): «who:<код>».
func _open_person(meta: String) -> void:
	if not meta.begins_with(MemoryPage.PERSON_LINK):
		return
	show_journal_page("Люди")
	people_page.reveal(meta.trim_prefix(MemoryPage.PERSON_LINK))


## Настройки пользуются паузой журнала. Обязательные решения не закрываем за игрока.
func show_journal_page(page: String) -> void:
	if page != SETTINGS_TAB:
		SessionLog.journal(page)
	if not journal.visible:
		_journal_memory.show_old_leads = false
		_journal_memory.scroll_vertical = 0
		noah_page.scroll_vertical = 0
	for tab: BaseButton in _journal_tabs.get_buttons():
		if (tab as Button).text == page:
			tab.button_pressed = true
	_journal_memory.visible = page == "Память"
	_sketch.visible = page == "Наброски"
	noah_page.visible = page == "Ной"
	people_page.visible = page == "Люди"
	death_album.visible = page == "Смерти"
	pause_page.visible = page == SETTINGS_TAB
	journal.visible = true
	if not _journal_memory.visible:
		_size_journal(false)
	if pause_page.visible:
		pause_page.refresh()
	elif noah_page.visible:
		noah_page.refresh()
	elif people_page.visible:
		people_page.refresh()
	elif _sketch.visible:
		_sketch.refresh()
	elif death_album.visible:
		death_album.refresh()
	else:
		_refresh_journal()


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


func _size_journal(compact: bool) -> void:
	var inset: float = 0.23 if compact else 0.12
	if not compact and _journal_memory.visible:
		inset = 0.075
	journal.anchor_left = inset
	journal.anchor_right = 1.0 - inset
	journal.anchor_top = 0.23 if compact else 0.06
	journal.anchor_bottom = 1.0 - journal.anchor_top


func _refresh_journal() -> void:
	_size_journal(_journal_memory.refresh())


# --- разговор -------------------------------------------------------------

## Окно разговора как в Disco Elysium — отдельный узел (#198).
func _build_dialogue() -> void:
	dialogue = DialogueView.new(_dialogue_font)
	dialogue.command.connect(func(cmd: String) -> void: command.emit(cmd))
	add_child(dialogue)
	dialogue_text = dialogue.text
	dialogue_options = dialogue.options
	dialogue_portrait = dialogue.portrait
	dialogue_portrait_stub = dialogue.portrait_stub
	dialogue_name = dialogue.speaker_name


func _refresh_dialogue() -> void:
	dialogue.refresh()
	if Catches.offer_open():
		inventory.visible = false


## Пробел в «Откуда знаешь?» — тот же ответ, что в прошлый раз.
func say_repeat() -> void:
	dialogue.say_repeat()


func say_option(index: int) -> void:
	dialogue.say_option(index)


# --- бой ------------------------------------------------------------------

func _refresh_combat() -> void:
	turn_strip.refresh(playing)
	if Combat.is_grab() and not playing:
		turn_strip.status.text = "Ноя хватают"  # полосы больше нет (#640); сама строка — в combat_hud.gd, он занят (#630)


## Наведение и клик используют одну и ту же проверку в текущем состоянии мира.
static func attack_plan(uid: String, part: String, item: String, exact: bool, melee: bool = false) -> Dictionary:
	var c: Dictionary = WorldState.combat
	if not Combat.is_noah_turn() or not c["units"].has(uid):
		return {"action": "", "text": "Сейчас нельзя атаковать"}
	var target: Vector2i = Combat.pos(c, uid)
	if item == Combat.KNIFE_ITEM and not exact and part == "body" and Combat.can_stab(uid):
		var side: String = CombatStrikes.side_of(target, Combat.unit_dir(c, uid), CombatGrid.noah(c))
		var direction: String = {"front": "спереди", "side": "сбоку", "back": "сзади"}[side]
		var wounds: int = CombatStrikes.noah_blow(c, uid)
		var result: String = ["не пробьёт", "рана", "две раны", "три раны"][clampi(wounds, 0, 3)]
		var victim: Dictionary = c["units"][uid]
		if wounds > 0 and int(victim["wounds"]) + wounds >= int(victim["wounds_max"]):
			result = "смертельно"
		return {"action": "stab", "text": "Удар %s · %s" % [direction, result]}
	if melee and Combat.can_target_throw(uid, item):
		return {"action": "", "text": "Нужно подойти ближе"}
	if Combat.can_target_throw(uid, item):
		# По открытому точный бросок ни к чему: летит обычный.
		var mode: String = "precise" if exact and item == "knife" and CombatOpen.why(c, uid, Combat.NOAH) == "" else part
		if item == "knife" and NoahFigure.rehearse_throws:
			return {"action": "throw", "part": mode, "text": "Репетиция · без урона и расхода ножа", "zone": -1.0}
		var title: String = "Бросить · " + ArcData.item_name(item) if item != "knife" else "Бросок ножа"
		var zone: float = -1.0
		if item == "knife":
			zone = Combat.throw_zone(uid, mode)
			if zone == 0.0:
				var last: bool = CombatStrikes._armor_vs(c, uid, Combat.NOAH) == "none"
				return {"action": "", "text": "Готового добивают вблизи" if last else "Нож не возьмёт"}
			if mode == "precise":
				title = "Точный бросок"
			if Combat.sure_hit() or zone < 0:
				title += " · наверняка"
				zone = -1.0
			else:
				title += " · останови метку"
		return {"action": "throw", "part": mode, "text": title, "zone": zone}
	var reason: String = "Цель вне поля зрения"
	if not CombatStrikes.enemy_of_noah(uid):
		reason = "Союзник"
	elif Combat.holder() != "":
		reason = "Ноя держат"
	elif not Combat.action_ready(c) and not (item == "knife" and bool(c["second_knife"])):
		reason = "Действие потрачено"
	elif item == "knife" and not bool(c["second_knife"]) and not CombatStrikes.may_strike(c, uid):
		reason = "Второй удар — только по открытому"
	elif not Combat.throwables().has(item):
		reason = "Нет предмета для броска"
	elif Rules.dist(CombatGrid.noah(c), target) > CombatGrid.cells(CombatStrikes.THROW_RANGE, c):
		reason = "Слишком далеко"
	elif not CombatGrid.clear(c, CombatGrid.noah(c), target) or Combat.smoke_between(c, CombatGrid.noah(c), target):
		reason = "Путь перекрыт"
	return {"action": "", "text": reason}


## Бросок: вещь и обычный нож — сразу, итог по таблице; точный (precise) — полоса, из укрытия — наверняка.
func throw_at(uid: String, part: String) -> void:
	var item: String = throw_item
	if item != "knife":
		precise = false
		command.emit("cthrow:%s,body,auto,%s" % [uid, item])
		return
	if NoahFigure.rehearse_throws:
		rehearse_throw.emit(uid, part)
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
	minigame.target = uid
	minigame.part = part
	LoopManager.open_strip("cthrow:%s,%s,miss" % [uid, part])
	minigame.show_band(zone)


## Переключить точный бросок (клавиша Settings.precise_key).
func can_select_attack() -> bool:
	return Combat.is_noah_turn() and not playing and not is_modal() and not minigame.visible


func toggle_melee() -> void:
	if not can_select_attack() or throw_btn.disabled:
		return
	throw_item = Combat.KNIFE_ITEM
	melee_only = not melee_only
	precise = false
	_refresh_inventory()


func toggle_precise() -> void:
	if not can_select_attack() or _precise_btn.disabled:
		return
	throw_item = Combat.KNIFE_ITEM
	melee_only = false
	precise = not precise
	_refresh_inventory()


func select_throwable(item: String) -> void:
	if not can_select_attack() or not Combat.action_ready(WorldState.combat) or Combat.holder() != "":
		return
	if item == Combat.KNIFE_ITEM or not Combat.throwables().has(item):
		return
	throw_item = Combat.KNIFE_ITEM if throw_item == item else item
	melee_only = false
	precise = false
	_refresh_inventory()


func allows_approach() -> bool:
	return throw_item == Combat.KNIFE_ITEM and not precise


func selected_attack(uid: String, part: String = "body") -> Dictionary:
	return attack_plan(uid, part, throw_item, precise, melee_only)


func stop_minigame() -> void:
	minigame.stop()


func _process(delta: float) -> void:
	dodge.refresh(not playing and not is_modal() and not Replay.active and is_processing())
	_update_hold(Time.get_ticks_msec())
	minigame.tick(delta)


# --- навыки, срыв, конец игры --------------------------------------------

## Срыв (#118): ждёт выбора глубины — окно с одной или двумя точками; сразу после возврата, если
## можно сорваться добровольно, — кнопка «Сорваться».
func _refresh_breakdown() -> void:
	var choice: Dictionary = Head.breakdown_choice
	breakdown_panel.visible = not choice.is_empty() and not arc_end_panel.visible
	break_button.visible = choice.is_empty() and not skill_panel.visible \
			and not Recorder.has_non_look and Development.can_break_voluntarily()
	breakdown_panel.show_choice(choice)


## Карты, выпавшие на пробуждении (#695), ждут спокойной минуты: не поверх боя, разговора, поимки
## и повтора пути. После смерти мир уже на точке возврата — там ждать нечего.
func _cards_wait() -> bool:
	return Head.wake_deal and (not WorldState.combat.is_empty() or Dialogues.is_open() \
			or Catches.offer_open() or Replay.active)


## Три карты после смерти или на пробуждении: ложатся рубашкой вверх и переворачиваются по одной.
## Закрытые стадией остаются рубашкой (берутся вслепую), под кляксой — не берутся.
func _refresh_skills() -> void:
	var visible_now: bool = not Head.skill_deal.is_empty() and Head.skill_points > 0 \
			and not arc_end_panel.visible and not _cards_wait()
	skill_panel.visible = visible_now
	_skill_shade.visible = visible_now
	buttons_box.visible = not visible_now and not pause_page.is_visible_in_tree()
	# С полосой Ноя внизу (меню человека) строка вещей — только в отладке: в бою та же полоса (#85).
	inventory.visible = not dialogue.visible and not visible_now and (not person_menu or debug)
	if dialogue.visible or visible_now or (not inventory.visible and not person_menu):
		_precise_btn.visible = false  # «Точно» — при своей полосе вещей или полосе Ноя (#85)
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
	var key: String = "%s|%s|%d|%s" % [return_line, card_changes, Head.skill_points, Head.wake_deal]
	if key == _deal_key:
		return
	_deal_key = key
	for child: Node in skill_box.get_children():
		if child != _skill_cards:
			skill_box.remove_child(child)
			child.queue_free()
	if return_line != "" and not Head.wake_deal:
		skill_box.add_child(_card_note(return_line, Lettering.ITALIC, Color("d8c9a8")))
	if card_changes != "" and not Head.wake_deal:
		skill_box.add_child(_card_note(card_changes, Lettering.TEXT, Color("ebc780")))
	# Заголовок и счёт — одной строкой: место по высоте нужно описаниям.
	var head: HBoxContainer = HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 16)
	head.add_child(Lettering.title("Выбери карту", 26))
	var count: Label = _card_note("осталось выборов: %d · навык сохранится" % Head.skill_points, Lettering.TEXT, Color("c9b48a"))
	count.custom_minimum_size.x = 0
	count.autowrap_mode = TextServer.AUTOWRAP_OFF
	head.add_child(count)
	skill_box.add_child(head)
	skill_box.move_child(_skill_cards, -1)


func _card_note(text: String, font: Font, color: Color) -> Label:
	var note: Label = Serif.label(font, text, Lettering.SMALL, color)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return note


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


# --- итог арки ------------------------------------------------------------

func _build_arc_end() -> void:
	arc_end_panel = ArcEndPanel.new()  # итог арки — отдельный узел (#198)
	arc_end_panel.choice.connect(func(kind: String) -> void: arc_choice.emit(kind))
	add_child(arc_end_panel)


func _serif(text: String, font_size: int, color: Color, width: float = 760.0) -> Label:
	return Serif.label(_dialogue_font, text, font_size, color, width)


## Итог: исход, текст, эпилог по условиям, исходы арки (найденные — названием, остальные — силуэтом).
func show_arc_end(record: Dictionary) -> void:
	arc_end_panel.font = _dialogue_font
	arc_end_panel.show_record(record, debug)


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
