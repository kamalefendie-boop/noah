extends "res://scenes/camp.gd"
## Отдельная сцена исследования. Переиспользует обычный лагерь, команды и часы.
const Bar = preload("bar.gd")
const Menu = preload("person_menu.gd")
const Figures = preload("figures.gd")
const Ink = preload("ink.gd")

var bar: Bar
var menu: Menu
var _ring: Control
var _chosen_talk: String = ""
var _last_step: int = -1


func _ready() -> void:
	super()
	_hud.pause_page.use_person_menu()
	bar = Bar.new()
	var layer: CanvasLayer = _noah_face.get_canvas_layer_node()
	layer.add_child(bar)
	layer.move_child(bar, 1)
	bar.setup(_errand_label, _eye)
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
	menu.chosen.connect(_choose)
	menu.visibility_changed.connect(func() -> void: _ring.visible = menu.visible)
	_hud.journal.visibility_changed.connect(func() -> void:
		menu.close()
		if _hud.journal.visible:
			var figures: Figures = _view as Figures
			figures.blocked = true
			figures.pointed_id = ""
			figures._pointed = null
			figures._update_people()
			bar.hide()
			_noah_face.hide()
			_eye.hide()
			_sun.hide())
	_refresh_row()
	_update_player_view()


func _rebuild_view() -> void:
	if _show != null and _show.holding():
		return
	if menu != null:
		menu.close()
	_talk_to = ""
	if _view != null:
		_view.queue_free()
	_view = Figures.new()
	add_child(_view)
	_view.said.connect(_on_told)
	_combat_hud.view = _view
	_sneak_on = WorldState.sneak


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
		b.visible = Menu.owner_of(entry["id"]).is_empty()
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
	if bar == null:
		return
	var peace: bool = WorldState.combat.is_empty()
	bar.visible = peace and not Hud.debug and not _hud.is_modal() and not _show.blocking()
	(_view as Figures).blocked = _hud.is_modal() or _show.blocking()
	_hud.inventory.visible = (not peace or Hud.debug) and not _hud.is_modal()
	_errand_label.visible = not peace and not Hud.debug
	_noah_face.set_offset(SIDE_LEFT, 22 if peace else 14)
	_noah_face.set_offset(SIDE_RIGHT, 102 if peace else 122)
	_noah_face.offset_top = -121 if peace else -149
	_noah_face.offset_bottom = -21 if peace else -14
	_busy_bar.size.x = _noah_face.size.x
	_journal_hint.position = _noah_face.size - Vector2(12, 19)
	_sun.offset_left = -190 if peace else -162
	_sun.offset_right = -34 if peace else -6
	if peace:
		_ctrl_hint.visible = false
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
		_noah_face.visible = bar.visible and not Catches.offer_open()
		_eye.visible = bar.visible
	if menu.visible:
		_pin_menu()


func _pin_menu() -> void:
	var target: MeshInstance3D = (_view as Figures).figure(menu.target)
	var bounds: Vector2 = get_viewport().get_visible_rect().size
	if not bar.visible or target == null or not target.is_visible_in_tree() or not Menu.in_sight(menu.target):
		menu.close()
		return
	var at: Vector2 = _camera.unproject_position(target.global_position)
	if not Rect2(Vector2.ZERO, bounds).has_point(at):
		menu.close()
		return
	if _last_step != WorldState.step:
		_last_step = WorldState.step
		var options: Array[Dictionary] = Menu.options(menu.target)
		if options.size() != menu.entries.size():
			menu.close()
			return
		for i: int in range(options.size()):
			if menu.entries[i]["id"] != options[i]["id"]:
				menu.close()
				return
	menu.place(at, bounds, maxf(43, bounds.y / _camera.size * 0.55))
	if not _combat_hud.lines().is_empty():
		var log_rect: Rect2 = _combat_hud._label.get_global_rect().grow(8)
		if menu.get_global_rect().intersects(log_rect) and log_rect.end.y + menu.size.y < bounds.y - 8:
			menu.position.y = log_rect.end.y
	_ring.position = _camera.unproject_position(target.get_parent_node_3d().global_position)
	menu.advance(Time.get_ticks_msec())


func _input(event: InputEvent) -> void:
	super(event)
	if menu == null or not menu.visible:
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


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not _hud.is_modal() and WorldState.combat.is_empty():
		for entry: Dictionary in _hud._buttons:
			if int(entry["key"]) > 0 and event.keycode == KEY_1 + int(entry["key"]) - 1 \
					and Menu.owner_of(entry["id"]) != "":
				return
	super(event)


func _click(pos: Vector2, run: bool, part: String) -> void:
	if not WorldState.combat.is_empty() or part != "body":
		super(pos, run, part)
		return
	var who: String = (_view as Figures).pick(_camera, pos)
	if who.is_empty():
		super(pos, run, part)
		return
	_hud._hold.cancel()
	_talk_to = ""
	menu.open_for(who, run)
	if menu.visible:
		_pin_menu()


## Промах по модели — щелчок по земле. Старая проверка клетки не запускает разговор.
func _person_at(_cell: Vector2i) -> String:
	return ""


func _choose(id: String, who: String, run: bool) -> void:
	if _hud.is_modal() or _show.blocking() or not Menu.in_sight(who):
		return
	if not id.begins_with("talk:"):
		_hud.press_button_id(id)
		return
	_chosen_talk = id
	if _start_talk(who):
		return
	var cell: Vector2i = WorldState.person_cell(who)
	if World.is_walkable(cell) and _confirm_move():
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
		return
	if _view == null or _hud.is_modal() or get_viewport().gui_get_hovered_control() != null:
		return
	super()


func _cell_under(pos: Vector2) -> Vector2i:
	if WorldState.combat.is_empty() and _view is Figures:
		var id: String = (_view as Figures).pick(_camera, pos)
		if WorldState.npcs.has(id):
			return WorldState.person_cell(id)
		var units: Dictionary = WorldState.quiet_combat.get("units", {})
		if units.has(id):
			return Vector2i(int(units[id]["x"]), int(units[id]["y"]))
	return super(pos)
