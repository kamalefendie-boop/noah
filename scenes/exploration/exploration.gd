extends "res://scenes/main.gd"
## Интерфейс исследования. Переиспользует обычный лагерь, команды и часы.
const FieldLayout = preload("res://scenes/field_layout.gd")
const Bar = preload("bar.gd")
const Menu = preload("person_menu.gd")
const Figures = preload("figures.gd")
const Ink = preload("ink.gd")

var _field_layout: FieldLayout
var bar: Bar
var menu: Menu
var _ring: Control
var _focus_ring: Control
var glow: FighterGlow = FighterGlow.new()
var _identity: Label
var _danger: Label
var _intro_time: float = 0.0
var _introduced: bool = false
var _journal_seen: bool = false
var _first_cell: Vector2i
var _help_after: float = 0.0
var _linked: String = ""
var _chosen_talk: String = ""
var _last_step: int = -1
var _menu_notice: String = ""
## Долгое дело — над Ноем: что делает и сколько осталось (#503). Полоска у портрета осталась незамеченной.
var _work: Control
var _work_share: float = 0.0
var _work_words: String = ""
var fight_panel: FightPanel
## Обучение: слова задачи и точка внимания (#513).
var tutorial: TutorialFocus

const WORK_WIDTH: float = 190.0
## Левый край плашки вещей: левее ряд кнопок не заходит.
const ROW_LEFT: float = 300.0
const LOST_TARGET: String = "Цель больше не видна"
const LOST_ACTION: String = "Действие больше недоступно"


func _start_play() -> void:
	super()
	_hud.person_menu = true
	_combat_hud._tip.add_theme_stylebox_override("panel", Ink.Print.plate("black", 10))
	_hud.turn_strip.status.add_theme_font_override("font", Ink.Print.BOLD)
	_hud.turn_strip.controls.add_theme_font_override("font", Ink.Print.FONT)
	_hud.inventory.visible = _hud.inventory.visible and Hud.debug  # в бою — та же полоса Ноя (#85)
	_hud._refresh_buttons()
	bar = Bar.new()
	var layer: CanvasLayer = _noah_face.get_canvas_layer_node()
	layer.add_child(bar)
	layer.move_child(bar, 1)
	bar.setup(_errand_label, _eye)
	fight_panel = FightPanel.new()
	layer.add_child(fight_panel)
	layer.move_child(fight_panel, 2)
	fight_panel.setup(_hud)
	fight_panel.hide()
	bar.wait_pressed.connect(_wait_pressed)
	bar.sneak_pressed.connect(func() -> void:
		if not _hud.is_modal() and not _show.blocking():
			_sneak_on = not WorldState.sneak
			_submit("sneak:on" if _sneak_on else "sneak:off"))
	_hud.buttons_box.offset_top = -105
	_hud.buttons_box.offset_bottom = -65
	_hud.buttons_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.buttons_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hud.buttons_box.add_theme_constant_override("separation", 5)
	_messages.offset_bottom = -134
	_messages.offset_top = -134
	_ring = Control.new()
	_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ring.visible = false
	_hud.add_child(_ring)
	_ring.draw.connect(func() -> void:
		_ring.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.38))
		_ring.draw_arc(Vector2.ZERO, 22, 0, TAU, 48, Ink.GOLD, 2.0, true))
	_focus_ring = Control.new()
	_focus_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_focus_ring.hide()
	_hud.add_child(_focus_ring)
	_focus_ring.draw.connect(func() -> void:
		_focus_ring.draw_set_transform(Vector2.ZERO, 0, Vector2(1, 0.42))
		_focus_ring.draw_arc(Vector2.ZERO, 25, 0, TAU, 48, Color("9ee5da"), 3.0, true))
	_identity = _make_label(16)
	_identity.add_theme_stylebox_override("normal", _caption_paper())
	_identity.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_identity.hide()
	_hud.add_child(_identity)
	_danger = _make_label(17)
	_danger.add_theme_stylebox_override("normal", _caption_paper())
	_danger.add_theme_color_override("font_color", Color("ffac83"))
	_danger.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_danger.hide()
	_hud.add_child(_danger)
	menu = Menu.new()
	_hud.add_child(menu)
	_field_layout = FieldLayout.new()
	_field_layout.view = _view
	_field_layout.menu = menu
	_field_layout.places = _places
	_field_layout.note = _cursor_note
	_field_layout.marks = _marks
	_field_layout.obstacles = [_messages, _sun, bar._time, _errand_label, _combat_hud._label, _cursor_note, _identity, _replay_hint, bar._details]
	add_child(_field_layout)
	_work = Control.new()
	_work.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_work.hide()
	_hud.add_child(_work)
	_work.draw.connect(_draw_work)
	tutorial = TutorialFocus.new(self)
	add_child(tutorial)
	menu.chosen.connect(_choose)
	menu.unavailable.connect(_unavailable)
	menu.visibility_changed.connect(func() -> void:
		_ring.visible = menu.visible
		if menu.visible:
			_service.drop(RUN_HINT)
			_cursor_note.hide()
		Clock.menu_open = menu.visible)  # пока меню открыто, время стоит (#227)
	_hud.journal.visibility_changed.connect(func() -> void:
		menu.close()
		if _hud.journal.visible:
			_view.hover_cell = Vector2i(-1, -1)
			_view._pointed = null
			_view._update_people()
			bar.hide()
			_noah_face.hide()
			_eye.hide()
			_sun.hide()
		else:
			_refresh_exploration())
	_refresh_row()
	_update_player_view()


