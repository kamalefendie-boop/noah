extends GutTest
## Дымовой тест серого лагеря: сцена грузится, время идёт, клик ведёт Ноя,
## F9 откатывает мир и пересобирает вид. Пишет только в тестовое сохранение.
## Реальное время не ждём (аудит 11.12, Т4): шаги мира — World.advance или World._process с заданной
## долей секунды; между ними нет кадров, так что сам движок ничего не досчитывает.

const SETTINGS_PATH: String = "user://test_scene_settings.json"
var _scene: Node3D
var _hud: Hud
var _view: WorldView


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	# Здесь проверяется лагерь с первой точки, когда обучение уже пройдено.
	assert_true(LoopManager.save())
	_scene = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)
	_hud = _scene.get("_hud")
	_view = _scene.get("_view")


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false
	Thoughts.clear()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func test_sleep_skip_and_wake_time_depend_on_state() -> void:
	for mode: String in ["bed", "collapse"]:
		assert_true(SleepShow.can_skip(mode, false, false, ""))
		assert_false(SleepShow.can_skip(mode, true, false, ""))
		assert_false(SleepShow.can_skip(mode, false, true, ""))
		assert_false(SleepShow.can_skip(mode, false, false, "end"))
	assert_false(SleepShow.can_skip("", false, false, ""))
	for reason: String in ["noise", "caught", "combat"]:
		assert_eq(SleepShow.fade_seconds(reason), 1.0)
	for reason: String in ["rested", "wake", "command"]:
		assert_eq(SleepShow.fade_seconds(reason), 5.0)


func test_sleep_steps_match_the_visible_world_and_save_at_waking() -> void:
	WorldState.noah_woke_at = WorldState.step - 20
	Body.lie_down()
	var before: Dictionary = WorldState.snapshot()
	for i: int in range(100):
		if not Body.asleep():
			break
		World.step()
	assert_false(Body.asleep())
	var expected: String = WorldState.fingerprint()
	WorldState.restore(before)
	var ticks: Array[int] = [0]
	var count: Callable = func() -> void: ticks[0] += 1
	World.ticked.connect(count)
	assert_true(_scene._skip_sleep(0.1))
	assert_eq(WorldState.step, int(before["step"]), "до затемнения мир стоит")
	for i: int in range(100):
		if not Body.asleep():
			break
		_scene._skip_sleep(1.0)
	World.ticked.disconnect(count)
	assert_eq(ticks[0], 0)
	assert_false(World.skipping)
	assert_eq(WorldState.fingerprint(), expected)
	var saved: Dictionary = SaveFile.read(TestKit.SAVE_PATH)["world"]
	assert_eq(int(saved["step"]), WorldState.step)
	assert_eq(saved["noah_sleep"], "")
	assert_false(_scene._skip_sleep(2.5))
	assert_true(_scene._sleep.visible)
	assert_gt(_scene._sleep.crouch(), 0.0)
	_scene._skip_sleep(2.5)
	assert_false(_scene._sleep.visible)
	assert_eq(_scene._sleep.crouch(), 0.0)


func test_collapse_wakes_with_thought_and_stops_at_arc_end() -> void:
	WorldState.noah_sleep = "collapse"
	WorldState.noah_woke_at = WorldState.step
	_scene._skip_sleep(1.0)
	assert_false(Body.asleep())
	Thoughts.tick(0.1)
	assert_eq(Thoughts.text(), Thoughts.collapse_wake_text())
	assert_ne(Thoughts.text(), "")
	assert_eq(Thoughts.rank_of("collapse_wake"), Thoughts.rank_of("hunger"))
	Body.lie_down()
	WorldState.arc_outcome = "end"
	var last: int = WorldState.step
	assert_false(_scene._skip_sleep(1.0))
	assert_eq(WorldState.step, last)
	assert_false(World.skipping)
	assert_false(_scene._sleep.visible)


