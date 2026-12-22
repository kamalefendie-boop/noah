extends GutTest
## Звуки кнопок меню (#344): места под файлы в data/menu.json, без файлов — тишина.


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)


func after_each() -> void:
	SaveFile.remove_all(TestKit.SAVE_PATH)
	TestKit.reset()


func _menu() -> StartMenu:
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	return m


func test_buttons_have_sound_places_and_stay_quiet_without_files() -> void:
	var m: StartMenu = _menu()
	for kind: String in ["move", "back"]:
		assert_true(m.sounds.streams.has(kind), "файл кнопки подключился сам: " + kind)
	m.sounds.streams.clear()
	m._secondary.mouse_entered.emit()
	assert_eq(m.sounds.last, "move")
	m.settings_button.pressed.emit()
	assert_eq(m.sounds.last, "press")
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	m._input(cancel)
	assert_eq(m.sounds.last, "back")
	assert_false(m.settings_open())
	for key: String in ["sound_move", "sound_press", "sound_back"]:
		assert_true(MenuBackdrop.data().has(key), key)


func test_pause_sounds_too() -> void:
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._loss_of = func() -> Dictionary: return {"point": false}
	m.open()
	var down: InputEventAction = InputEventAction.new()
	down.action = "ui_down"
	down.pressed = true
	m._input(down)
	assert_eq(m.sounds.last, "move")
	assert_eq(m.sounds.player.bus, "Effects")
