extends GutTest
## Отыгрыш автора 23.12.2026, часть 1 (#503): экран и управление.
const Menu = preload("res://scenes/exploration/person_menu.gd")
const Targets = preload("res://scenes/interactions/targets.gd")


func before_each() -> void:
	TestKit.reset()
	Settings.camera_lead = false


func after_each() -> void:
	Settings.camera_lead = false


func test_loading_words_stay_inside_the_screen() -> void:
	var fade: ScreenFade = ScreenFade.new()
	add_child_autofree(fade)
	fade._label.text = "Загрузка…\n\n" + "Очень длинная строка правила сохранения. ".repeat(4)
	await wait_process_frames(2)
	assert_true(fade._shade.get_global_rect().encloses(fade._label.get_global_rect()))
	assert_eq(fade._label.get_global_rect().get_center().round(), fade._shade.get_global_rect().get_center().round())


func test_camera_lead_is_off_even_for_old_settings() -> void:
	var path: String = "user://test_playtest_1223.json"
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify({"camera_lead": true}))
	file.close()
	Settings.load_from(path)
	assert_false(Settings.camera_lead, "прежнее «включено» стояло само")
	DirAccess.remove_absolute(path)


func test_new_talk_starts_clean() -> void:
	LoopManager.new_game(5)
	var view: DialogueView = DialogueView.new(ThemeDB.fallback_font)
	add_child_autofree(view)
	view.history.append("старое")
	Dialogues.closed.emit()
	assert_eq(view.history, ["старое"], "пока новый разговор не начат, строки целы")
	view._append_node()
	assert_eq(view.history, [])
	view.history.append("этот разговор")
	view._append_node()
	assert_eq(view.history, ["этот разговор"], "внутри разговора история копится")


func test_menu_keeps_its_side_while_open() -> void:
	var menu: Menu = Menu.new()
	add_child_autofree(menu)
	menu.size = Vector2(220, 160)
	var bounds: Vector2 = Vector2(1280, 720)
	var at: Vector2 = Vector2(600, 360)
	menu.pin(at, bounds, 43)
	var first: Vector2 = menu.position
	var busy: Array[Rect2] = [Rect2(first, menu.size)]
	menu.pin(at, bounds, 43, busy)
	assert_eq(menu.position, first, "подпись под мышью панель не сдвигает")
	menu.pin(at + Vector2(20, 0), bounds, 43, busy)
	assert_eq(menu.position, first + Vector2(20, 0), "панель едет только вместе с человеком")
	menu.close()
	menu.pin(at, bounds, 43, busy)
	assert_ne(menu.position, first, "заново открытая панель выбирает свободное место")


func test_zone_card_has_no_place_name() -> void:
	LoopManager.new_game(5)
	var targets: Targets = Targets.new()
	targets.refresh_commands()
	var seen: int = 0
	for key: String in targets.ids:
		if key.begins_with("zone:"):
			seen += 1
			assert_eq(targets.describe(key, true).title, "", key)
	assert_gt(seen, 0)


func test_tutorial_camera_waits_for_the_player() -> void:
	var shot: PrologueView = PrologueView.new()
	var here: Vector2i = Vector2i(5, 5)
	shot.propose({"cell": Vector2i(20, 5), "seconds": 2.0, "light": "", "button": ""}, here)
	assert_false(shot.showing())
	assert_true(shot.offered())
	assert_eq(shot.frame(Vector3.ZERO, 5.0), Vector3.ZERO)
	shot.go()
	assert_true(shot.showing())
	assert_ne(shot.frame(Vector3.ZERO, PrologueView.TRAVEL), Vector3.ZERO)
	shot.frame(Vector3.ZERO, 10.0)
	assert_true(shot.offered(), "посмотреть можно ещё раз")
