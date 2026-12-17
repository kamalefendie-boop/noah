extends GutTest
## Выход (#223): в паузе «Выйти в меню» и «Выйти из игры» — сначала сохранение; в стартовом меню «Выход».

var _calls: Array[String] = []


func before_each() -> void:
	_calls.clear()


func test_pause_page_saves_then_leaves() -> void:
	var page: PausePage = PausePage.new()
	add_child_autofree(page)
	page._save = func() -> void: _calls.append("save")
	page._leave = func(menu: bool) -> void: _calls.append("menu" if menu else "quit")
	assert_eq(page.to_menu.text, "Выйти в меню")
	assert_eq(page.quit_game.text, "Выйти из игры")
	page.to_menu.pressed.emit()
	page.quit_game.pressed.emit()
	assert_eq(_calls, ["save", "menu", "save", "quit"] as Array[String], "сохранение перед выходом")


func test_start_menu_has_exit() -> void:
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	menu._quit = func() -> void: _calls.append("quit")
	assert_eq(menu.exit_button.text, "Выход")
	menu.exit_button.pressed.emit()
	assert_eq(_calls, ["quit"] as Array[String])