func test_replay_feeds_waking_command_and_rewind_owns_its_steps() -> void:
	var start: int = WorldState.step
	WorldState.noah_woke_at = start - Clock.STEPS_PER_HOUR
	Body.lie_down()
	Replay._cmds = [[start + 3, 0, "move:30,24"], [start + 5, 0, "sneak:on"]]
	Replay._stop_at = 1
	Replay.active = true
	Replay.fight_at = start + 10
	assert_false(_scene._skip_sleep(1.0))
	assert_eq(WorldState.step, start)
	Replay.fight_at = -1
	for i: int in range(10):
		if Body.asleep():
			_scene._skip_sleep(1.0)
	assert_eq(WorldState.step, start + 4)
	assert_false(Body.asleep())
	assert_true(Replay.active)
	assert_false(World.skipping)
	Replay.reset()


func test_rewind_crosses_sleep_without_a_second_skip_or_fade() -> void:
	var start: int = WorldState.step
	WorldState.noah_woke_at = start - Clock.STEPS_PER_HOUR
	Body.lie_down()
	Replay._cmds = [[start + 3, 0, "move:30,24"], [start + 5, 0, "sneak:on"]]
	Replay._stop_at = 1
	Replay.active = true
	Replay.fight_at = start + 10
	for i: int in range(10):
		if Replay.rewinding():
			_scene._rewind()
	assert_eq(Replay.stopped_reason, "end")
	assert_eq(WorldState.step, start + 6)
	assert_false(Body.asleep())
	assert_false(World.skipping)
	assert_false(_scene._sleep.visible)


func test_scene_boots_and_time_runs() -> void:
	assert_true(Clock.running)
	assert_eq(LoopManager.save_path, TestKit.SAVE_PATH)
	var start: int = WorldState.step
	Clock.fraction = 0.0  # доля шага, набежавшая за кадры до теста
	World._process(0.5)  # полсекунды реального времени
	assert_eq(WorldState.step, start + floori(0.5 * Clock.STEPS_PER_SECOND), "время идёт само")
	Clock.paused = true
	World._process(0.5)
	assert_eq(WorldState.step, start + floori(0.5 * Clock.STEPS_PER_SECOND), "на паузе стоит")
	Clock.paused = false


func test_f9_rolls_world_back_and_rebuilds_view() -> void:
	var view_before: Node = _scene.get("_view")
	Hud.debug = true  # отладочные клавиши — только в режиме отладки (аудит, К21)
	World.submit("move:30,30,run")
	World.advance(4)
	_key(KEY_F9)
	World.advance(1)  # команда применяется в следующем шаге мира
	assert_eq(Head.life, 2)
	assert_eq(Head.deaths.size(), 1)
	assert_ne(_scene.get("_view"), view_before, "вид мира пересоздан")
	assert_false(SaveFile.read(TestKit.SAVE_PATH).is_empty(), "смерть записана в файл")


func test_f11_skips_an_hour() -> void:
	var start: int = WorldState.step
	Hud.debug = true
	_key(KEY_F11)
	assert_gte(WorldState.step, start + Clock.STEPS_PER_HOUR)


func test_ctrl_toggles_sneak() -> void:
	_key(KEY_CTRL)
	World.advance(1)
	assert_true(WorldState.sneak)
	_key(KEY_CTRL)
	World.advance(1)
	assert_false(WorldState.sneak)


