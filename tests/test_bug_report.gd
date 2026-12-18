extends GutTest
## «Собрать отчёт об ошибке» (#348): архив с логом, сохранениями, настройками и сведениями о системе.

const OUT: String = "user://test_bug_report_out"


func before_each() -> void:
	TestKit.reset()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))


func after_each() -> void:
	var dir: String = ProjectSettings.globalize_path(OUT)
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	SaveFile.remove_all(TestKit.SAVE_PATH)
	TestKit.reset()


func test_archive_has_what_the_author_needs() -> void:
	assert_true(LoopManager.save())
	var path: String = BugReport.collect(ProjectSettings.globalize_path(OUT))
	assert_true(path.get_file().begins_with("noah_report_") and path.ends_with(".zip"))
	var zip: ZIPReader = ZIPReader.new()
	assert_eq(zip.open(path), OK)
	var files: PackedStringArray = zip.get_files()
	assert_has(files, "info.txt")
	assert_has(files, "save.json")
	var info: String = zip.read_file("info.txt").get_string_from_utf8()
	assert_string_contains(info, SessionLog.build_version())
	assert_string_contains(info, "Система:")
	zip.close()
	assert_string_contains(BugReport.done_words(path), path.get_file())
	assert_string_contains(BugReport.done_words(""), "Не удалось")


func test_old_save_is_kept_before_a_new_game() -> void:
	assert_true(LoopManager.save())
	for old: String in LoopManager.old_saves():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(LoopManager.save_path).get_base_dir().path_join(old))
	var copy: String = LoopManager.archive_old_save()
	assert_true(FileAccess.file_exists(copy), "прежнее прохождение — копией")
	assert_eq(LoopManager.old_saves().size(), 1)
	DirAccess.remove_absolute(copy)


func test_broken_main_with_good_backup() -> void:
	assert_true(LoopManager.save())
	assert_true(LoopManager.save())  # теперь есть и .bak
	var f: FileAccess = FileAccess.open(LoopManager.save_path, FileAccess.WRITE)
	f.store_string("{битый")
	f.close()
	assert_true(LoopManager.backup_only())
	var m: StartMenu = StartMenu.new()
	add_child_autofree(m)
	assert_eq(m._message.text, StartMenu.BACKUP_SAVE)
	assert_false(m._primary.disabled, "резервную копию можно продолжить")


func test_pause_when_window_loses_focus_is_a_setting() -> void:
	assert_true(Settings.pause_unfocused, "по умолчанию включено")


func test_font_is_a_file_in_the_project() -> void:
	const InkRef = preload("res://scenes/exploration/ink.gd")
	assert_true(InkRef.font() is FontFile, "шрифт — файлом, у всех одинаковый")
