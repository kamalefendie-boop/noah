extends GutTest
## Интерфейс исследования в отдельном viewport, с настоящей камерой и вводом.
const Camp = preload("res://scenes/exploration/exploration.gd")
const Menu = preload("res://scenes/exploration/person_menu.gd")
const Figures = preload("res://scenes/exploration/figures.gd")

var camp: Camp
var screen: SubViewport
var view: WorldView


func before_each() -> void:
	TestKit.reset()
	Settings.load_from("user://exploration_test_settings.json")
	screen = SubViewport.new()
	screen.size = Vector2i(1152, 648)
	screen.own_world_3d = true
	add_child_autofree(screen)
	camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	screen.add_child(camp)
	view = camp._view
	camp.tutorial.set_process_input(false)  # здесь щёлкают куда хотят; замок обучения — test_tutorial_lock (#700)
	Clock.running = false
	World.step()
	var cell: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = cell.x + 3
	WorldState.noah_y = cell.y
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.npcs["yon"]["path"] = []
	_position()


func after_each() -> void:
	# CombatHud добавляет соседние контролы отложенно. Дождаться их до удаления viewport.
	camp.process_mode = Node.PROCESS_MODE_DISABLED
	await get_tree().process_frame
	await get_tree().process_frame
	Clock.running = false
	LoopManager.booted = false
	Settings.load_from(TestKit.SETTINGS)
	Hud.debug = false
	Thoughts.clear()


func _position() -> void:
	view._update_noah()
	view._update_people()
	camp._camera.position = view.noah.position + camp._camera.global_basis.z * Camp.CAMERA_DISTANCE
	camp._on_ticked()
	camp._update_player_view()
	World.clear_queue()


func _click(p: Vector2) -> void:
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = p
	screen.push_input(motion, true)
	for pressed: bool in [true, false]:
		var ev: InputEventMouseButton = InputEventMouseButton.new()
		ev.position = p
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = pressed
		screen.push_input(ev, true)


