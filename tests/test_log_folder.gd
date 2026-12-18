extends GutTest
## Подменяем только проверку каталога и вызов ОС. В GUT проводник не запускается.

const VERSION: String = "application/config/version"
const DIR: String = "user://test_log_folder/"

var _checked: Array[String] = []
var _opened: Array[String] = []


func before_each() -> void:
	TestKit.reset()
	_checked.clear()
	_opened.clear()


func _page(exists: bool, result: Error) -> PausePage:
	var page: PausePage = PausePage.new()
	page._folder_exists = func(path: String) -> bool:
		_checked.append(path)
		return exists
	page._open_folder = func(path: String) -> Error:
		_opened.append(path)
		return result
	add_child_autofree(page)
	page.refresh()
	return page


func test_click_opens_only_game_logs_without_commands() -> void:
	var page: PausePage = _page(true, OK)
	assert_eq(page.logs.text, "Открыть папку с логами")
	assert_true(_checked.is_empty())
	assert_true(_opened.is_empty())
	var step: int = WorldState.step
	page.logs.pressed.emit()
	var expected: String = ProjectSettings.globalize_path("user://session_logs/")
	assert_eq(_checked, [expected])
	assert_eq(_opened, [expected])
	assert_true(page.log_info.text.contains("Папка открыта"))
	assert_true(World.queue.is_empty())
	assert_eq(WorldState.step, step)


func test_missing_directory_does_not_launch_explorer() -> void:
	var page: PausePage = _page(false, OK)
	page.logs.pressed.emit()
	assert_true(_opened.is_empty())
	assert_true(page.log_info.text.contains("не создана"))


func test_error_stays_in_pause_without_disclosing_path() -> void:
	var page: PausePage = _page(true, ERR_CANT_OPEN)
	page.logs.pressed.emit()
	assert_eq(_opened.size(), 1)
	assert_true(page.log_info.text.contains("Не удалось открыть"))
	assert_false(page.log_info.text.contains(OS.get_user_data_dir()))
	page.refresh()
	assert_false(page.log_info.text.contains("Не удалось открыть"))
	assert_eq(_opened.size(), 1)


func test_session_records_build_and_only_file_name() -> void:
	var previous: Variant = ProjectSettings.get_setting(VERSION, "")
	ProjectSettings.set_setting(VERSION, "")
	assert_eq(SessionLog.build_version(), "из исходников")
	ProjectSettings.set_setting(VERSION, "123456789abc-dirty")
	SessionLog.start(DIR)
	ProjectSettings.set_setting(VERSION, previous)
	var path: String = SessionLog.session_path()
	SessionLog.stop()
	var first: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path).get_slice("\n", 0))
	DirAccess.remove_absolute(path)
	assert_eq(first["kind"], "session_start")
	assert_eq(first["build"], "123456789abc-dirty")
	assert_eq(first["file"], path.get_file())


## Открытие папки не должно подменять уже ожидающие команды или снимать паузу.
func test_open_and_return_preserve_pending_commands() -> void:
	Thoughts.clear()
	assert_true(LoopManager.save())
	var camp: Node3D = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	add_child_autofree(camp)
	var hud: Hud = camp.get("_hud")
	var page: PausePage = hud.pause_page
	page._folder_exists = func(_path: String) -> bool: return true
	page._open_folder = func(path: String) -> Error:
		_opened.append(path)
		return OK
	var esc: InputEventKey = InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	World.submit("move:1,2")
	World.submit("move:2,3")
	var queued: Array[String] = World.queue.duplicate()
	var step: int = WorldState.step
	hud.show_journal_page("Управление")  # из меню паузы — «Настройки» (#324)
	assert_true(page.is_visible_in_tree())
	assert_true(Clock.paused)
	page.logs.pressed.emit()
	assert_eq(_opened, [ProjectSettings.globalize_path(SessionLog.DIR)])
	assert_eq(World.queue, queued)
	assert_true(Clock.paused)
	camp._unhandled_input(esc)
	assert_false(Clock.paused)
	assert_false(hud.is_modal())
	assert_eq(World.queue, queued)
	assert_eq(WorldState.step, step)
	World.clear_queue()
	Clock.running = false
	LoopManager.booted = false
	Hud.debug = false
	Thoughts.clear()
