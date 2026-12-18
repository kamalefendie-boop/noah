class_name BugReport
extends RefCounted
## «Собрать отчёт об ошибке» (#348): один архив на рабочем столе — последний лог сессии, сохранение,
## точка возврата, настройки, стоп-кадр, копии прежних прохождений и сведения о системе. Игроку не нужно
## искать файлы: открывается папка с архивом и пишется, кому его прислать (data/menu.json → report_to).


## Собрать архив; dir_override — куда (тесты). Возвращает путь к архиву или пустую строку.
static func collect(dir_override: String = "") -> String:
	var dir: String = dir_override if dir_override != "" else OS.get_system_dir(OS.SYSTEM_DIR_DESKTOP)
	if dir == "" or not DirAccess.dir_exists_absolute(dir):
		dir = ProjectSettings.globalize_path("user://")
	var stamp: String = Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")
	var path: String = dir.path_join("noah_report_%s.zip" % stamp)
	var zip: ZIPPacker = ZIPPacker.new()
	if zip.open(path) != OK:
		return ""
	_add_text(zip, "info.txt", info())
	var files: Dictionary = {
		"save.json": LoopManager.save_path,
		"save.json.bak": LoopManager.save_path + ".bak",
		"save_point.json": LoopManager.checkpoint_path(),
		"shot.png": LoopManager.shot_path(),
		"settings.json": Settings._path,
	}
	var newest: String = latest_log()
	if newest != "":
		files["session/" + newest.get_file()] = newest
	for old: String in LoopManager.old_saves():
		files["old/" + old] = ProjectSettings.globalize_path(LoopManager.save_path).get_base_dir().path_join(old)
	for entry: String in files:
		_add_file(zip, entry, str(files[entry]))
	zip.close()
	return path


## Сведения для разбора: сборка, система, видеокарта, окно, язык, время.
static func info() -> String:
	var size: Vector2i = DisplayServer.window_get_size() if DisplayServer.get_name() != "headless" else Vector2i.ZERO
	return "\n".join(PackedStringArray([
		"Сборка: " + SessionLog.build_version(),
		"Godot: " + str(Engine.get_version_info().get("string", "")),
		"Система: %s %s" % [OS.get_name(), OS.get_version()],
		"Видеокарта: " + RenderingServer.get_video_adapter_name(),
		"Окно: %dx%d, режим %s" % [size.x, size.y, Settings.window_mode],
		"Язык системы: " + OS.get_locale(),
		"Время: " + Time.get_datetime_string_from_system(),
		"Сохранение: " + LoopManager.save_state(),
	])) + "\n"


## Самый свежий файл лога сессии.
static func latest_log() -> String:
	var dir: String = ProjectSettings.globalize_path(SessionLog.dir if SessionLog.dir != "" else SessionLog.DIR)
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var best: String = ""
	for f: String in DirAccess.get_files_at(dir):
		if f.begins_with("session_") and f.ends_with(".jsonl") and f > best:
			best = f
	return "" if best == "" else dir.path_join(best)


## Кому прислать — data/menu.json → report_to; не задано — «автору игры».
static func report_to() -> String:
	var to: String = str(MenuBackdrop.data().get("report_to", "")).strip_edges()
	return to if to != "" else "автору игры"


## Что сказать игроку после сборки.
static func done_words(path: String) -> String:
	if path == "":
		return "Не удалось собрать отчёт. Открой папку с логами и пришли последний файл session_…jsonl."
	return "Отчёт на рабочем столе: %s.\nПришли его %s и опиши, что случилось." % [path.get_file(), report_to()]


## Показать архив в папке (выделить файл, где это умеет система).
static func show(path: String) -> void:
	if path != "" and DisplayServer.get_name() != "headless":
		OS.shell_show_in_file_manager(path)


static func _add_text(zip: ZIPPacker, entry: String, text: String) -> void:
	zip.start_file(entry)
	zip.write_file(text.to_utf8_buffer())
	zip.close_file()


static func _add_file(zip: ZIPPacker, entry: String, path: String) -> void:
	var full: String = ProjectSettings.globalize_path(path)
	if not FileAccess.file_exists(full):
		return
	zip.start_file(entry)
	zip.write_file(FileAccess.get_file_as_bytes(full))
	zip.close_file()