func _rebuild_view() -> void:
	if _show != null and _show.holding():
		return
	if menu != null:
		menu.close()
	_talk_to = ""
	super()
	if _field_layout != null:
		_field_layout.view = _view
		_field_layout.marks = _marks


func _on_ticked() -> void:
	super()
	if bar != null:
		bar.fit_task()
		_refresh_row()
		if _hud.is_modal() or not WorldState.combat.is_empty():
			menu.close()


func _refresh_row() -> void:
	var index: int = 0
	var shown: int = 0
	for node: Node in _hud.buttons_box.get_children():
		if node.is_queued_for_deletion():
			continue
		var b: Button = node as Button
		var entry: Dictionary = _hud._buttons[index]
		index += 1
		if b.visible:
			shown += 1
			if not b.has_theme_stylebox_override("normal"):
				Ink.style(b, entry["hold"])
				b.clip_text = true
				b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				b.add_theme_font_override("font", bar.theme.default_font)
	if shown > 0:
		var available: float = minf(720, get_viewport().get_visible_rect().size.x - 330) - 5 * shown
		var widths: Dictionary[Button, float] = {}
		var requested: float = 0.0
		for node: Node in _hud.buttons_box.get_children():
			var b: Button = node as Button
			if not b.visible or b.is_queued_for_deletion():
				continue
			var w: float = bar.theme.default_font.get_string_size(b.text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 28
			if b.icon != null:
				w += b.get_theme_constant("icon_max_width") + b.get_theme_constant("h_separation")
			widths[b] = maxf(96, ceilf(w)) if b.text != "" else b.custom_minimum_size.y  # знак — квадратом (#548)
			requested += widths[b]
		var limit: float = INF if requested <= available else button_limit(widths.values(), available)
		var row: float = 5.0 * (shown - 1)
		for b: Button in widths:
			var w: float = widths[b]
			b.custom_minimum_size.x = minf(w, limit)
			row += b.custom_minimum_size.x
			if w > b.custom_minimum_size.x and not b.tooltip_text.begins_with(b.text):
				b.tooltip_text = (b.text + "\n" + b.tooltip_text).strip_edges()
		# Ряд посередине, но не левее вещей: длинный закрывал узор у имени (#573).
		var shift: float = maxf(0.0, ROW_LEFT - (get_viewport().get_visible_rect().size.x - row) * 0.5)
		_hud.buttons_box.offset_left = shift - 360.0
		_hud.buttons_box.offset_right = shift + 360.0


## Наибольшая ширина кнопки, при которой ряд помещается: короткие остаются своей ширины, а место от
## них достаётся длинным названиям (#487).
static func button_limit(widths: Array, available: float) -> float:
	var sorted: Array = widths.duplicate()
	sorted.sort()
	var left: float = available
	for i: int in range(sorted.size()):
		var share: float = left / (sorted.size() - i)
		if float(sorted[i]) > share:
			return floorf(share)
		left -= float(sorted[i])
	return INF


func _update_player_view() -> void:
	super()
	_refresh_exploration()


## Что занимает верхний край экрана: реплика тех, кто за кадром, туда не ложится (#573).
func _top_plates() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if bar.is_visible_in_tree():
		out.append(bar.task_plate())
	for control: Control in [_sun, bar._time, _hud.turn_strip.portraits]:
		if control.is_visible_in_tree():
			out.append(control.get_global_rect().grow(4))
	return out


## При закрытии журнала восстанавливаем только панель. Историю повтора проверит обычный кадр.
func _refresh_exploration() -> void:
	if bar == null:
		return
	var width: float = get_viewport().get_visible_rect().size.x * (_messages.anchor_right - _messages.anchor_left)
	var inset: float = maxf(0, (width - FieldLayout.LINE_WIDTH) * 0.5)
	_messages.offset_left = inset
	_messages.offset_right = -inset
	var peace: bool = WorldState.combat.is_empty()
	# Полоса Ноя одна на лагерь и бой (#85): портрет, раны, состояния и вещи не прыгают при переходе.
	bar.visible = not Hud.debug and not _hud.is_modal() and not _show.blocking()
	bar.set_combat(not peace)
	fight_panel.visible = bar.visible and not peace
	fight_panel.view = _view
	_hud.buttons_box.offset_top = -105 if peace else -134
	_hud.buttons_box.offset_bottom = -65 if peace else -80
	_errand_label.visible = bar.visible and peace
	_places.plates.assign(_top_plates())
	_noah_face.set_offset(SIDE_LEFT, 22)
	_noah_face.set_offset(SIDE_RIGHT, 102)
	_noah_face.offset_top = -121
	_noah_face.offset_bottom = -21
	_noah_face.busy_bar.size.x = _noah_face.size.x
	if _hud.journal.visible and _hud._journal_memory.visible:
		_journal_seen = true
	var explain: bool = peace and Settings.needs_hint("J") and not _journal_seen and not Head.lead_order.is_empty() and not _hud.is_modal()
	_journal_hint.text = "J · Память" if explain else "J"
	_journal_hint.reset_size()
	_journal_hint.position = _noah_face.size - Vector2(12, 19)
	if explain:
		_journal_hint.position = Vector2(0, -25)
	_danger.visible = WorldState.noah_poison > 0 and _hud.dialogue.visible
	_danger.text = "! Отравлен"
	_danger.position = Vector2(120, bar.size.y - 72)
	_update_focus(peace)
	_update_work(peace)
	var replay_above: bool = not _hud.skill_panel.visible and peace
	_replay_hint.offset_left = 318
	_replay_hint.offset_top = -108 if replay_above else -36
	_replay_hint.offset_bottom = -74 if replay_above else -2
	_replay_hint.offset_right = 318 + _replay_hint.get_combined_minimum_size().x
	_sun.offset_left = -190 if peace else -162
	_sun.offset_right = -34 if peace else -6
	if not peace and bar.visible:
		if not _waiting_for_wound:
			fight_panel.refresh()
		fight_panel.waiting = _waiting_for_wound
		bar.select_item(_hud.throw_item if _hud.throw_btn.visible else "")
	if peace:
		bar.select_item("")
		_ctrl_hint.visible = false  # Ctrl в мирном виде подписан на самой кнопке.
		_eye.offset_left = 131
		_eye.offset_top = int(bar._light.position.y - bar.size.y) + 3
		_eye.offset_right = 151
		_eye.offset_bottom = _eye.offset_top + 15
		if bar.visible:
			# Часть суток видна по дуге и солнцу или луне, словом — при наведении (#357); здесь только день.
			bar.refresh("Ⅱ  Пауза" if Clock.menu_open else "День " + _time_words().get_slice(" ", 0))
		_sun.visible = bar.visible
		_noah_face.visible = (bar.visible or _hud.dialogue.visible) and not Catches.offer_open()
		_eye.visible = bar.visible
	if menu.visible:
		_pin_menu()
	if _identity.visible or _thought.visible or _replay_hint.visible or Clock.menu_open or bar._details.visible:
		_cursor_note.hide()


## Одна и та же подсветка ведёт от портрета к фигуре и обратно. Скрытых врагов не выдаём.
func _update_focus(peace: bool) -> void:
	_focus_ring.hide()
	_identity.hide()
	var wanted: String = ""
	var on_portrait: bool = false
	# В чужой ход подсказок под курсором нет, но портрет показывает своего бойца и тогда (#569).
	if bar.visible and not menu.visible and not _prologue.showing() and (not peace or not _playing()):
		if peace:
			if not _introduced:
				_introduced = true
				_first_cell = WorldState.noah_cell()
				_intro_time = 2.0
				_help_after = 4.5
				_noah_face.modulate = Color("fff1c4")
				_noah_face.create_tween().tween_property(_noah_face, "modulate", Color.WHITE, 1.0)
			var at: Vector2 = _camera.unproject_position(_view.noah.global_position)
			var bounds: Rect2 = get_viewport().get_visible_rect().grow(-12)
			if not bounds.has_point(at):
				_identity.text = "Home · К Ною"
				_identity.position = at.clamp(Vector2(18, 92), bounds.end - Vector2(145, 160))
				_identity.show()
			elif _intro_time > 0.0 and WorldState.noah_cell() == _first_cell and not _thought.visible:
				wanted = Combat.NOAH
				_cursor_note.hide()
				_identity.text = "Ной"
				_identity.position = at + Vector2(-18, 15)
				_identity.show()
			_intro_time = maxf(0, _intro_time - get_process_delta_time())
			if _help_after > 0.0 and not _thought.visible and not _replay_hint.visible:
				_help_after -= get_process_delta_time()
				if _help_after <= 0 and WorldState.noah_cell() == _first_cell and not Settings.prologue_seen:
					_show_service("Щёлкни по земле, чтобы идти")
		else:
			var ctrl: Control = get_viewport().gui_get_hovered_control()
			if ctrl != null and ctrl.get("fighter_id") != null:
				wanted = str(ctrl.get("fighter_id"))
				on_portrait = true
			elif ctrl == null and not _playing():
				wanted = _view.sector_uid
			if FighterGlow.body_of(_view, wanted) == null:
				wanted = ""
	if wanted != _linked or wanted != "":
		_linked = wanted
		_hud.turn_strip.portraits.focus_unit(wanted)
	var figure: Node3D = FighterGlow.body_of(_view, wanted)
	glow.light(figure if on_portrait else null)
	if wanted != "":
		if figure != null:
			_focus_ring.position = _camera.unproject_position(figure.global_position)
			_focus_ring.show()


func _update_work(peace: bool) -> void:
	_work.visible = peace and bar.visible and WorldState.busy_action != "" and _view != null and _view.noah != null
	if not _work.visible:
		return
	_work_share = _day.progress()
	_work_words = Actions.label_of(WorldState.busy_action)
	_work.position = _camera.unproject_position(_view.noah.global_position + Vector3.UP * 2.05).round()
	_work.queue_redraw()


func _draw_work() -> void:
	var font: Font = Ink.font()
	var wide: float = maxf(WORK_WIDTH, font.get_string_size(_work_words, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24)
	var box: Rect2 = Rect2(-wide * 0.5, -46, wide, 40)
	_work.draw_rect(box, Color(Ink.INK, 0.88))
	_work.draw_rect(box, Color("896d3f"), false, 1.0)
	_work.draw_string(font, box.position + Vector2(0, 20), _work_words, HORIZONTAL_ALIGNMENT_CENTER, wide, 16, Ink.Print.PALE)
	var line: Rect2 = Rect2(box.position + Vector2(10, 28), Vector2(wide - 20, 6))
	_work.draw_rect(line, Color("3b3327"))
	_work.draw_rect(Rect2(line.position, Vector2(line.size.x * _work_share, line.size.y)), Ink.GOLD)


## Кнопка «Подождать» — то же, что Z.
func _wait_pressed() -> void:
	if not _hud.is_modal() and not _show.blocking() and Errands.can_wait():
		Settings.used("Z")
		_submit("wait")
		bar.refresh_noah()


## Повторный щелчок заменяет только предыдущую подсказку меню.
func _menu_feedback(text: String) -> void:
	if _menu_notice != "":
		_service.drop(_menu_notice)
	_menu_notice = text
	if text != "":
		_show_service(text)


func _unavailable(who: String) -> void:
	if not _hud.is_modal() and not _show.blocking():
		_menu_feedback(LOST_ACTION if _target_visible(who) else LOST_TARGET)


## Доступные действия могут измениться, пока мир идёт. Не переназначаем цифры под рукой.
func _menu_change(options: Array[Dictionary]) -> String:
	var changed: bool = options.size() != menu.entries.size()
	for i: int in range(menu.entries.size()):
		var id: String = menu.entries[i]["id"]
		if i < options.size() and options[i]["id"] == id:
			continue
		if not options.any(func(entry: Dictionary) -> bool: return entry["id"] == id):
			return LOST_ACTION
		changed = true
	return "Список действий изменился" if changed else ""


func _pin_menu() -> void:
	if _hud.is_modal() or _show.blocking():
		menu.close()
		return
	if not _target_visible(menu.target):
		menu.close()
		_menu_feedback(LOST_TARGET)
		return
	if _last_step != WorldState.step:
		_last_step = WorldState.step
		var change: String = _menu_change(Menu.options(menu.target))
		if change != "":
			menu.close()
			_menu_feedback(change)
			return
	var target: MeshInstance3D = Figures.figure(_view, menu.target)
	_ring.position = _camera.unproject_position(target.get_parent_node_3d().global_position)
	menu.advance(Time.get_ticks_msec())


func _input(event: InputEvent) -> void:
	if bar != null and bar._details.is_visible_in_tree() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		bar._details.hide()
		get_viewport().set_input_as_handled()
		return
	if bar != null and bar._extra.has_focus() and event is InputEventKey and event.keycode in [KEY_ENTER, KEY_SPACE]:
		if event.pressed and not event.echo:
			bar._condition_input(event)
		get_viewport().set_input_as_handled()
		return
	super(event)
	if get_viewport().is_input_handled() or menu == null:
		return
	if event is InputEventKey and event.keycode == KEY_ENTER and event.pressed and not event.echo \
			and bar.visible and not _hud.is_modal() and not _show.blocking() and WorldState.combat.is_empty() \
			and not Replay.active:
		_next_person()
		get_viewport().set_input_as_handled()
		return
	if not menu.visible:
		return
	if _hud.is_modal() or not WorldState.combat.is_empty() or _show.blocking():
		menu.close()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if not menu.get_global_rect().has_point(event.position) or event.button_index == MOUSE_BUTTON_RIGHT:
			menu.close()
			get_viewport().set_input_as_handled()
	elif event is InputEventKey:
		if event.keycode == KEY_ESCAPE:
			if event.pressed:
				menu.close()
			get_viewport().set_input_as_handled()
		elif event.keycode >= KEY_1 and event.keycode <= KEY_5:
			var digit: int = event.keycode - KEY_1 + 1
			if event.pressed and not event.echo:
				menu.digit_pressed(digit)
			elif not event.pressed and menu.hold.key == digit:
				menu.hold.cancel()
			get_viewport().set_input_as_handled()
		elif event.pressed and not event.echo:
			menu.close()


func _click_hit(hit: FigurePick, run: bool, part: String) -> void:
	if WorldState.combat.is_empty() and part == "body":
		var who: String = Figures.person(_view, hit)
		if who != "":
			_open_person(who, run)
			return
		if _use_badge():
			return
	super(hit, run, part)


## Щелчок по знаку у места или вещи — само действие, если его можно начать (#503): раньше Ной просто
## шёл туда, и казалось, что ничего не происходит. Нельзя начать — обычный щелчок по земле.
func _use_badge() -> bool:
	if not is_instance_valid(_marks):
		return false
	var key: String = _marks.badge_at(get_viewport().get_mouse_position())
	if key == "" or key.begins_with("npc:"):
		return false
	var can: Array[String] = _marks.ready_actions(key)
	if can.size() != 1 or ActionKeys.irreversible(can[0]):
		return false  # выбор из нескольких и тяжёлые дела — кнопками, не случайным щелчком
	_hud.press_button_id(can[0])
	return true


## Цикл по тем же видимым целям для игры без мыши. Выбор ещё не команда.
func _next_person() -> void:
	var targets: Array[String] = []
	for group: Dictionary in [_view._people, _view._units]:
		for id: String in group:
			if _target_visible(id) and not Menu.options(id).is_empty() and not targets.has(id):
				targets.append(id)
	if targets.is_empty():
		menu.close()
		return
	targets.sort()
	_open_person(targets[(targets.find(menu.target) + 1) % targets.size()], false)


func _target_visible(who: String) -> bool:
	var body: MeshInstance3D = Figures.figure(_view, who)
	return body != null and body.is_visible_in_tree() and Menu.in_sight(who) \
			and get_viewport().get_visible_rect().has_point(_camera.unproject_position(body.global_position))


func _open_person(who: String, run: bool) -> void:
	_hud._hold.cancel()
	_talk_to = ""
	_last_step = WorldState.step
	menu.open_for(who, run)
	if not menu.visible:
		_menu_feedback("Сейчас нет доступных действий")
		return
	_menu_feedback("")
	_pin_menu()
	_field_layout.arrange()


func _choose(id: String, who: String, run: bool) -> void:
	if _hud.is_modal() or _show.blocking():
		return
	if not _target_visible(who):
		_menu_feedback(LOST_TARGET)
		return
	if not id.begins_with("talk:"):
		_hud.press_button_id(id)
		return
	_chosen_talk = id
	if _start_talk(who):
		return
	var cell: Vector2i = WorldState.person_cell(who)
	if Grid.is_walkable(cell) and _confirm_move():
		_submit("move:%d,%d%s" % [cell.x, cell.y, ",run" if run else ""])
		_talk_to = who
		_talk_since = WorldState.step


func _start_talk(who: String) -> bool:
	if not Menu.in_sight(who):
		_talk_to = ""
		return false
	for option: Dictionary in Dialogues.talks_with(who):
		if option["id"] == _chosen_talk:
			_talk_to = ""
			_submit(_chosen_talk)
			return true
	return false


func _update_look() -> void:
	if menu != null and menu.visible:
		# Наведение меняется и под открытым меню, но поворот не записывается в путь.
		_view.hover_cell = _cell_under(get_viewport().get_mouse_position()) if get_viewport().gui_get_hovered_control() == null else Vector2i(-1, -1)
		return
	super()


func _exit_tree() -> void:
	Clock.menu_open = false  # сцену пересобрали с открытым меню — часы не должны застрять (#227)
