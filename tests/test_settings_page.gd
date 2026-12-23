extends GutTest
## Настройки по разделам (#328; решение автора 18.12): Управление, Интерфейс, Звук, Графика, Экран;
## памятки управления в главном меню нет; краткий монитор производительности; всё — только показ.

const SETTINGS_PATH: String = "user://test_settings_page.json"
var _page: PausePage


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(SETTINGS_PATH)
	_page = PausePage.new()
	_page.menu_mode = true
	add_child_autofree(_page)
	_page.refresh()


func after_each() -> void:
	SaveFile.remove_all(SETTINGS_PATH)
	Settings.load_from(TestKit.SETTINGS)
	Display.apply_all()


func test_five_sections_one_at_a_time() -> void:
	var titles: Array[String] = []
	for tab: Node in _page.tabs.get_children():
		titles.append((tab as Button).text)
	assert_eq(titles, ["Управление", "Интерфейс", "Звук", "Графика", "Экран"] as Array[String])
	assert_eq(_page.shown_section(), "Управление", "открывается на управлении")
	for title: String in titles:
		(_page.tabs.get_child(titles.find(title)) as Button).pressed.emit()
		assert_eq(_page.shown_section(), title)
		var shown: int = 0
		for t: String in _page.sections:
			shown += 1 if (_page.sections[t] as Control).visible else 0
		assert_eq(shown, 1, "виден один раздел")


func test_controls_section_holds_the_keys() -> void:
	var keys: Array[String] = []
	for grid: Node in (_page.sections["Управление"] as VBoxContainer).get_children():
		if grid is GridContainer:
			for cell: Node in grid.get_children():
				if cell is HBoxContainer:
					keys.append_array(Array(_page.key_texts(cell as HBoxContainer)))
	for key: String in ["Esc", "J", "ЛКМ", "Shift", "Ctrl", "Enter", "1–5", "Z", "R", "Q", "F", "Пробел"]:
		assert_has(keys, key)
	assert_true(_page.wasd.get_parent() == _page.sections["Управление"], "WASD — в управлении")


func test_menu_has_no_controls_memo() -> void:
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	var texts: Array[String] = []
	for l: Node in menu.find_children("*", "Label", true, false):
		if not (l as Label).is_visible_in_tree():
			continue
		texts.append((l as Label).text)
	assert_false(texts.has("Управление"), "памятки управления в меню нет")
	assert_false(texts.has("Пауза и все клавиши"))


func test_settings_roundtrip_and_bad_values_fall_back() -> void:
	Settings.volume["Music"] = 0.35
	Settings.msaa = 4
	Settings.shadows = "off"
	Settings.render_scale = 0.75
	Settings.window_mode = "borderless"
	Settings.window_size = "1600x900"
	Settings.vsync = false
	Settings.max_fps = 60
	Settings.perf_monitor = true
	Settings.save()
	Settings.load_from(SETTINGS_PATH)
	assert_almost_eq(float(Settings.volume["Music"]), 0.35, 0.001)
	assert_eq([Settings.msaa, Settings.shadows, Settings.render_scale, Settings.window_mode, Settings.window_size,
			Settings.vsync, Settings.max_fps, Settings.perf_monitor], [4, "off", 0.75, "borderless", "1600x900", false, 60, true])
	var f: FileAccess = FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify({"msaa": 3, "shadows": "ultra", "render_scale": 2, "window_size": "10x10",
			"max_fps": 17, "volume": {"Master": 7}}))
	f.close()
	Settings.load_from(SETTINGS_PATH)
	assert_eq([Settings.msaa, Settings.shadows, Settings.render_scale, Settings.window_size, Settings.max_fps],
			[2, "high", 1.0, "1280x720", 0])
	assert_eq(float(Settings.volume["Master"]), 1.0, "громкость не больше 100%")


func test_quiet_master_applies_once_and_preserves_a_quieter_profile() -> void:
	Display.apply_audio()
	assert_almost_eq(AudioServer.get_bus_volume_db(0), linear_to_db(.65), .01, "по умолчанию 65 % (#515)")
	for gain: float in [1., .12, 0.]:
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"volume":{"Master":gain}}))
		f.close()
		Settings.load_from(SETTINGS_PATH)
		assert_eq(Settings.volume.Master, minf(gain,.65))
	Settings.volume.Master = .48
	Settings.save()
	Settings.load_from(SETTINGS_PATH)
	assert_almost_eq(float(Settings.volume.Master), .48, .001)


func test_volume_slider_drives_its_bus() -> void:
	var music: int = AudioServer.get_bus_index("Music")
	assert_gt(music, 0, "шина «Музыка» есть")
	_page.show_section("Звук")
	(_page.sliders["Music"] as HSlider).value = 50
	assert_almost_eq(float(Settings.volume["Music"]), 0.5, 0.001)
	assert_almost_eq(AudioServer.get_bus_volume_db(music), linear_to_db(0.5), 0.01)
	(_page.sliders["Music"] as HSlider).value = 0
	assert_true(AudioServer.is_bus_mute(music), "ноль — тишина")


func test_shadows_off_keeps_planned_shadows() -> void:
	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.shadow_enabled = true
	var lamp: DirectionalLight3D = DirectionalLight3D.new()
	lamp.shadow_enabled = false
	add_child_autofree(sun)
	add_child_autofree(lamp)
	Settings.shadows = "off"
	Display.apply_all()
	assert_false(sun.shadow_enabled)
	Settings.shadows = "low"
	Display.apply_all()
	assert_true(sun.shadow_enabled, "тени вернулись")
	assert_false(lamp.shadow_enabled, "у света без теней они не появились")


func test_graphics_choice_reaches_viewport() -> void:
	_page.show_section("Графика")
	_page.scale_choice.select(1)
	_page.scale_choice.item_selected.emit(1)
	assert_eq(Settings.render_scale, 0.75)
	assert_almost_eq(Display.get_viewport().scaling_3d_scale, 0.75, 0.001)


func test_perf_monitor_is_short_and_toggles() -> void:
	assert_eq(Display.line(59.6, 16.73, 21.04, 310.4), "60 к/с · 16,7 мс (худший 21,0) · 310 МБ")
	_page.show_section("Интерфейс")
	_page.perf.button_pressed = true
	assert_true(Settings.perf_monitor)
	assert_true((Display.get_child(0) as Label).visible, "монитор в углу")
	_page.perf.button_pressed = false
	assert_false((Display.get_child(0) as Label).visible)


## #515: в профиле микса 1 25 % проставлялись сами — поднимаются до 65 %; выбор игрока остаётся.
func test_auto_quarter_master_rises_but_player_choice_stays() -> void:
	for row: Array in [[1, .25, .65], [1, .4, .4], [1, .1, .1], [2, .25, .25], [2, .9, .9]]:
		var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
		f.store_string(JSON.stringify({"volume": {"Master": row[1]}, "mix_version": row[0]}))
		f.close()
		Settings.load_from(SETTINGS_PATH)
		assert_almost_eq(float(Settings.volume.Master), float(row[2]), .001, "микс %d, громкость %s" % [row[0], row[1]])
	Settings.volume.Master = .25
	Settings.save()
	Settings.load_from(SETTINGS_PATH)
	assert_almost_eq(float(Settings.volume.Master), .25, .001, "после сохранения 25 % — выбор игрока")


func test_sound_page_has_no_empty_sound_note() -> void:
	var src: String = FileAccess.get_file_as_string("res://scenes/pause_page.gd")
	assert_false(src.contains("Звуков в игре пока нет"), "звуки есть с #498")
