extends GutTest
## Пауза по Esc (#324): продолжить, настройки, начать жизнь заново, в главное меню, на рабочий стол.

var _calls: Array[String] = []


func _menu() -> PauseMenu:
	_calls.clear()
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._restart = func() -> void: _calls.append("restart")
	m._to_menu = func() -> void: _calls.append("menu")
	m._quit = func() -> void: _calls.append("quit")
	m.resumed.connect(func() -> void: _calls.append("resumed"))
	m.settings_wanted.connect(func() -> void: _calls.append("settings"))
	m.open()
	return m


func test_buttons() -> void:
	var m: PauseMenu = _menu()
	assert_true(m.visible)
	assert_eq(m.continue_button.text, "Продолжить")
	assert_eq(m.settings_button.text, "Настройки")
	assert_eq(m.restart_button.text, PauseMenu.RESTART)
	assert_eq(m.menu_button.text, PauseMenu.TO_MENU)
	assert_eq(m.quit_button.text, "Выйти на рабочий стол")
	m.continue_button.pressed.emit()
	assert_false(m.visible)
	assert_eq(_calls, ["resumed"] as Array[String])


func test_restart_and_menu_need_confirmation() -> void:
	var m: PauseMenu = _menu()
	m.restart_button.pressed.emit()
	assert_eq(_calls, [] as Array[String], "сначала предупреждение")
	assert_eq(m.restart_button.text, PauseMenu.RESTART_SURE)
	assert_true(m.message.text.begins_with(PauseMenu.ROLLBACK_WARNING))
	m.menu_button.pressed.emit()
	assert_eq(m.restart_button.text, PauseMenu.RESTART, "подтверждать можно только одно")
	assert_eq(m.menu_button.text, PauseMenu.TO_MENU_SURE)
	m.menu_button.pressed.emit()
	assert_eq(_calls, ["menu"] as Array[String])
	m = _menu()
	m.restart_button.pressed.emit()
	m.restart_button.pressed.emit()
	assert_eq(_calls, ["restart"] as Array[String])


func test_quit_and_settings() -> void:
	var m: PauseMenu = _menu()
	m.quit_button.pressed.emit()
	assert_eq(_calls, ["quit"] as Array[String], "на рабочий стол — без подтверждения, миг сохраняется")
	m = _menu()
	m.settings_button.pressed.emit()
	assert_eq(_calls, ["resumed", "settings"] as Array[String])


func test_escape_cancels_confirmation_then_closes() -> void:
	var m: PauseMenu = _menu()
	m.restart_button.pressed.emit()
	var esc: InputEventKey = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	m._input(esc)
	assert_true(m.visible)
	assert_eq(m.confirming, "")
	m._input(esc)
	assert_false(m.visible)