func _key(k: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = k
	ev.pressed = true
	screen.push_input(ev, true)


func _point(id: String) -> Vector2:
	return camp._camera.unproject_position(Figures.figure(view, id).global_position)


func test_unhide_without_moving_when_all_five_buttons_are_taken() -> void:
	var cell := Vector2i(8, 4)
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	assert_ne(Perception.zone_flag(cell, "cover"), "")
	for item: String in ["knife", "stone", "wine_jug", "sleep_herbs", "coins", "note"]:
		WorldState.ground.append([cell.x, cell.y, item])
	WorldState.hidden = true
	_position()
	assert_eq(camp._hud.cover_on_eye, "b:unhide")
	assert_eq(camp._hud._buttons.size(), Actions.MAX_BUTTONS)
	assert_string_contains(camp._eye.tooltip_text, "Выйти из укрытия")
	var at := camp._eye.get_global_rect().get_center()
	_click(at)
	_click(at)
	assert_eq(World.queue, ["action:b:unhide"])
	World.step()
	assert_false(WorldState.hidden)
	assert_eq(WorldState.noah_cell(), cell)
	_position()
	assert_eq(camp._hud.cover_on_eye, "b:hide")
	assert_string_contains(camp._eye.tooltip_text, "Спрятаться")
	_click(at)
	assert_eq(World.queue, ["action:b:hide"])
	World.step()
	assert_true(WorldState.hidden)
	assert_eq(WorldState.noah_cell(), cell)
	WorldState.ground.clear()
	camp._hud._refresh_buttons()
	_position()
	assert_eq(camp._hud.cover_on_eye, "")
	_click(at)
	assert_true(World.queue.is_empty())


func test_click_on_body_at_three_zooms_and_cancel() -> void:
	var fp: String = WorldState.fingerprint()
	for zoom: float in [7.0, 11.0, 13.0]:
		camp._camera.size = zoom
		for dy: float in [0.67, 0.0, -0.67]:
			var p: Vector2 = camp._camera.unproject_position(Figures.figure(view, "yon").global_position + Vector3.UP * dy)
			_click(p)
			assert_eq(camp.menu.target, "yon", str(p))
			assert_false(camp._hud.wants_pause())
			assert_true(World.queue.is_empty())
			_key(KEY_ESCAPE)
			assert_false(camp.menu.visible)
			assert_false(camp._hud.journal.visible)
	assert_eq(WorldState.fingerprint(), fp)


func test_choice_and_outside_click_do_not_leak_to_ground() -> void:
	camp._service.clear()
	_click(_point("yon"))
	_key(KEY_ESCAPE)
	assert_true(camp._service.text.is_empty())
	_click(_point("yon"))
	assert_gte(camp.menu.entries.size(), 2)
	_click(Vector2(810, 420))
	assert_true(camp._service.text.is_empty())
	assert_false(camp.menu.visible)
	assert_true(World.queue.is_empty())
	_click(_point("yon"))
	_key(KEY_4)
	assert_eq(World.queue, ["action:b:follow:yon"] as Array[String])
	assert_false(camp.menu.visible)


func test_near_talk_and_far_approach() -> void:
	var c: Vector2i = WorldState.person_cell("yon")
	_click(_point("yon"))
	_key(KEY_1)
	assert_eq(camp._talk_to, "yon")
	assert_eq(World.queue, ["move:%d,%d" % [c.x, c.y]] as Array[String])
	WorldState.noah_x = c.x + 1
	_position()
	camp._update_talk_to()
	assert_eq(World.queue, ["talk:yon"] as Array[String])
	World.clear_queue()
	_click(_point("yon"))
	assert_true(World.queue.is_empty())
	_key(KEY_1)
	assert_eq(World.queue, ["talk:yon"] as Array[String])


func _no_options() -> void:
	# Спящий вне досягаемости, а Ной уже следит за ним.
	WorldState.npcs["yon"]["states"]["awake"] = 0
	WorldState.follow = "yon"
	_position()
	assert_true(camp._target_visible("yon"))
	assert_true(Menu.options("yon").is_empty())


func test_visible_person_without_options_gives_feedback_without_moving() -> void:
	_no_options()
	camp._service.clear()
	var p: Vector2 = _point("yon")
	assert_eq(Figures.person(view, view.pick_at(camp._camera, p)), "yon")
	_click(p)
	_click(p)
	assert_false(camp.menu.visible)
	assert_false(camp._ring.visible)
	assert_true(World.queue.is_empty())
	assert_eq(camp._service.text, "Сейчас нет доступных действий")
	camp._service.tick(5.0)
	assert_true(camp._service.text.is_empty(), "Повторные щелчки не копят одинаковые сообщения")


func test_lost_action_on_same_target_before_digit_or_refresh() -> void:
	for digit: bool in [true, false]:
		WorldState.follow = ""
		camp._service.clear()
		_click(_point("yon"))
		assert_eq(camp.menu.target, "yon")
		assert_true(camp.menu.entries.any(func(e: Dictionary) -> bool: return e["id"] == "b:follow:yon"))
		WorldState.follow = "yon"
		assert_true(camp._target_visible("yon"))
		assert_false(Menu.options("yon").is_empty(), "Разговор всё ещё доступен")
		if digit:
			_key(KEY_4)
		else:
			WorldState.step += 1
			camp._pin_menu()
		assert_true(World.queue.is_empty())
		assert_false(camp.menu.visible)
		assert_eq(camp._service.text, "Действие больше недоступно")


func test_camera_can_move_with_menu_until_person_leaves_screen() -> void:
	camp._service.clear()
	_click(_point("yon"))
	camp._camera.position += Vector3.RIGHT
	camp._pin_menu()
	assert_eq(camp.menu.target, "yon")
	assert_true(camp._service.text.is_empty())
	camp._camera.position += Vector3.RIGHT * 50
	camp._pin_menu()
	assert_false(camp.menu.visible)
	assert_false(camp._ring.visible)
	assert_eq(camp._service.text, "Цель больше не видна")
	assert_true(World.queue.is_empty())


func test_no_options_matches_control_at_same_steps() -> void:
	_no_options()
	var start: Dictionary = LoopManager.save_data()
	var step: int = WorldState.step
	var control: Array[Dictionary] = []
	for clicked: bool in [true, false]:
		if not clicked:
			assert_true(LoopManager.load_save_data(start))
		else:
			_click(_point("yon"))
		for i: int in range(3):
			assert_true(World.queue.is_empty())
			World.advance(1)
			assert_eq(WorldState.step, step + i + 1)
			var result: Dictionary = {"queue": World.queue.duplicate(), "record": Recorder.to_dict(),
					"world": WorldState.fingerprint()}
			if clicked:
				control.append(result)
			else:
				assert_eq(result, control[i])


func test_no_options_and_disappearing_target() -> void:
	camp._service.clear()
	camp.menu.open_for("", false)
	assert_false(camp.menu.visible)
	_click(_point("yon"))
	assert_true(camp.menu.visible)
	WorldState.npcs["yon"]["out"] = "gone"
	_key(KEY_1)
	assert_true(World.queue.is_empty())
	assert_false(camp.menu.visible)
	assert_true(Menu.options("yon").is_empty())
	assert_eq(camp._service.text, "Цель больше не видна")


func test_quiet_opponent_and_hold() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 3
	WorldState.noah_y = 34
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	_position()
	assert_false(Combat.is_active())
	_click(_point("g_cutter"))
	assert_eq(camp.menu.entries.size(), 1)
	if camp.menu.entries.is_empty():
		return
	assert_eq(camp.menu.entries[0]["id"], "b:attack:g_cutter")
	for entry: Dictionary in camp._hud._buttons:
		assert_eq(Menu.owner_of(entry["id"]), "", "действия с людьми не занимают места и клавиши нижнего ряда")
	for b: Button in camp._hud.buttons_box.get_children():
		assert_false(b.visible and b.text.contains("Напасть"))
	_key(KEY_2)
	var start: int = camp.menu.hold._start
	camp.menu.advance(start + 599)
	assert_true(World.queue.is_empty())
	camp.menu.advance(start + 600)
	camp.menu.advance(start + 700)
	assert_eq(World.queue, ["action:b:attack:g_cutter"] as Array[String])


func test_intro_and_hover_never_show_all_names() -> void:
	var label: Label3D = view._people["yon"]["label"]
	view.inspect_all = true
	view.hover_cell = WorldState.person_cell("yon")
	view._pointed = null
	view._update_people()
	assert_false(label.text.contains(ArcData.npc_name("yon")))
	view._pointed = Figures.figure(view, "yon")
	view._update_people()
	assert_true(label.text.contains(ArcData.npc_name("yon")))
	_key(KEY_J)
	camp._update_player_view()
	view._pointed = view._body_under_cursor()
	view._update_people()
	assert_false(label.text.contains(ArcData.npc_name("yon")))
	assert_false(camp.bar.visible)


func test_menu_stays_inside_at_edges_and_hud_consumes_click() -> void:
	_click(camp._sun.get_global_rect().get_center())
	assert_true(World.queue.is_empty())
	camp.menu.open_for("yon", false)
	var bounds: Rect2 = screen.get_visible_rect()
	for at: Vector2 in [Vector2.ZERO, bounds.end, Vector2(0, bounds.size.y)]:
		camp.menu.place(at, bounds.size, 43)
		assert_true(bounds.encloses(camp.menu.get_global_rect()))


func test_release_and_removed_target_cancel_hold() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 3
	WorldState.noah_y = 34
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	_position()
	_click(_point("g_cutter"))
	_key(KEY_2)
	var up: InputEventKey = InputEventKey.new()
	up.keycode = KEY_2
	screen.push_input(up, true)
	assert_eq(camp.menu.hold.id, "")
	_key(KEY_2)
	camp._service.clear()
	WorldState.quiet_combat = {}
	camp.menu.advance(camp.menu.hold._start + 601)
	assert_true(World.queue.is_empty())
	assert_false(camp.menu.visible)
	assert_eq(camp._service.text, "Цель больше не видна")
	assert_eq(camp.menu.hold.id, "")


func test_hold_loses_action_but_figure_is_still_visible() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 3
	WorldState.noah_y = 34
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	_position()
	camp._service.clear()
	_click(_point("g_cutter"))
	_key(KEY_2)
	assert_false(camp.menu.hold.id.is_empty())
	WorldState.items["knives"] = 0
	WorldState.items["hands"] = ""
	WorldState.items["pockets"] = []
	assert_true(Figures.figure(view, "g_cutter").is_visible_in_tree())
	assert_true(Menu.options("g_cutter").is_empty())
	camp.menu.advance(camp.menu.hold._start + 601)
	assert_false(camp.menu.visible)
	assert_eq(camp._service.text, "Действие больше недоступно")
	assert_true(World.queue.is_empty())


func test_moving_target_and_shifted_camera() -> void:
	var cell: Vector2i = WorldState.person_cell("yon")
	WorldState.npcs["yon"]["path"] = [[cell.x, cell.y + 1]]
	WorldState.npcs["yon"]["move_started_step"] = WorldState.step - 2
	WorldState.npcs["yon"]["next_cell_step"] = WorldState.step + 2
	view._update_people()
	camp._camera.position += Vector3(1.5, 0, -1)
	_click(_point("yon"))
	assert_eq(camp.menu.target, "yon")
	assert_true(World.queue.is_empty())
	_key(KEY_ESCAPE)
	camp._service.clear()
	var ground: Vector2i = WorldState.noah_cell() + Vector2i.RIGHT
	assert_true(Grid.is_walkable(ground))
	var point: Vector2 = camp._camera.unproject_position(WorldView.cell_center(ground))
	assert_eq(Figures.person(view, view.pick_at(camp._camera, point)), "")
	_click(point)
	assert_true(camp._service.text.is_empty())
	assert_eq(World.queue, ["move:%d,%d" % [ground.x, ground.y]] as Array[String])


func test_mouse_selects_only_one_command() -> void:
	_click(_point("yon"))
	await get_tree().process_frame
	await get_tree().process_frame
	World.clear_queue()
	var button: Button = camp.menu._list.get_child(1)
	_click(button.get_global_rect().get_center())
	assert_false(camp.menu.visible)
	assert_eq(World.queue.size(), 1)
	assert_true(World.queue[0].begins_with("move:"))
	assert_eq(camp._talk_to, "yon")


func test_pause_explains_menu_and_world_keeps_running_during_choice() -> void:
	assert_string_contains(camp._hud.pause_page._actions.text, "1–5")
	assert_string_contains(camp._hud.pause_page._actions.text, "Щелчок по персонажу")
	assert_false(camp._hud.pause_page._inspect.text.contains("имена"))
	_click(_point("yon"))
	assert_true(camp.menu.visible)
	var step: int = WorldState.step
	World.advance(1)
	assert_eq(WorldState.step, step + 1)
	assert_false(camp._hud.wants_pause())
	assert_true(World.queue.is_empty())


func test_hud_layout_and_menu_on_wide_and_small_screens() -> void:
	for resolution: Vector2i in [Vector2i(1152, 648), Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)]:
		screen.size = resolution
		camp._update_player_view()
		assert_false(camp.bar._gear.get_global_rect().intersects(camp.bar._mode.get_global_rect()))
		assert_false(camp.bar._gear.get_global_rect().intersects(camp._noah_face.get_global_rect()))
		_click(_point("yon"))
		assert_eq(camp.menu.target, "yon")
		assert_true(screen.get_visible_rect().encloses(camp.menu.get_global_rect()))
		assert_false(camp.menu.get_global_rect().has_point(_point("yon")))
		_key(KEY_ESCAPE)


