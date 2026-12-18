extends GutTest
## Лог сессии: события меню (#345; аудит меню 18.12, пункт 13) — что нажато в главном меню и в паузе,
## секунды от запуска до игры, сколько раз открыта пауза и чем закрыта, сколько раз отменён откат.

const DIR: String = "user://test_menu_logs/"


func before_each() -> void:
	TestKit.reset()
	SessionLog.stop()
	SessionLog._early.clear()
	_clean()


func after_each() -> void:
	SessionLog.stop()
	SessionLog._early.clear()
	_clean()


func _clean() -> void:
	var d: DirAccess = DirAccess.open(DIR)
	if d == null:
		return
	for f: String in d.get_files():
		d.remove(f)


func _events(kind: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for l: String in FileAccess.get_file_as_string(SessionLog.session_path()).split("\n", false):
		var e: Dictionary = JSON.parse_string(l)
		if str(e["kind"]) == kind:
			out.append(e)
	return out


## Пауза с заглушками выхода, как в test_pause_menu: с точкой возврата и 23 мин с пробуждения.
func _pause() -> PauseMenu:
	var m: PauseMenu = PauseMenu.new()
	add_child_autofree(m)
	m._loss_of = func() -> Dictionary: return {"point": true, "seconds": 1380, "step": 0}
	m._restart = func() -> void: pass
	m._to_menu = func() -> void: pass
	m._quit = func() -> void: pass
	m._report = func() -> String: return ""
	return m


func test_presses_before_start_are_written_with_time_from_launch() -> void:
	SessionLog.menu("start", "new_game_ask")
	SessionLog.menu("start", "replace_confirm")
	assert_eq(SessionLog._early.size(), 2, "до лога — в очередь")
	SessionLog.start(DIR)
	var menu: Array[Dictionary] = _events("menu")
	assert_eq(menu.size(), 2)
	assert_eq(str(menu[0]["button"]), "new_game_ask")
	assert_true(menu[0].has("at_launch_s"), "когда нажато — от запуска игры")
	assert_true(_events("session_start")[0].has("launch_s"), "секунды от запуска до игры")
	assert_eq(int((SessionLog.summary()["menu_presses"] as Dictionary)["start:replace_confirm"]), 1)
	assert_true(SessionLog._early.is_empty())


func test_pause_open_close_and_cancelled_rollback() -> void:
	SessionLog.start(DIR)
	var m: PauseMenu = _pause()
	m.open("focus")
	m.continue_button.pressed.emit()
	m.open()
	m.menu_button.pressed.emit()  # предупреждение
	m.menu_button.pressed.emit()  # «Отмена» на месте кнопки
	m.restart_button.pressed.emit()
	var esc: InputEventAction = InputEventAction.new()
	esc.action = &"ui_cancel"
	esc.pressed = true
	m._input(esc)  # Esc на подтверждении — тоже отмена
	m._input(esc)  # Esc — закрыть паузу
	var opened: Array[Dictionary] = _events("pause_open")
	assert_eq(opened.size(), 2)
	assert_eq(str(opened[0]["why"]), "focus")
	var closed: Array[String] = []
	for e: Dictionary in _events("pause_close"):
		closed.append(str(e["how"]))
	assert_eq(closed, ["continue", "esc"] as Array[String])
	var cancelled: Array[String] = []
	for e: Dictionary in _events("rollback_cancel"):
		cancelled.append(str(e["what"]))
	assert_eq(cancelled, ["menu", "restart"] as Array[String], "читают ли предупреждение")
	var sum: Dictionary = SessionLog.summary()
	assert_eq(int((sum["rollback_cancelled"] as Dictionary)["menu"]), 1)
	assert_eq(int((sum["pause_closed"] as Dictionary)["esc"]), 1)


func test_confirmed_rollback_and_desktop_are_closings() -> void:
	SessionLog.start(DIR)
	var m: PauseMenu = _pause()
	m.open()
	m.restart_button.pressed.emit()
	m.confirm_button.pressed.emit()
	m.open()
	m.quit_button.pressed.emit()
	var closed: Array[String] = []
	for e: Dictionary in _events("pause_close"):
		closed.append(str(e["how"]))
	assert_eq(closed, ["restart", "desktop"] as Array[String])
	assert_true(_events("rollback_cancel").is_empty())


func test_start_menu_codes_follow_the_step() -> void:
	var start: StartMenu = StartMenu.new()
	add_child_autofree(start)
	assert_eq(start.first_code(), "continue")
	start.choosing_prologue = true
	assert_eq(start.first_code(), "from_prologue")
	assert_eq(start.second_code(), "skip_prologue")