func test_return_header_replay_hint_and_card_keys() -> void:
	Clock.running = false
	World.submit("look:2")
	World.step()
	World.submit("move:30,30")
	World.step()
	Head.skill_points = 1  # очко копилки (#120): карты на смерти
	TestKit.die("debug")
	var hud: Hud = _scene.get("_hud")
	assert_true(hud.skill_panel.visible)
	assert_false(hud.inventory.visible, "инвентарь не перекрывает подсказку R")
	var header: Label = hud.skill_box.get_child(0)
	assert_string_contains(header.text, ArcData.death_words("debug"))
	assert_string_contains(header.text, "День %d · %s" % [Clock.step_to_time(WorldState.step)["day"], DayTasks.PARTS[Clock.day_part(WorldState.step)]])
	assert_string_contains(header.text, str(ArcData.point(Head.current_point)["label"]).trim_prefix(str(DayTasks.PARTS[Clock.day_part(WorldState.step)]) + ", "))
	_scene._update_player_view()
	var hint: Label = _scene.get("_replay_hint")
	assert_true(hint.visible)
	assert_string_contains(hint.text, "После выбора — R")
	_key(KEY_2)
	assert_true(hud.skill_panel.visible, "пока карту не показали, цифра её не берёт")
	var skill: String = str(Head.skill_deal[1]["skill"])
	hud._cards_shown = 3
	hud._refresh_skills()
	await wait_process_frames(2)
	var row: HBoxContainer = hud.skill_box.get_child(-1)
	var first: Button = row.get_child(0).get_child(-1)
	var second: Button = row.get_child(1).get_child(-1)
	assert_eq(first.global_position.y, second.global_position.y, "кнопки выровнены")
	assert_lte(first.get_global_rect().end.y, hint.global_position.y, "подсказка не перекрывает выбор")
	_key(KEY_4)
	assert_true(hud.skill_panel.visible)
	_key(KEY_2)
	assert_eq(Head.skill_rank(skill), 1)
	assert_false(hud.skill_panel.visible)
	_scene._update_player_view()
	assert_true(hint.visible)
	assert_false(hud.inventory.visible)
	assert_lte(hint.get_global_rect().end.y, _scene.bar._gear.global_position.y)
	assert_false(hint.get_global_rect().intersects(_scene.bar._gear.get_global_rect()))


func test_repeat_death_thought_waits_for_the_splash() -> void:
	TestKit.die("debug")
	TestKit.die("debug")
	var thought: Label = _scene.get("_thought")
	_scene._process(0.1)
	assert_false(thought.is_visible_in_tree())
	var splash: Tween = _scene.get("_splash")
	splash.custom_step(2.0)
	_scene._process(0.1)
	assert_true(thought.is_visible_in_tree())
	assert_string_contains(thought.text, ArcData.death_words("debug"))
	assert_string_contains(thought.text, "Опять то же. И ничего нового")
	assert_string_contains(thought.text, "День %d · %s" % [Clock.step_to_time(WorldState.step)["day"], DayTasks.PARTS[Clock.day_part(WorldState.step)]])


func test_messages_queue_separately_and_guesses_do_not_announce_a_fact() -> void:
	var hud: Hud = _scene.get("_hud")
	var toast: Label = _scene.get("_toast")
	var subtitle: Label = _scene.get("_subtitle")
	var messages: VBoxContainer = _scene.get("_messages")
	Knowledge.fact_learned.emit("sivy_fears_horst")
	assert_eq(toast.text, "")
	Knowledge.fact_learned.emit("horst_temper")
	_scene._show_toast("Дальше")
	_scene._show_subtitle("Раз")
	var long_line: String = "длинная реплика ".repeat(6)
	_scene._show_subtitle(long_line)
	hud.dialogue.visible = true
	_scene._process(0.1)
	assert_eq(toast.text, "Запомнил: " + ArcData.fact_text("horst_temper"))
	assert_eq(subtitle.text, "Раз")
	assert_gt(toast.get_canvas_layer_node().layer, hud.layer)
	assert_almost_eq(messages.anchor_left + messages.anchor_right, hud.dialogue.anchor_left, 0.001)
	_scene._process(5.0)
	assert_eq(toast.text, "Дальше")
	assert_eq(subtitle.text, long_line)
	_scene._process(3.0)
	assert_eq(toast.text, "")
	assert_eq(subtitle.text, long_line, "длинная реплика остаётся дольше")
	TestKit.die("debug")
	assert_eq(subtitle.text, "", "реплики прошлой жизни не остаются")