func test_keyboard_reaches_visible_target_and_rechecks_before_command() -> void:
	var fp: String = WorldState.fingerprint()
	for i: int in range(WorldState.npcs.size()):
		_key(KEY_ENTER)
		if camp.menu.target == "yon":
			break
	assert_eq(camp.menu.target, "yon")
	assert_eq(WorldState.fingerprint(), fp)
	assert_true(World.queue.is_empty())
	(view._people["yon"]["node"] as Node3D).hide()
	_key(KEY_1)
	assert_true(World.queue.is_empty())
	assert_false(camp.menu.visible)


func test_click_does_not_redirect_follow_to_nearer_person() -> void:
	var c: Vector2i = WorldState.noah_cell() + Vector2i(-2, 1)
	var other: Dictionary = WorldState.npcs["sivy"]
	other["x"] = c.x
	other["y"] = c.y
	other["path"] = []
	other["out"] = ""
	_position()
	var available: Array[Dictionary] = Actions.available_all()
	assert_true(available.any(func(a: Dictionary) -> bool: return a["id"] == "b:follow:sivy"))
	_click(_point("yon"))
	assert_eq(camp.menu.target, "yon")
	for entry: Dictionary in camp.menu.entries:
		assert_false(str(entry["id"]).begins_with("b:follow:"))
	_key(KEY_4)
	assert_true(World.queue.is_empty())
	assert_true(camp.menu.visible)


