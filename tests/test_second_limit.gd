extends GutTest
## Второй предел в обычной игре и при отыгрыше тестовой сборки.

const CONFIG: String = "user://second_limit_settings.json"
const LOG_DIR: String = "user://second_limit_logs/"


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(CONFIG)
	Settings.load_from(CONFIG)
	SessionLog.start(LOG_DIR)


func after_each() -> void:
	SessionLog.stop()
	var dir: DirAccess = DirAccess.open(LOG_DIR)
	if dir != null:
		for file: String in dir.get_files():
			dir.remove(file)
	SaveFile.remove_all(CONFIG)
	Settings.load_from(Settings.PATH)


func _limit_events() -> int:
	var count: int = 0
	for line: String in FileAccess.get_file_as_string(SessionLog.session_path()).split("\n", false):
		var entry: Dictionary = JSON.parse_string(line)
		if entry["kind"] == "second_limit":
			count += 1
	return count


func _has_mark() -> bool:
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	hud.show_journal_page("Ной")
	for label: Node in hud._noah_box.find_children("*", "Label", true, false):
		if (label as Label).text == "за пределом — тестовая сборка":
			return true
	return false


func _near_limit() -> void:
	Head.cracked = true
	Head.stress = Development.limit - 1
	assert_true(LoopManager.save())


func test_default_limit_still_deletes_both_files() -> void:
	assert_false(Settings.test_build_on())
	_near_limit()
	assert_true(LoopManager.save())
	assert_true(FileAccess.file_exists(TestKit.SAVE_PATH + ".bak"))
	watch_signals(Development)
	TestKit.die()
	assert_signal_emitted(Development, "game_over")
	assert_true(LoopManager.game_over)
	assert_false(LoopManager.save())
	assert_false(FileAccess.file_exists(TestKit.SAVE_PATH))
	assert_false(FileAccess.file_exists(TestKit.SAVE_PATH + ".bak"))
	assert_eq(_limit_events(), 0)
	assert_false(Head.beyond_limit())


func test_test_build_keeps_return_and_logs_limit_once() -> void:
	Settings.test_build = true
	Settings.save()
	Settings.test_build = false
	Settings.load_from(CONFIG)
	assert_true(Settings.test_build_on())
	_near_limit()
	assert_false(_has_mark(), "первого срыва недостаточно")
	watch_signals(Development)
	var life: int = Head.life
	TestKit.die()
	assert_signal_not_emitted(Development, "game_over")
	assert_false(LoopManager.game_over)
	assert_eq(Head.life, life + 1)
	assert_true(Head.cracked)
	assert_gte(Head.stress, Development.limit)
	assert_eq(_limit_events(), 1)
	assert_true(FileAccess.file_exists(TestKit.SAVE_PATH))
	assert_true(FileAccess.file_exists(TestKit.SAVE_PATH + ".bak"))
	assert_eq(FileAccess.get_file_as_string(TestKit.SAVE_PATH + ".bak"),
			FileAccess.get_file_as_string(TestKit.SAVE_PATH), "обе копии уже после возврата")
	var fp: String = WorldState.fingerprint()
	Head.reset()
	assert_false(Head.beyond_limit())
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.life, life + 1)
	assert_eq(WorldState.fingerprint(), fp)
	assert_true(_has_mark())
	var step: int = WorldState.step
	TestKit.wait_unfrozen()
	assert_gt(WorldState.step, step)
	TestKit.die()
	assert_eq(Head.life, life + 2)
	assert_eq(_limit_events(), 1, "загрузка и следующие смерти не дублируют переход")
	assert_true(LoopManager.save())
	assert_true(Head.beyond_limit())


func test_first_limit_in_test_build_still_breaks_down() -> void:
	Settings.test_build = true
	Head.stress = Development.limit - 1
	watch_signals(Development)
	TestKit.die()
	assert_signal_emitted(Development, "breakdown_ready")
	assert_true(Head.cracked)
	assert_eq(Head.stress, Development.after_breakdown)
	assert_eq(_limit_events(), 0)
	assert_false(_has_mark())