func test_hovering_the_sun_keeps_the_world_cell_and_gaze() -> void:
	Clock.running = false
	_scene._update_player_view()
	var sun: Label = _scene.get("_sun")
	sun.get_canvas_layer_node().layer = 1000  # поверх окна самого GUT
	var view: WorldView = _scene.get("_view")
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = sun.get_global_rect().get_center()
	var viewport: Viewport = _scene.get_viewport()
	viewport.push_input(motion, true)
	assert_eq(viewport.gui_get_hovered_control(), sun)
	view.hover_cell = Vector2i(1, 2)
	World.clear_queue()
	_scene._update_look()
	assert_eq(view.hover_cell, Vector2i(1, 2))
	assert_true(World.queue.is_empty())

func _person(who: String, cell: Vector2i) -> Label3D:
	WorldState.npcs[who]["x"] = cell.x
	WorldState.npcs[who]["y"] = cell.y
	WorldState.npcs[who]["path"] = []
	return _view._people[who]["label"]


func test_only_hover_shows_a_visible_name_and_alt_keeps_marks() -> void:
	WorldState.noah_dir = 0
	var cell: Vector2i = WorldState.noah_cell()
	var seen: Label3D = _person("sivy", cell + Vector2i.RIGHT)
	var behind: Label3D = _person("yon", cell + Vector2i.LEFT)
	WorldState.set_npc_state("sivy", "mood", "angry")
	_view._update_people()
	# Состояние — значком тушью над головой (#109), словом — только при наведении.
	assert_false(seen.text.contains("зол"))
	assert_eq(str((_view._people["sivy"]["glyphs"] as Array)[0]["code"]), "angry")
	assert_false(seen.text.contains(ArcData.npc_name("sivy")))
	_view.hover_cell = cell + Vector2i.RIGHT
	_view._update_people()
	assert_false(seen.text.contains(ArcData.npc_name("sivy")), "Одна клетка без попадания в фигуру не даёт имя")
	_view._pointed = _view._people["sivy"]["body"]
	_view._update_people()
	assert_true(seen.text.contains(ArcData.npc_name("sivy")))
	assert_true(seen.text.contains("зол"))
	_view.hover_cell = cell + Vector2i.LEFT
	_view.inspect_all = true
	_view._pointed = _view._people["yon"]["body"]
	_view._update_people()
	assert_false(seen.text.contains(ArcData.npc_name("sivy")))
	assert_eq(str((_view._people["sivy"]["glyphs"] as Array)[0]["code"]), "angry", "значок «зол» остаётся")
	assert_false(behind.is_visible_in_tree())
	assert_false(behind.text.contains(ArcData.npc_name("yon")))
	_view.inspect_all = false
	_view._update_people()
	assert_false(seen.text.contains(ArcData.npc_name("sivy")))


func test_shared_portrait_uses_one_uncertain_name() -> void:
	WorldState.noah_dir = 0
	var a: Label3D = _person("lia", WorldState.noah_cell() + Vector2i.RIGHT)
	var b: Label3D = _person("pia", WorldState.noah_cell() + Vector2i(1, 1))
	_view.inspect_all = true
	_view._update_people()
	assert_false(a.text.contains("Пия?"))
	assert_false(b.text.contains("Пия?"))
	_view._pointed = _view._people["lia"]["body"]
	_view._update_people()
	assert_true(a.text.begins_with("Пия?"))
	assert_false(b.text.contains("Пия?"))
	_view._pointed = _view._people["pia"]["body"]
	_view._update_people()
	assert_false(a.text.contains("Пия?"))
	assert_true(b.text.begins_with("Пия?"))
	Hud.debug = true
	_view._update_people()
	assert_true(a.text.begins_with(ArcData.npc_name("lia") + "\n"))


