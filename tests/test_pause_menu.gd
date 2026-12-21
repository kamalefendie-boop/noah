extends GutTest
## Пауза по Esc (#324, #348): продолжить, настройки, на рабочий стол, к пробуждению, в меню, отчёт.

var _calls: Array[String] = []


func _menu(loss: Dictionary = {"point": true, "seconds": 1380, "step": 0}) -> PauseMenu:
	_calls.clear()
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._loss_of = func() -> Dictionary: return loss
	m._restart = func() -> void: _calls.append("restart")
	m._to_menu = func() -> void: _calls.append("menu")
	m._quit = func() -> void: _calls.append("quit")
	m._report = func() -> String:
		_calls.append("report")
		return "/tmp/noah_report_x.zip"
	m.resumed.connect(func() -> void: _calls.append("resumed"))
	m.settings_wanted.connect(func() -> void: _calls.append("settings"))
	m.open()
	return m


func test_buttons() -> void:
	var m: PauseMenu = _menu()
	assert_true(m.visible)
	assert_eq(m.continue_button.text, "Продолжить")
	assert_eq(m.settings_button.text, "Настройки")
	assert_eq(m.quit_button.text, PauseMenu.QUIT)
	assert_eq(m.restart_button.text, PauseMenu.RESTART)
	assert_eq(m.menu_button.text, PauseMenu.TO_MENU)
	assert_lt(m.quit_button.get_index(), m.restart_button.get_index(), "безопасный выход — выше отката")
	m.continue_button.pressed.emit()
	assert_false(m.visible)
	assert_eq(_calls, ["resumed"] as Array[String])


func test_double_click_does_not_roll_back() -> void:
	var m: PauseMenu = _menu()
	m.restart_button.pressed.emit()
	assert_eq(_calls, [] as Array[String], "сначала предупреждение")
	assert_eq(m.restart_button.text, PauseMenu.CANCEL, "на месте нажатой — «Отмена»")
	assert_true(m.menu_button.disabled and m.quit_button.disabled)
	assert_string_contains(m.message.text, "23 мин игры")
	m.restart_button.pressed.emit()  # второй щелчок по тому же месту
	assert_eq(_calls, [] as Array[String], "двойной щелчок ничего не откатывает")
	assert_eq(m.confirming, "")
	m.menu_button.pressed.emit()
	assert_true(m.confirm_button.visible)
	m.confirm_button.pressed.emit()
	assert_eq(_calls, ["menu"] as Array[String])
	m = _menu()
	m.restart_button.pressed.emit()
	m.confirm_button.pressed.emit()
	assert_eq(_calls, ["restart"] as Array[String])


func test_confirm_even_the_first_choice() -> void:
	for seconds: int in [0, 20, 59, 60]:
		var m: PauseMenu = _menu({"point": true, "seconds": seconds, "step": 0})
		m.menu_button.pressed.emit()
		assert_true(m.confirm_button.visible)
		assert_true(_calls.is_empty())
		assert_string_contains(m.message.text, "меньше минуты" if seconds < 60 else "1 мин")
		m.confirm_button.pressed.emit()
		assert_eq(_calls, ["menu"] as Array[String])


func test_no_point_saves_immediately() -> void:
	var m: PauseMenu
	m = _menu({"point": false, "seconds": 0, "step": -1})
	assert_false(m.restart_button.visible, "точки нет — возвращаться некуда")
	assert_eq(m.menu_button.text, PauseMenu.TO_MENU_PLAIN, "без точки выход в меню сохранит миг")
	m.menu_button.pressed.emit()
	assert_eq(_calls, ["menu"] as Array[String])


func test_quit_settings_and_report() -> void:
	var m: PauseMenu = _menu()
	m.quit_button.pressed.emit()
	assert_eq(_calls, ["quit"] as Array[String], "на рабочий стол — без подтверждения, миг сохраняется")
	m = _menu()
	m.report_button.pressed.emit()
	assert_eq(_calls, ["report"] as Array[String])
	assert_string_contains(m.message.text, "noah_report_x.zip")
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
	assert_false(m.quit_button.disabled)
	m._input(esc)
	assert_false(m.visible)
