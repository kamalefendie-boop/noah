extends GutTest
## События меню и паузы в логе сессии (#345): что нажато, сколько от запуска до игры, чем закрыта пауза,
## сколько раз отменён откат. Главное меню открыто до лога — его события пишутся первыми при start().

const DIR: String = "user://test_menu_logs/"


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)
	_clean()


func after_each() -> void:
	SessionLog.stop()
	SaveFile.remove_all(TestKit.SAVE_PATH)
	_clean()
	TestKit.reset()


func _clean() -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _menu_lines() -> Array[String]:
	var out: Array[String] = []
	var text: String = FileAccess.get_file_as_string(SessionLog.session_path())
	for l: String in text.split("\n", false):
		var line: Dictionary = JSON.parse_string(l)
		if str(line["kind"]) == "menu":
			out.append(str(line["what"]) + ("" if not line.has("by") else ":" + str(line["by"])))
			assert_true(line.has("since_launch"))
	return out


func test_menu_choices_wait_for_the_log() -> void:
	Settings.prologue_seen = false
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	m.open_settings()
	m.close_settings()
	m._secondary.pressed.emit()  # «Новая игра», сохранений нет — сразу
	SessionLog.start(DIR)
	assert_eq(_menu_lines(), ["shown", "settings", "new", "begin"] as Array[String])


func test_pause_open_close_and_rollback_cancel() -> void:
	SessionLog.start(DIR)
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._loss_of = func() -> Dictionary: return {"point": true, "seconds": 1380, "step": 0}
	m._restart = func() -> void: pass
	m.open()
	m.restart_button.pressed.emit()  # спросить
	m.restart_button.pressed.emit()  # «Отмена» на месте кнопки
	var cancel: InputEventAction = InputEventAction.new()
	cancel.action = "ui_cancel"
	cancel.pressed = true
	m._input(cancel)
	m.open()
	m.continue_button.pressed.emit()
	assert_eq(_menu_lines(), ["pause_open", "rollback_ask", "rollback_cancel", "pause_close:esc",
			"pause_open", "pause_close:continue"] as Array[String])