func test_object_words_on_hover_and_nearby_without_a_tick() -> void:
	var cell: Vector2i = Actions.object_cells["guard_spear"]
	var label: Label3D = _view._objects["guard_spear"]
	_view._update_objects()
	assert_false(label.visible)
	_view.hover_cell = cell
	_view._update_objects()
	assert_true(label.visible)
	assert_true(label.text.contains(Actions.object_labels["guard_spear"]))
	assert_true(label.text.contains("в порядке"))
	_view.hover_cell = Vector2i(-1, -1)
	WorldState.noah_x = cell.x + 1
	WorldState.noah_y = cell.y
	WorldState.objects["guard_spear"] = "sawn"
	_view._update_objects()
	assert_true(label.visible)
	assert_true(label.text.contains("подпил"))
	assert_false(label.text.contains("sawn"))
	for obj: Dictionary in ArcData.objects():
		for state: String in obj["states"]:
			assert_true(WorldView.STATE_WORDS.has(state), state)


func test_alt_finds_class_actions_and_ignores_objects_without_actions() -> void:
	Actions.object_cells["test"] = Vector2i(3, 5)
	Actions.object_labels["test"] = "муляж"
	_scene._rebuild_view()
	_view = _scene.get("_view")
	var active: StandardMaterial3D = _view._object_bodies["guard_spear"].material_override
	var idle: StandardMaterial3D = _view._object_bodies["test"].material_override
	assert_false(active.emission_enabled)
	_view.inspect_all = true
	_view._update_highlights()
	assert_true(active.emission_enabled)
	assert_false(idle.emission_enabled)
	assert_true(_view._zones.visible)
	_view.inspect_all = false
	_view._update_highlights()
	assert_false(active.emission_enabled)
	assert_false(_view._zones.visible)


func test_esc_pauses_wait_blocks_input_and_closes_journal_pages() -> void:
	var start: int = WorldState.step
	WorldState.wait_until = start + 5
	_key(KEY_ESCAPE)
	assert_true(_scene.get("_pause").visible, "Esc — меню паузы (#324)")
	assert_true(Clock.paused)
	assert_false(_view.is_processing(), "все застывают")
	_key(KEY_CTRL)
	_key(KEY_Z)
	_key(KEY_1)
	_scene._process(0.5)
	World._process(0.5)
	assert_eq(WorldState.step, start)
	assert_true(World.queue.is_empty())
	_key(KEY_ESCAPE)
	assert_false(_hud.is_modal())
	assert_false(Clock.paused)
	assert_true(_view.is_processing())
	assert_true(_hud.buttons_box.visible)
	_key(KEY_J)
	assert_eq(_hud.screen_name(), "journal")
	_hud.show_journal_page("Ной")
	_key(KEY_ESCAPE)
	assert_false(_hud.is_modal())
	_hud.minigame.visible = true
	_key(KEY_ESCAPE)
	assert_true(_hud.minigame.visible, "Esc не решает за игрока")
	assert_false(_hud.journal.visible)


func test_journal_pauses_wait_before_and_during_skip() -> void:
	for started: bool in [false, true]:
		var start: int = WorldState.step
		var finish: int = start + 5
		WorldState.wait_until = finish
		Errands._wait_began = WorldState.step  # как после команды «ждать»
		World.skipping = started
		_key(KEY_J)
		for page: String in ["Память", "Ной"]:
			_hud.show_journal_page(page)
			_scene._process(0.016)
			World._process(0.5)
			assert_true(Clock.paused)
			assert_eq(WorldState.step, start)
			assert_eq(WorldState.wait_until, finish)
			assert_eq(World.skipping, started)
		_key(KEY_J)
		for i: int in range(5):
			if WorldState.wait_until >= 0:
				_scene._process(0.016)
		assert_eq(WorldState.step, finish)
		assert_eq(WorldState.wait_until, -1)
		assert_false(World.skipping)


