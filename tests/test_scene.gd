extends GutTest
## Дымовой тест серого лагеря: сцена грузится, время идёт, клик ведёт Ноя,
## F9 откатывает мир и пересобирает вид. Пишет только в тестовое сохранение.
## Реальное время не ждём (аудит 11.12, Т4): шаги мира — Clock.advance или Clock._process с заданной
## долей секунды; между ними нет кадров, так что сам движок ничего не досчитывает.

var _scene: Node3D


func before_each() -> void:
	TestKit.reset()
	_scene = (load("res://scenes/camp.tscn") as PackedScene).instantiate()
	add_child_autofree(_scene)


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false


func _key(code: Key) -> void:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	_scene._unhandled_input(ev)


func test_scene_boots_and_time_runs() -> void:
	assert_true(Clock.running)
	assert_eq(LoopManager.save_path, TestKit.SAVE_PATH)
	var start: int = WorldState.step
	Clock.fraction = 0.0  # доля шага, набежавшая за кадры до теста
	Clock._process(0.5)  # полсекунды реального времени
	assert_eq(WorldState.step, start + floori(0.5 * Clock.STEPS_PER_SECOND), "время идёт само")
	Clock.paused = true
	Clock._process(0.5)
	assert_eq(WorldState.step, start + floori(0.5 * Clock.STEPS_PER_SECOND), "на паузе стоит")
	Clock.paused = false


func test_f9_rolls_world_back_and_rebuilds_view() -> void:
	var view_before: Node = _scene.get("_view")
	Hud.debug = true  # отладочные клавиши — только в режиме отладки (аудит, К21)
	World.submit("move:30,30,run")
	Clock.advance(4)
	_key(KEY_F9)
	Clock.advance(1)  # команда применяется в следующем шаге мира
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
	Clock.advance(1)
	assert_true(WorldState.sneak)
	_key(KEY_CTRL)
	Clock.advance(1)
	assert_false(WorldState.sneak)


func test_return_header_replay_hint_and_card_keys() -> void:
	Clock.running = false
	World.submit("look:2")
	World.step()
	World.submit("move:30,30")
	World.step()
	Knowledge.learn("horst_temper")
	TestKit.die("debug")
	var hud: Hud = _scene.get("_hud")
	assert_true(hud.skill_panel.visible)
	assert_false(hud.inventory.visible, "инвентарь не перекрывает подсказку R")
	var header: Label = hud.skill_box.get_child(0)
	assert_string_contains(header.text, ArcData.death_words("debug"))
	assert_string_contains(header.text, _scene._time_words())
	assert_string_contains(header.text, str(ArcData.point(Head.current_point)["label"]))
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
	assert_lte(hud.inventory.get_global_rect().end.y, hint.global_position.y)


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
	assert_string_contains(thought.text, _scene._time_words())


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
