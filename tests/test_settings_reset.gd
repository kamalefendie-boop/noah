extends GutTest
## «Сбросить настройки» и первый запуск во весь экран без рамки (#343).

const PATH: String = "user://test_settings_reset.json"


func before_each() -> void:
	SaveFile.remove_all(PATH)
	Settings.load_from(PATH)


func after_each() -> void:
	SaveFile.remove_all(PATH)
	Settings.load_from(TestKit.SETTINGS)


func test_first_launch_is_borderless_full_screen() -> void:
	assert_eq(Settings.window_mode, "borderless")


func test_refresh_and_rebind_reuse_the_key_label() -> void:
	var page: PausePage = PausePage.new()
	add_child_autofree(page)
	var cell: HBoxContainer = page.precise_key_cell()
	var chip: Label = cell.get_child(0) as Label
	page.refresh()
	page.rebind(KEY_T)
	page.refresh()
	assert_eq(cell.get_child_count(), 1)
	assert_same(cell.get_child(0), chip)
	assert_eq(chip.text, "T")
	assert_true(page.precise.text.contains(chip.text))


func test_reset_returns_defaults_but_keeps_hints_and_prologue() -> void:
	Settings.wasd = true
	Settings.window_mode = "windowed"
	Settings.volume["Music"] = 0.1
	Settings.prologue_seen = true
	Settings.used("J")
	Settings.save()
	var page: PausePage = PausePage.new()
	add_child_autofree(page)
	page.refresh()
	page.reset_button.pressed.emit()
	assert_true(Settings.wasd, "сначала переспрашивает")
	assert_eq(page.reset_button.text, PausePage.RESET_SURE)
	page.reset_button.pressed.emit()
	assert_false(Settings.wasd)
	assert_eq(Settings.window_mode, "borderless")
	assert_eq(float(Settings.volume["Music"]), Settings._default_volume("Music"))
	assert_true(Settings.prologue_seen, "отметка о прологе — не настройка")
	Settings.load_from(PATH)
	assert_false(Settings.wasd, "сброс записан в файл")
	assert_eq(page.reset_button.text, PausePage.RESET)