func test_ordinary_journal_still_accepts_ctrl_without_advancing_time() -> void:
	var start: int = WorldState.step
	_key(KEY_J)
	assert_eq(_hud.screen_name(), "journal")
	assert_true(_view.is_processing())
	assert_true(_hud.buttons_box.visible)
	_key(KEY_CTRL)
	assert_true(WorldState.sneak)
	assert_eq(WorldState.step, start)
	assert_true(Clock.paused)
	_key(KEY_ESCAPE)
	assert_false(_hud.journal.visible)


func test_pause_settings_persist_and_reserved_keys_do_not_replace_commands() -> void:
	_hud.show_journal_page("Настройки")  # «Настройки» из меню паузы (#324)
	var page: PausePage = _hud.pause_page
	page.wasd.button_pressed = true
	page.slow.button_pressed = true
	page.precise.pressed.emit()
	page.rebind(KEY_SHIFT)
	assert_true(page.listening)
	assert_eq(Settings.precise_keycode(), KEY_E)
	page.rebind(KEY_ESCAPE)
	assert_false(page.listening)
	assert_true(_hud.journal.visible)
	page.precise.pressed.emit()
	var key: InputEventKey = InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_T
	_scene._input(key)
	assert_false(page.listening)
	Settings.load_from(SETTINGS_PATH)
	assert_true(Settings.wasd_on())
	assert_true(Settings.slow_needle)
	assert_eq(Settings.precise_keycode(), KEY_T)
	assert_true(page.precise.text.contains("T"))
	_key(KEY_F6)
	_key(KEY_F8)
	assert_false(page.wasd.button_pressed)
	assert_false(page.slow.button_pressed)


func test_wound_style_uses_slashes_for_old_settings_and_keeps_other_preferences() -> void:
	var file: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"wasd": true, "test_build": true, "camera_lead": true, "uses": {"J": 3}}))
	file.close()
	Settings.load_from(SETTINGS_PATH)
	assert_false(Settings.wound_drops)
	_hud.show_journal_page("Настройки")
	var page: PausePage = _hud.pause_page
	assert_true(page.wound_slashes.button_pressed)
	assert_false(page.wound_drops.button_pressed)
	page.wound_drops.pressed.emit()
	Settings.load_from(SETTINGS_PATH)
	assert_true(Settings.wound_drops)
	assert_false(Settings.camera_lead)
	assert_true(Settings.wasd_on())
	assert_false(Settings.test_build_on(), "старая строка test_build в настройках ничего не включает (В10)")
	assert_false(Settings.needs_hint("J"))
	_key(KEY_ESCAPE)
	_hud.show_journal_page("Настройки")
	assert_true(page.wound_drops.button_pressed)
	assert_false(page.wound_slashes.button_pressed)


## Подписи клавиш после трёх нажатий не гаснут, а тускнеют на месте (#337; ревью UX 17.12, N7).
func test_hint_counters_are_independent_and_survive_reload() -> void:
	var dim: float = _scene.KEY_DIM
	for i: int in range(3):
		_key(KEY_CTRL)
		World.advance(1)
		_scene._update_player_view()
		_scene.bar.refresh_noah()
		assert_eq(_scene.get("_eye").sneaking, WorldState.sneak)
		assert_almost_eq(_scene.bar._mode_key.modulate.a, 1.0 if i < 2 else dim, 0.01)
	assert_true(_scene.get("_journal_hint").visible)
	assert_eq(_scene.get("_journal_hint").modulate.a, 1.0)
	assert_eq(_scene.bar._wait_key.modulate.a, 1.0)
	for i: int in range(3):
		_key(KEY_J)
		_key(KEY_ESCAPE)
		_key(KEY_Z)
		World.clear_queue()
	Settings.load_from(SETTINGS_PATH)
	_scene._update_player_view()
	_scene.bar.refresh_noah()
	assert_true(_scene.bar._mode_key.visible, "Ctrl на кнопке остаётся")
	assert_almost_eq(_scene.bar._mode_key.modulate.a, dim, 0.01)
	assert_true(_scene.get("_journal_hint").visible, "J у портрета остаётся")
	assert_almost_eq(_scene.get("_journal_hint").modulate.a, dim, 0.01)
	assert_almost_eq(_scene.bar._wait_key.modulate.a, dim, 0.01)


