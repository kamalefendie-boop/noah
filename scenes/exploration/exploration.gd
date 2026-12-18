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
var _chosen_talk: String = ""
var _last_step: int = -1
var _menu_notice: String = ""

const LOST_TARGET: String = "Цель больше не видна"
const LOST_ACTION: String = "Действие больше недоступно"


func _start_play() -> void:
	super()
	_hud.person_menu = true
	_hud.inventory.visible = _hud.inventory.visible and Hud.debug  # в бою — та же полоса Ноя (#85)
	_hud.lift_combat_buttons(-107, -75)  # над полосой вещей
	_hud._refresh_buttons()
	bar = Bar.new()
	var layer: CanvasLayer = _noah_face.get_canvas_layer_node()
	layer.add_child(bar)
	layer.move_child(bar, 1)
	bar.setup(_errand_label, _eye)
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
	menu = Menu.new()
	_hud.add_child(menu)
	_field_layout = FieldLayout.new()
	_field_layout.view = _view
	_field_layout.menu = menu
	_field_layout.places = _places
	_field_layout.obstacles = [_messages, _sun, bar._time, _errand_label, _combat_hud._label]
	add_child(_field_layout)
	menu.chosen.connect(_choose)
	menu.unavailable.connect(_unavailable)
	menu.visibility_changed.connect(func() -> void:
		_ring.visible = menu.visible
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


func _on_ticked() -> void:
	super()
	if bar != null:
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
				b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				b.add_theme_font_override("font", bar.theme.default_font)
	if shown > 0:
		var available: float = minf(720, get_viewport().get_visible_rect().size.x - 330)
		for node: Node in _hud.buttons_box.get_children():
			var b: Button = node as Button
			if not b.visible:
				continue
			var w: float = bar.theme.default_font.get_string_size(b.text.get_slice("\n", 0), HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 24
			b.custom_minimum_size.x = minf(maxf(96, w), available / shown - 5)
			if w > b.custom_minimum_size.x and not b.tooltip_text.begins_with(b.text):
				b.tooltip_text = (b.text + "\n" + b.tooltip_text).strip_edges()


func _update_player_view() -> void:
	super()
	_refresh_exploration()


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
	_errand_label.visible = (bar.visible and peace) or (not peace and not Hud.debug)
	_noah_face.set_offset(SIDE_LEFT, 22)
	_noah_face.set_offset(SIDE_RIGHT, 102)
	_noah_face.offset_top = -121
	_noah_face.offset_bottom = -21
	_noah_face.busy_bar.size.x = _noah_face.size.x
	_journal_hint.position = _noah_face.size - Vector2(12, 19)
	_sun.offset_left = -190 if peace else -162
	_sun.offset_right = -34 if peace else -6
	if not peace:
		_replay_hint.offset_left = 330
		_replay_hint.offset_top = -20
		if bar.visible:
			bar.refresh_noah()
	if peace:
		_ctrl_hint.visible = false  # Ctrl в мирном виде подписан на самой кнопке.
		_replay_hint.offset_left = 330
		_replay_hint.offset_top = -20
		_eye.offset_left = 131
		_eye.offset_top = -41
		_eye.offset_right = 151
		_eye.offset_bottom = -26
		if bar.visible:
			var part: String = DayTasks.PARTS[Clock.day_part(WorldState.step)]
			var day: String = _time_words().get_slice(" ", 0)
			var clock_text: String = part.left(1).to_upper() + part.substr(1) + " · день " + day
			if part == "день":
				clock_text = day.left(1).to_upper() + day.substr(1) + " день"
			bar.refresh(clock_text)
		_sun.visible = bar.visible
		_noah_face.visible = (bar.visible or _hud.dialogue.visible) and not Catches.offer_open()
		_eye.visible = bar.visible
	if menu.visible:
		_pin_menu()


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
	super(hit, run, part)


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
