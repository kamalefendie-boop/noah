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
	var title: Label = hud._noah_box.get_child(1)
	assert_eq(hud.journal_text.get_theme_font("normal_font"), title.get_theme_font("font"))
	_key(KEY_ESCAPE)
	assert_false(hud.journal.visible)
	_key(KEY_ESCAPE)
	assert_false(hud.journal.visible, "Esc не открывает журнал")


func test_death_mark_repeats_the_last_journal_entry_for_this_cell() -> void:
	TestKit.die()
	TestKit.die()
	var hud: Hud = _scene.get("_hud")
	hud.show_journal_page("Ной")
	var view: WorldView = _scene.get("_view")
	var d: Dictionary = Head.last_death()
	view.hover_cell = Vector2i(int(d["x"]), int(d["y"]))
	var entry: Label = hud._noah_box.get_child(2).get_child(0)
	assert_eq(view.hovered_death(), entry.text)
	assert_string_contains(entry.text, "ничего нового — вдвое")
	assert_almost_eq(entry.get_theme_color("font_color").a, 0.65, 0.001)
	assert_true(hud._noah_box.get_child(-1) is GridContainer, "навыки ниже смертей")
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
