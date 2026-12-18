extends GutTest
## Настоящий интерфейс исследования в отдельном окне. Подменяем только проверку главной сцены.
class MainCamp extends "res://scenes/exploration/exploration.gd":
	func _ready() -> void:
		_show_start()


var _screen: SubViewport
var _camp: MainCamp
var _menu: StartMenu


func before_each() -> void:
	TestKit.reset()
	Settings.load_from("user://test_start_settings.json")
	_screen = SubViewport.new()
	_screen.size = Vector2i(1152, 648)
	_screen.own_world_3d = true
	add_child_autofree(_screen)


func after_each() -> void:
	Clock.running = false
	LoopManager.booted = false
	SessionLog.stop()
	SaveFile.remove_all(TestKit.SAVE_PATH)
	SaveFile.remove_all("user://test_start_settings.json")
	Settings.load_from(TestKit.SETTINGS)


func _open() -> void:
	_camp = MainCamp.new()
	_camp.add_child(CameraFollow.new())
	_screen.add_child(_camp)
	for child: Node in _camp.get_children():
		if child is StartMenu:
			_menu = child
	assert_not_null(_menu)
	assert_false(Clock.running)
	assert_false(LoopManager.booted)
	assert_null(_camp._view)


func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.keycode = code
		event.pressed = down
		_screen.push_input(event, true)


func _click(button: Button) -> void:
	var point: Vector2 = button.get_global_rect().get_center()
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	_screen.push_input(motion, true)
	for down: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.position = point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		_screen.push_input(event, true)


func _started() -> void:
	assert_true(LoopManager.booted)
	assert_true(Clock.running)
	assert_not_null(_camp._view)
	assert_not_null(_camp.bar)
	assert_false(_menu.visible)
	assert_true(World.queue.is_empty(), "ввод из меню не уходит в игру")


func test_first_launch_waits_for_enter_and_starts_prologue() -> void:
	_open()
	assert_true(_menu._primary.disabled)
	assert_true(_menu._secondary.has_focus())
	_key(KEY_ESCAPE)
	_key(KEY_F12)
	World._process(1.0)
	assert_false(LoopManager.has_save_files())
	_key(KEY_ENTER)
	_started()
	assert_true(Prologue.enabled)
	assert_eq(Head.current_point, "")
	assert_true(LoopManager.has_save_files())
	_key(KEY_ESCAPE)
	assert_true(_camp._pause.visible, "Esc — меню паузы (#324)")
	assert_true(Clock.paused)
	_key(KEY_ESCAPE)
	assert_false(_camp._pause.visible)
	assert_false(Clock.paused)


func test_cancel_then_continue_restores_exact_save() -> void:
	TestKit.steps(8)
	assert_true(LoopManager.save())
	var saved: String = FileAccess.get_file_as_string(TestKit.SAVE_PATH)
	var fingerprint: String = WorldState.fingerprint()
	TestKit.steps(4)
	_open()
	assert_true(_menu._primary.has_focus())
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	assert_true(_menu._confirming)
	assert_true(_menu._secondary.has_focus())
	_key(KEY_ESCAPE)
	assert_false(_menu._confirming)
	LoopManager._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH), saved)
	assert_false(LoopManager.booted)
	_key(KEY_ENTER)
	_started()
	assert_eq(WorldState.fingerprint(), fingerprint)
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH), saved)


func test_mouse_double_click_cancels_then_explicit_restart() -> void:
	assert_true(LoopManager.save())
	var saved: String = FileAccess.get_file_as_string(TestKit.SAVE_PATH)
	_screen.size = Vector2i(1920, 1080)
	_open()
	await get_tree().process_frame
	await get_tree().process_frame
	_click(_menu._secondary)
	assert_true(_menu._confirming)
	_click(_menu._secondary)
	assert_false(_menu._confirming)
	assert_false(LoopManager.booted)
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH), saved)
	_click(_menu._secondary)
	_click(_menu._primary)
	_started()
	assert_eq(Head.current_point, "")
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH + ".bak"), saved)


func test_only_backup_can_continue() -> void:
	assert_eq(SaveFile.write(TestKit.SAVE_PATH + ".bak", LoopManager.save_data()), OK)
	var fingerprint: String = WorldState.fingerprint()
	TestKit.steps(4)
	_open()
	assert_false(_menu._primary.disabled)
	assert_string_contains(_menu._message.text, "резервная")
	_key(KEY_ENTER)
	_started()
	assert_eq(WorldState.fingerprint(), fingerprint)


func test_invalid_primary_preserves_good_backup_on_next_save() -> void:
	assert_true(LoopManager.save())
	var saved: String = FileAccess.get_file_as_string(TestKit.SAVE_PATH)
	assert_eq(SaveFile.write(TestKit.SAVE_PATH, {}), OK)
	_open()
	_key(KEY_ENTER)
	_started()
	assert_true(LoopManager.save())
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH + ".bak"), saved)


func test_failed_continue_does_not_overwrite_either_file() -> void:
	assert_eq(SaveFile.write(TestKit.SAVE_PATH, {"version": -1}), OK)
	assert_eq(SaveFile.write(TestKit.SAVE_PATH, {}), OK)
	_open()
	# Битое сохранение (#348): видно сразу — «Продолжить» недоступна, нажимать вслепую не нужно.
	assert_true(_menu._primary.disabled)
	assert_eq(_menu._message.text, StartMenu.BROKEN_SAVE)
	assert_false(LoopManager.booted)
	assert_false(Clock.running)
	LoopManager._notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH), "{}")
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH + ".bak"), '{"version":-1}')
	_key(KEY_ENTER)
	assert_true(_menu._confirming)
	_key(KEY_UP)
	_key(KEY_ENTER)
	_started()
	assert_eq(Head.current_point, "")
