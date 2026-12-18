extends GutTest
## Мелочи меню (#342): одна подсветка и круговой список, «Продолжить» без сохранений скрыта,
## слова подтверждения новой игры, «Назад» в выборе пролога, Esc — действием ui_cancel.


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)


func after_each() -> void:
	LoopManager.booted = false
	SaveFile.remove_all(TestKit.SAVE_PATH)
	TestKit.reset()


func _menu() -> StartMenu:
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	return m


func test_no_save_hides_continue_and_the_ring_skips_it() -> void:
	var m: StartMenu = _menu()
	assert_false(m._primary.visible, "сохранений нет — «Продолжить» не видна")
	assert_true(m._secondary.has_focus())
	assert_eq(m.report_button.get_node(m.report_button.focus_neighbor_bottom), m._secondary,
			"с последней кнопки вниз — на первую")
	assert_eq(m._secondary.get_node(m._secondary.focus_neighbor_top), m.report_button)


func test_old_save_keeps_continue_visible_and_grey() -> void:
	var data: Dictionary = LoopManager.save_data()
	data["version"] = 3
	SaveFile.write(LoopManager.save_path, data)
	var m: StartMenu = _menu()
	assert_true(m._primary.visible)
	assert_true(m._primary.disabled)


func test_hover_moves_the_focus() -> void:
	assert_true(LoopManager.save())
	var m: StartMenu = _menu()
	assert_true(m._primary.has_focus())
	m.exit_button.mouse_entered.emit()
	assert_true(m.exit_button.has_focus(), "подсветка одна: мышь забирает фокус")
	assert_eq(m.report_button.get_node(m.report_button.focus_neighbor_bottom), m._primary)


func test_new_game_names_what_is_replaced() -> void:
	Head.life = 3
	Head.play_seconds = 7500
	assert_true(LoopManager.save())
	var m: StartMenu = _menu()
	m._secondary.pressed.emit()
	assert_true(m._confirming)
	assert_string_contains(m._message.text, "жизнь 3")
	assert_string_contains(m._message.text, "2 ч 05 мин")
	assert_eq(m._primary.text, StartMenu.REPLACE)
	assert_eq(m._secondary.text, StartMenu.KEEP)
	assert_true(m._secondary.has_focus(), "по умолчанию — «Оставить»")
	m._secondary.pressed.emit()
	assert_false(m._confirming)
	assert_eq(m._primary.text, "Продолжить")


func test_prologue_choice_has_back() -> void:
	Settings.prologue_seen = true
	Prologue.enabled = true
	var m: StartMenu = _menu()
	m._secondary.pressed.emit()  # «Новая игра», сохранений нет
	assert_true(m.choosing_prologue)
	assert_true(m.back_button.visible)
	assert_false(m.settings_button.visible, "в выборе — только выбор и «Назад»")
	m.back_button.pressed.emit()
	assert_false(m.choosing_prologue)
	assert_false(m.back_button.visible)
	assert_true(m.settings_button.visible)
	assert_true(m._secondary.has_focus())


func test_pause_listens_to_the_cancel_action() -> void:
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._loss_of = func() -> Dictionary: return {"point": true, "seconds": 1380, "step": 0}
	m.open()
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	m._input(cancel)
	assert_false(m.visible, "Esc — действием, с геймпада тоже")