func test_sneak_tracks_clear_of_portrait_eye_and_text_after_resize_and_journal() -> void:
	for res: Vector2i in [Vector2i(1152, 648), Vector2i(1920, 1080), Vector2i(1152, 648)]:
		screen.size = res
		await get_tree().process_frame
		camp._update_player_view()
		for level: int in [-1, 0, 1, 2]:
			for sneak: bool in [false, true]:
				camp._eye.set_level(level, sneak)
				camp.bar.refresh("")
				var tracks: Rect2 = camp._eye.tracks_rect()
				assert_eq(tracks.has_area(), sneak)
				if not sneak:
					continue
				tracks.position += camp._eye.global_position
				assert_true(screen.get_visible_rect().encloses(tracks))
				assert_false(tracks.intersects(camp._noah_face.get_global_rect().grow(6)))
				for control: Control in [camp._eye, camp.bar._life, camp.bar._states]:
					assert_false(tracks.intersects(control.get_global_rect().grow(2)))
	WorldState.sneak = true
	_key(KEY_J)
	camp._update_player_view()
	assert_false(camp._eye.is_visible_in_tree())
	_key(KEY_ESCAPE)
	camp._update_player_view()
	assert_true(camp._eye.is_visible_in_tree())
	assert_true(camp._eye.tracks_rect().has_area())
	WorldState.sneak = false
	camp._update_player_view()
	assert_false(camp._eye.tracks_rect().has_area())


## Ряд кнопок (#487): короткие отдают место длинным, вместе — не шире полосы.
func test_long_button_takes_what_short_ones_leave() -> void:
	var script: GDScript = load("res://scenes/exploration/exploration.gd")
	assert_eq(script.button_limit([100.0, 100.0], 300.0), INF, "всё помещается — никого не режем")
	var limit: float = script.button_limit([114.0, 96.0, 121.0, 213.0, 109.0, 200.0], 695.0)
	assert_gt(limit, 695.0 / 6.0, "длинной кнопке — больше равной доли")
	var total: float = 0.0
	for w: float in [114.0, 96.0, 121.0, 213.0, 109.0, 200.0]:
		total += minf(w, limit)
	assert_lte(total, 695.0)
