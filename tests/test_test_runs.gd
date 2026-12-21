extends GutTest
## Папка прогона (К2 аудита 17.12; #240): тесты не пишут в файлы игры — сохранение, лог сессии,
## настройки и кэш снимков лежат в user://test_runs/<номер процесса>/.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	SessionLog.stop()


func test_files_of_the_run_are_in_its_own_folder() -> void:
	var run: String = TestKit.RUN_DIR
	assert_true(DirAccess.dir_exists_absolute(TestKit.RUNS_DIR))
	assert_true(run.begins_with(TestKit.RUNS_DIR + str(OS.get_process_id())), run)
	for p: String in [TestKit.SAVE_PATH, TestKit.GIFT_PATH, TestKit.SNAPSHOT_CACHE, TestKit.SETTINGS, TestKit.run_path("x.json")]:
		assert_true(p.begins_with(run), p)
	assert_true(FileAccess.file_exists(run + TestKit.STAMP), "метка начала прогона")


func test_session_log_without_a_folder_goes_to_the_run() -> void:
	assert_eq(SessionLog.default_dir, TestKit.run_path("session_logs/"))
	SessionLog.start()
	assert_true(SessionLog.dir.begins_with(TestKit.RUN_DIR), SessionLog.dir)
	assert_ne(SessionLog.dir, SessionLog.DIR, "не настоящая папка логов игры")


func test_game_defaults_stay_the_real_ones() -> void:
	assert_eq(SessionLog.DIR, "user://session_logs/")
	assert_eq(Settings.PATH, "user://settings.json")
	assert_eq(LoopManager.DEFAULT_SAVE_PATH, "user://save.json")