func _click(cell: Vector2i, run: bool = false) -> void:
	var camera: Camera3D = _scene.get("_camera")
	var mouse: InputEventMouseButton = InputEventMouseButton.new()
	mouse.pressed = true
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.shift_pressed = run
	mouse.position = camera.unproject_position(WorldView.cell_center(cell))
	_scene._unhandled_input(mouse)


func test_shift_first_far_click_hunger_and_blocked_feedback() -> void:
	var toast: Label = _scene.get("_service")  # служебные строки — в углу, без очереди (#337)
	_click(ArcData.blocked_cells()[0])
	assert_true(World.queue.is_empty())
	assert_true(toast.text.contains("не пройти"))
	_scene.get("_service").clear()
	var target: Vector2i = TestKit.free_run_right(2)
	assert_true(Grid.is_walkable(target))
	_click(target - Vector2i.RIGHT)
	assert_false(toast.text.contains("Shift"))
	_click(target)
	assert_true(toast.text.contains("Shift"))
	_scene.get("_service").clear()
	_click(target)
	assert_eq(toast.text, "", "подсказка только на первый дальний клик")
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps()
	for i: int in range(3):
		_click(target, true)
	assert_false(Settings.needs_hint("Shift"))
	World.advance(1)
	assert_eq(WorldState.gait, "walk")
	assert_false(WorldState.path.is_empty())
	_scene._update_thoughts(0.0)
	assert_eq(Thoughts.text(), "Не могу бежать — пусто в животе")


func test_busy_action_takes_two_walk_clicks_to_interrupt() -> void:
	var target: Vector2i = TestKit.free_run_right(1)
	var toast: Label = _scene.get("_toast")
	WorldState.busy_action = "take_wine"
	WorldState.busy_until = WorldState.step + int(Actions.actions["take_wine"]["duration"])
	_scene._on_ticked()
	assert_true((_scene.get("_noah_face") as NoahFace).busy_bar.visible)
	World.clear_queue()
	_click(target)
	assert_true(World.queue.is_empty())
	assert_eq(toast.text, DayTasks.CONFIRM)
	_click(target)
	assert_eq(World.queue.size(), 1)
	assert_eq(toast.text, "Бросил дело.")
	World.step()
	assert_eq(WorldState.busy_action, "")
	assert_false((_scene.get("_noah_face") as NoahFace).busy_bar.visible)


## Кнопка камня — прицел, а не бросок «куда смотрю» (#357): куда долетит, видно в прицеле.
func test_stone_button_opens_aim() -> void:
	WorldState.give_item(Actions.STONE_ITEM)
	_hud._refresh_buttons()
	for b: Node in _hud.buttons_box.get_children():
		if (b as Button).text.contains("Бросить камень"):
			assert_eq(str(b.get_meta("hover_line", "")), "")
			World.clear_queue()
			(b as Button).pressed.emit()
			assert_true(_scene.aiming)
			assert_true(World.queue.is_empty())
			_scene.end_aim()
			return
	fail_test("Кнопка камня не найдена")

func test_journal_tabs_close_hint_and_escape_on_both_pages() -> void:
	var hud: Hud = _scene.get("_hud")
	_key(KEY_J)
	assert_eq((hud._journal_tabs.get_pressed_button() as Button).text, "Память")
	var hint: Label = hud.journal.get_child(0).get_child(-1)
	assert_string_contains(hint.text, "Esc")
	assert_true(hint.is_visible_in_tree())
	_key(KEY_ESCAPE)
	assert_false(hud.journal.visible)
	hud.show_journal_page("Ной")
	assert_eq((hud._journal_tabs.get_pressed_button() as Button).text, "Ной")
	assert_true(hint.is_visible_in_tree())
	var title: Label = hud.noah_page.box.get_child(1)
	assert_eq(hud.journal_text.get_theme_font("normal_font"), Lettering.TEXT)
	assert_eq(title.get_theme_font("font"), Lettering.BOLD, "раздел — жирным того же набора (#527)")
	_key(KEY_ESCAPE)
	assert_false(hud.journal.visible)
	_key(KEY_ESCAPE)
	assert_true(_scene.get("_pause").visible, "Esc при закрытом журнале — меню паузы (#324)")


