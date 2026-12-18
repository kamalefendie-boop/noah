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
		assert_eq(button.text, "Подождать")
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


func test_separate_gear_columns_keep_names_and_count() -> void:
	var bar: Camp.Bar = _camp.bar
	WorldState.items = {"hands": "", "pockets": [], "knives": 0}
	_camp._update_player_view()
	assert_eq(bar._hands.text, "Свободны")
	assert_eq(bar._pockets.text, "Пусто")
	assert_eq(bar._knives.text, "0")
	WorldState.items = {"hands": "wine_jug", "pockets": ["file", "coins"], "knives": 2}
	_camp._update_player_view()
	assert_eq(bar._hands.text, ArcData.item_name("wine_jug"))
	assert_eq(bar._pockets.text, "напильник, монеты")
	var long_name: String = "очень длинное название вещи в руках"
	WorldState.items["hands"] = long_name
	WorldState.items["pockets"] = ["smoke_pot", "sleep_herbs", "laxative_herbs"]
	var before: String = WorldState.fingerprint()
	for resolution: Vector2i in SIZES:
		_screen.size = resolution
		_camp._update_player_view()
		await wait_process_frames(2)
		assert_eq(bar._hands.tooltip_text, long_name)
		assert_eq(bar._pockets.tooltip_text, "дымовой горшок, сонная трава, слабительная трава")
		assert_eq(bar._knives.text, "2")
		var left: Rect2 = _camp._noah_face.get_global_rect()
		var names: Array[String] = ["Руки", "Карманы", "Ножи"]
		for value: Label in [bar._hands, bar._pockets, bar._knives]:
			var heading: Label = value.get_parent().get_child(0)
			assert_eq(heading.text, names.pop_front())
			assert_true(value.clip_text)
			assert_false(heading.get_global_rect().intersects(value.get_global_rect()))
			assert_false(left.intersects(value.get_global_rect()))
			assert_true(bar._gear.get_global_rect().encloses(value.get_global_rect()))
			left = value.get_global_rect()
		assert_false(left.intersects(bar._mode.get_global_rect()))
	assert_eq(WorldState.fingerprint(), before)
