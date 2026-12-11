class_name SaveFile
extends RefCounted
## Одно сохранение, всегда целиком: через временный файл и переименование,
## прошлая версия остаётся как .bak. Обрыв записи не портит единственное сохранение.


static func write(path: String, data: Dictionary) -> Error:
	var abs_path: String = ProjectSettings.globalize_path(path)
	var tmp: String = abs_path + ".tmp"
	var bak: String = abs_path + ".bak"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		push_error("SaveFile: не открыть %s" % tmp)
		return FileAccess.get_open_error()
	f.store_string(JSON.stringify(data, "", true))  # без отступов: короче и быстрее (аудит Fable 11 декабря 2026, П2)
	f.close()
	if FileAccess.file_exists(abs_path):
		if FileAccess.file_exists(bak):
			DirAccess.remove_absolute(bak)
		var err_bak: Error = DirAccess.rename_absolute(abs_path, bak)
		if err_bak != OK:
			push_error("SaveFile: не переименовать %s в .bak" % abs_path)
			return err_bak
	var err: Error = DirAccess.rename_absolute(tmp, abs_path)
	if err != OK:
		push_error("SaveFile: не переименовать %s" % tmp)
	return err


## Прочитать сохранение; если основной файл битый или пропал — .bak. Пусто, если нет ни того, ни другого.
static func read(path: String) -> Dictionary:
	var abs_path: String = ProjectSettings.globalize_path(path)
	for p: String in [abs_path, abs_path + ".bak"]:
		if FileAccess.file_exists(p):
			var json: JSON = JSON.new()
			if json.parse(FileAccess.get_file_as_string(p)) == OK and json.data is Dictionary:
				return json.data
			push_warning("SaveFile: битый файл %s" % p)
	return {}


static func remove_all(path: String) -> void:
	var abs_path: String = ProjectSettings.globalize_path(path)
	for p: String in [abs_path, abs_path + ".bak", abs_path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
