class_name SaveFile
extends RefCounted
## Одно сохранение, всегда целиком: через временный файл и переименование,
## прошлая версия остаётся как .bak. Обрыв записи не портит единственное сохранение.
## Сохранение смерти (no_return) прошлую версию в .bak не оставляет: в .bak ложится то же, что в
## основном файле, иначе битый основной файл вернул бы мир, где Ной ещё жив (аудит 11.12, Д3).


## При повторе LoopManager уже сообщил об ошибке. Остальные файлы пишут ошибки как обычно.
static func write(path: String, data: Dictionary, no_return: bool = false, report_error: bool = true,
		keep_backup: bool = false) -> Error:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var tmp: String = abs_path + ".tmp"
	var bak: String = abs_path + ".bak"
	var text: String = JSON.stringify(data, "", true)  # без отступов: короче и быстрее (аудит Fable 11 декабря 2026, П2)
	var err_tmp: Error = _store(tmp, text, report_error)
	if err_tmp != OK:
		return err_tmp
	# После загрузки из .bak старый основной файл непригоден. Заменяем его
	# готовым .tmp, не вытесняя единственную исправную копию.
	if not keep_backup and FileAccess.file_exists(abs_path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var err_bak: Error = DirAccess.rename_absolute(abs_path, bak)
		if err_bak != OK:
			if report_error:
				push_error("SaveFile: не переименовать %s в .bak" % abs_path)
			return err_bak
	var err: Error = DirAccess.rename_absolute(tmp, abs_path)
	if err != OK:
		if report_error:
			push_error("SaveFile: не переименовать %s" % tmp)
		return err
	if no_return and FileAccess.file_exists(bak):
		# Основной файл уже новый и целый; .bak — тот же мир (через свой временный файл).
		var bak_tmp: String = bak + ".tmp"
		if _store(bak_tmp, text) == OK:
			DirAccess.remove_absolute(bak)
			if DirAccess.rename_absolute(bak_tmp, bak) != OK:
				push_error("SaveFile: не переименовать %s" % bak_tmp)
		else:
			DirAccess.remove_absolute(bak)  # лучше без .bak, чем с миром до смерти
	return OK


static func _store(p: String, text: String, report_error: bool = true) -> Error:
	var f: FileAccess = FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		var open_error: Error = FileAccess.get_open_error()
		if report_error:
			push_error("SaveFile: не открыть %s" % p)
		return open_error
	var written: bool = f.store_string(text)
	f.flush()
	var err: Error = f.get_error()
	f.close()
	if not written or err != OK:
		if report_error:
			push_error("SaveFile: не записать %s" % p)
		return err if err != OK else ERR_FILE_CANT_WRITE
	return OK


## Прочитать сохранение; если основной файл битый или пропал — .bak. Пусто, если нет ни того, ни другого.
## Для прохождения LoopManager проверяет содержимое каждого файла отдельно.
static func read(path: String, allow_backup: bool = true) -> Dictionary:
	var abs_path: String = ProjectSettings.globalize_path(path)
	for p: String in [abs_path, abs_path + ".bak"]:
		if FileAccess.file_exists(p):
			var json: JSON = JSON.new()
			if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary:
				return json.data
			push_warning("SaveFile: битый файл %s" % p)
		if not allow_backup:
			break
	return {}


static func remove_all(path: String) -> void:
	var abs_path: String = ProjectSettings.globalize_path(path)
	for p: String in [abs_path, abs_path + ".bak", abs_path + ".tmp", abs_path + ".bak.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
