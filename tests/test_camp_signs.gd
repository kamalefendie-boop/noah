extends GutTest
## Знаки мирного лагеря на малом и большом экране.
const Camp = preload("res://scenes/exploration/exploration.gd")
const SIZES: Array[Vector2i] = [Vector2i(1152, 648), Vector2i(1920, 1080)]

var _camp: Camp
var _screen: SubViewport


func before_each() -> void:
	TestKit.reset()
	Thoughts.clear()
	Settings.load_from("user://camp_signs_settings.json")
	assert_true(LoopManager.save())
	_screen = SubViewport.new()
	_screen.size = SIZES[0]
	_screen.own_world_3d = true
	add_child_autofree(_screen)
	_camp = (load("res://scenes/main.tscn") as PackedScene).instantiate() as Camp
	_screen.add_child(_camp)
	Clock.running = false
	World.step()
	_camp.set_process(false)
	_camp._update_player_view()


func after_each() -> void:
	await wait_process_frames(2)
	Clock.running = false
	LoopManager.booted = false
	Settings.load_from(TestKit.SETTINGS)
	Thoughts.clear()


func test_errand_and_direction_share_flag_and_disappear_together() -> void:
	_camp._camera.h_offset = 30.0
	_camp._update_edge_people()
	var flag: EdgeMarks = _camp.bar._caption.get_child(0) as EdgeMarks
	assert_true(flag.is_visible_in_tree())
	assert_eq(flag.marks[0]["mark"], "⚑")
	assert_true(_camp._edge_people.marks.any(func(m: Dictionary) -> bool:
		return m["edge"] and m["mark"] == flag.marks[0]["mark"]))
	WorldState.errand = {}
	_camp._on_ticked()
	_camp._update_player_view()
	_camp._update_edge_people()
	assert_false(flag.is_visible_in_tree())
	assert_eq(_camp._errand_label.text, "")
	assert_eq(_camp._errand_label.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_true(_camp._edge_people.marks.all(func(m: Dictionary) -> bool: return m["mark"] != "⚑"))


func test_long_errand_leaves_center_free_and_keeps_destination() -> void:
	var task: Label = _camp._errand_label
	var destination: String = task.tooltip_text
	var words: String = "Отнести записку и дождаться ответа. ".repeat(8).strip_edges()
	for resolution: Vector2i in SIZES:
		_screen.size = resolution
		_camp._on_ticked()
		task.text = "Поручение: " + words
		_camp._update_player_view()
		await wait_process_frames(2)
		assert_eq(task.text, words)
		assert_true(task.get_visible_line_count() <= 3)
		assert_string_contains(task.tooltip_text, destination)
		assert_string_contains(task.tooltip_text, words)
		assert_true(task.get_global_rect().end.y < resolution.y * 0.25)
		assert_false(task.get_global_rect().intersects(_camp._sun.get_global_rect()))


## «Подождать» — кнопкой рядом с «Красться», с клавишей Z на ней (#337); нельзя ждать — кнопки нет.
func test_wait_button_only_when_available() -> void:
	var bar: Camp.Bar = _camp.bar
	var button: Button = bar.wait_button
	for resolution: Vector2i in SIZES:
		_screen.size = resolution
		WorldState.auto_errand = false
		_camp._update_player_view()
		bar.refresh_noah()
		await wait_process_frames(1)
		assert_true(button.is_visible_in_tree())
		assert_eq(button.text, "", "на кнопке знак")
		assert_string_contains(button.tooltip_text, Camp.Bar.wait_words(WorldState.step))
		assert_eq(bar._wait_badge.texture, UiSigns.tex(Camp.Bar.wait_sign(WorldState.step)))
		assert_eq(bar._wait_key.text, "Z")
		assert_true(_screen.get_visible_rect().encloses(button.get_global_rect()))
		assert_false(button.get_global_rect().intersects(bar._mode.get_global_rect()))
		assert_false(button.get_global_rect().intersects(bar._gear.get_global_rect()))
		WorldState.auto_errand = true
		_camp._update_player_view()
		bar.refresh_noah()
		assert_false(button.is_visible_in_tree())
		assert_true(_camp._sun.is_visible_in_tree())
	WorldState.auto_errand = false
	bar.refresh_noah()
	World.clear_queue()
	button.pressed.emit()
	assert_eq(World.queue.size(), 1, "кнопка шлёт ту же команду, что Z")


## Вещи — картинками, название — в подсказке; число ножей — на знаке ножа (#581).
func test_gear_signs_keep_names_and_count() -> void:
	var bar: Camp.Bar = _camp.bar
	WorldState.items = {"hands": "", "pockets": [], "knives": 0}
	_camp._update_player_view()
	assert_eq(_tips(bar._gear), ["Ножей нет", "Руки свободны", "Карманы пусты"] as Array[String])
	WorldState.items = {"hands": "wine_jug", "pockets": ["smoke_pot", "sleep_herbs", "laxative_herbs"], "knives": 2}
	var before: String = WorldState.fingerprint()
	for resolution: Vector2i in SIZES:
		_screen.size = resolution
		_camp._update_player_view()
		await wait_process_frames(2)
		assert_eq(_tips(bar._gear), ["Ножи: 2", ArcData.item_name("wine_jug"), "дымовой горшок", "сонная трава",
				"слабительная трава"] as Array[String])
		assert_true(_screen.get_visible_rect().encloses(bar._gear.get_global_rect()))
		for other: Control in [_camp._noah_face, bar._life, bar._states, bar._mode, bar.wait_button]:
			assert_false(bar._gear.get_global_rect().intersects(other.get_global_rect()), str(resolution))
	assert_eq(WorldState.fingerprint(), before)


func _tips(row: Control) -> Array[String]:
	var out: Array[String] = []
	for c: Control in row.get_children():
		if c is PanelContainer:
			out.append(c.tooltip_text)
	return out


## Срочное состояние — значком у портрета, словами — в подсказке, при любом размере текста.
func test_urgent_state_is_a_sign_with_words_in_tooltip() -> void:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_poison = WorldState.step + 120
	var bar: Camp.Bar = _camp.bar
	for resolution: Vector2i in SIZES:
		_screen.size = resolution
		_camp._update_player_view()
		await wait_process_frames(2)
		var first: TextureRect = bar._states.get_child(0)
		assert_eq(first.texture, UiSigns.tex("poison"))
		assert_eq(first.tooltip_text, "Рана отравлена")
		assert_false(bar._states.get_global_rect().intersects(bar._gear.get_global_rect()))
		assert_true(_screen.get_visible_rect().encloses(bar._states.get_global_rect()))
	WorldState.noah_poison = 0
	_camp._update_player_view()
	for icon: TextureRect in bar._states.get_children():
		assert_ne(icon.texture, UiSigns.tex("poison"))


func test_reserved_keys_and_text_persistence() -> void:
	var before: String = Settings.precise_key
	for code: Key in [KEY_5, KEY_HOME]:
		_camp._hud.pause_page.rebind(code)
		assert_eq(Settings.precise_key, before)
		assert_string_contains(_camp._hud.pause_page.precise.text, "Занято")
	Settings.text_percent = 130
	Settings.save()
	Settings.load_from("user://camp_signs_settings.json")
	assert_eq(Settings.reading_size(20), 26)
	Settings.text_percent = 100
	Settings.save()


func test_pause_return_does_not_skip_phase() -> void:
	var previous: int = _camp._show.phase
	_camp._pause_return(true)
	assert_false(_camp._show.is_processing())
	assert_true(_camp._pause_tag.visible)
	_camp._pause_return(false)
	assert_true(_camp._show.is_processing())
	assert_eq(_camp._show.phase, previous)