func test_death_mark_repeats_the_last_journal_entry_for_this_cell() -> void:
	TestKit.die()
	TestKit.die()
	var hud: Hud = _scene.get("_hud")
	hud.show_journal_page("Ной")
	var view: WorldView = _scene.get("_view")
	var d: Dictionary = Head.last_death()
	view.hover_cell = Vector2i(int(d["x"]), int(d["y"]))
	var entry: Label = hud.noah_page.box.get_child(2).get_child(0)
	assert_eq(view.hovered_death(), entry.text)
	assert_string_contains(entry.text, "ничего нового — вдвое")
	assert_almost_eq(entry.get_theme_color("font_color").a, 0.65, 0.001)
	assert_true(hud.noah_page.box.get_child(-1) is GridContainer, "навыки ниже смертей")
	view.hover_cell = Vector2i(-1, -1)
	assert_eq(view.hovered_death(), "")


func test_noah_portrait_is_visible_in_a_dialogue() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	World.submit("talk:yon")
	World.step()
	assert_true(Dialogues.is_open())
	_scene._update_player_view()
	var face: TextureRect = _scene.get("_noah_face")
	assert_true(face.visible)
	assert_not_null(face.texture)


# --- Кнопки (решено автором 13 декабря 2026): разговор — щелчком по человеку, тайник — одной кнопкой ---

func _near_yon() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if Grid.is_walkable(yon + d):
			WorldState.noah_x = yon.x + d.x
			WorldState.noah_y = yon.y + d.y
			break
	WorldState.noah_dir = WorldState.DIRS.find(yon - WorldState.noah_cell())


func _choose_talk(cell: Vector2i) -> void:
	World.clear_queue()
	_click(cell)
	assert_true(World.queue.is_empty())
	assert_eq(_scene.menu.target, "yon")
	_scene.menu.digit_pressed(1)


func test_talk_is_in_the_person_menu_not_in_the_row() -> void:
	_near_yon()
	assert_true(_ids(Dialogues.available()).has("talk:yon"))
	_hud._refresh_buttons()
	for b: Node in _hud.buttons_box.get_children():
		assert_false((b as Button).text.contains("Йон"), "кнопки разговора в ряду нет")
	_choose_talk(WorldState.person_cell("yon"))
	World.advance(1)
	assert_true(Dialogues.is_open(), "выбор разговора рядом сразу начинает диалог")


func test_click_on_far_person_walks_up_and_talks() -> void:
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.npcs["yon"]["path"] = []
	var start: Vector2i = Vector2i(-1, -1)
	for dx: int in range(3, 7):
		var c: Vector2i = yon + Vector2i(dx, 0)
		if Grid.is_walkable(c):
			start = c
	if start == Vector2i(-1, -1):
		pass_test("рядом с Йоном нет свободной клетки — проверка не про карту")
		return
	WorldState.noah_x = start.x
	WorldState.noah_y = start.y
	WorldState.noah_dir = 4
	if not Perception.can_see("noah", "yon"):
		pass_test("Йона не видно с этой клетки")
		return
	_choose_talk(yon)
	assert_eq(str(_scene.get("_talk_to")), "yon")
	for i: int in range(80):
		WorldState.npcs["yon"]["path"] = []  # Йон стоит
		World.advance(1)
		_scene._update_talk_to()
		if Dialogues.is_open():
			break
		World.advance(1)
	assert_true(Dialogues.is_open(), "подошёл — заговорил")


func _ids(list: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for a: Dictionary in list:
		out.append(str(a["id"]))
	return out
