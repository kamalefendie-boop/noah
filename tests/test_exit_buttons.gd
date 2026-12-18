extends GutTest
## Выход (#223): в стартовом меню «Выход»; в игре выход — в меню паузы (#324), в настройках его нет (#328).

var _calls: Array[String] = []


func before_each() -> void:
	_calls.clear()


func test_settings_page_has_no_exit() -> void:
	# Выход — в меню паузы по Esc (#324, PauseMenu); в настройках это был повтор (просьба автора 18.12, #328).
	var page: PausePage = PausePage.new()
	add_child_autofree(page)
	var texts: Array[String] = []
	for b: Node in page.find_children("*", "Button", true, false):
		texts.append((b as Button).text)
	for word: String in ["Выйти в меню", "Выйти из игры", "Да, в меню"]:
		assert_false(texts.has(word), "в настройках нет «%s»" % word)
	assert_false("to_menu" in page)


func test_start_menu_has_exit() -> void:
	var menu: StartMenu = StartMenu.new()
	add_child_autofree(menu)
	menu._quit = func() -> void: _calls.append("quit")
	assert_eq(menu.exit_button.text, "Выход")
	menu.exit_button.pressed.emit()
	assert_eq(_calls, ["quit"] as Array[String])
