extends GutTest
## Главное меню (#333): что лежит в сохранении, время в игре, пропуск пролога.


func before_each() -> void:
	TestKit.reset()
	SaveFile.remove_all(TestKit.SAVE_PATH)


func after_each() -> void:
	LoopManager.booted = false
	SaveFile.remove_all(TestKit.SAVE_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.checkpoint_path()))
	TestKit.reset()


func test_save_state() -> void:
	assert_eq(LoopManager.save_state(), "none")
	assert_true(LoopManager.save())
	assert_eq(LoopManager.save_state(), "ok")
	var data: Dictionary = LoopManager.save_data()
	data["version"] = 3
	SaveFile.write(LoopManager.save_path, data)
	assert_eq(LoopManager.save_state(), "old", "старая версия — продолжить нельзя, скажем прямо")
	var f: FileAccess = FileAccess.open(LoopManager.save_path, FileAccess.WRITE)
	f.store_string("{не json")
	f.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.save_path + ".bak"))
	assert_eq(LoopManager.save_state(), "broken")


func test_continue_needs_a_known_point_or_working_backup() -> void:
	var valid := LoopManager.save_data()
	var invalid := valid.duplicate(true)
	invalid["head"]["current_point"] = "missing_for_menu_test"
	assert_eq(SaveFile.write(LoopManager.save_path, invalid), OK)
	assert_eq(LoopManager.save_state(), "broken")
	assert_false(LoopManager.backup_only())
	assert_eq(SaveFile.write(LoopManager.save_path + ".bak", valid), OK)
	assert_true(LoopManager.backup_only())
	assert_eq(LoopManager.save_state(), "ok")
	assert_true(LoopManager.try_continue())


func test_play_time_is_saved_and_survives_the_menu_rollback() -> void:
	LoopManager.world_restored.emit({"reason": "death"})  # точка возврата
	Head.play_seconds = 125
	assert_true(LoopManager.save())
	assert_eq(int((SaveFile.read(LoopManager.save_path)["head"] as Dictionary)["play_seconds"]), 125)
	Head.play_seconds = 300
	assert_true(LoopManager.leave_to_menu())
	assert_eq(int((SaveFile.read(LoopManager.save_path)["head"] as Dictionary)["play_seconds"]), 300,
			"мир откатился, а время в игре — нет")


func test_saving_announces_itself() -> void:
	var got: Array[bool] = []
	var cb: Callable = func() -> void: got.append(true)
	LoopManager.saved.connect(cb)
	LoopManager.save()
	LoopManager.saved.disconnect(cb)
	assert_eq(got.size(), 1, "сигнал для стоп-кадра")


func test_new_game_can_skip_the_prologue() -> void:
	LoopManager.new_game(999)
	var with_prologue: String = Head.current_point
	LoopManager.new_game(999, true)
	assert_eq(with_prologue, "" if Prologue.enabled else ArcData.first_point_id())
	assert_eq(Head.current_point, ArcData.first_point_id(), "сразу с первой точки — в лагерь")
	assert_eq(Head.play_seconds, 0)


# --- главное меню ----------------------------------------------------------------------

func _menu() -> StartMenu:
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	return m


func test_title_build_and_bug_report() -> void:
	var m: StartMenu = _menu()
	var title: Label = m.find_child("title", true, false) as Label
	assert_eq(title.text, "Servant", "название пока надписью")
	assert_true(m.build_label.text.contains(SessionLog.build_version()))
	m._report = func() -> String: return "/tmp/noah_report_1.zip"
	m.report_button.pressed.emit()
	assert_string_contains(m._message.text, "noah_report_1.zip")
	assert_string_contains(m._message.text, BugReport.report_to())


func test_old_save_says_so_and_new_game_does_not_ask_to_overwrite() -> void:
	var data: Dictionary = LoopManager.save_data()
	data["version"] = 3
	SaveFile.write(LoopManager.save_path, data)
	var m: StartMenu = _menu()
	assert_true(m._primary.disabled, "продолжить нельзя")
	assert_eq(m._message.text, StartMenu.OLD_SAVE)
	var got: Array[bool] = []
	m.chosen.connect(func(fresh: bool) -> void: got.append(fresh))
	Settings.prologue_seen = false
	m._secondary.pressed.emit()
	assert_eq(got, [true] as Array[bool])
	assert_eq(m._message.text, StartMenu.loading_words(true))
	assert_string_contains(m._message.text, "Запасных сохранений нет", "правило сохранений — при новой игре (#341)")
	assert_eq(StartMenu.loading_words(false), StartMenu.LOADING, "при «Продолжить» — только «Загрузка…»")


func test_prologue_choice_after_it_was_seen() -> void:
	var was: bool = Settings.prologue_seen
	Settings.prologue_seen = true
	var m: StartMenu = _menu()
	var got: Array[bool] = []
	m.chosen.connect(func(fresh: bool) -> void: got.append(fresh))
	m._secondary.pressed.emit()  # «Новая игра», сохранений нет
	if Prologue.enabled:
		assert_true(m.choosing_prologue)
		assert_eq(m._message.text, StartMenu.PROLOGUE_ASK)
		m._secondary.pressed.emit()  # «Сразу в лагерь»
		assert_true(m.skip_prologue)
	assert_eq(got, [true] as Array[bool])
	Settings.prologue_seen = was


func test_summary_has_play_time_and_date() -> void:
	Head.play_seconds = 3725
	LoopManager.save()
	var s: String = StartMenu.save_summary()
	assert_string_contains(s, "в игре 1 ч 02 мин")
	assert_string_contains(s, str(Time.get_datetime_dict_from_system()["year"]))
	assert_eq(StartMenu.played_words(840), "14 мин")
