extends GutTest
## Сводка логов тестеров (#378): папки и архивы собираются по тестерам, одна сессия считается один раз,
## повтор пути в выборы не идёт.

const ROOT: String = "user://test_log_digest/"


func before_each() -> void:
	_clean(ProjectSettings.globalize_path(ROOT))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + "anna/session_logs"))


func after_each() -> void:
	_clean(ProjectSettings.globalize_path(ROOT))


func _clean(path: String) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	for sub: String in d.get_directories():
		_clean(path.path_join(sub))
	for f: String in d.get_files():
		d.remove(f)
	DirAccess.remove_absolute(path)


func _jsonl(lines: Array) -> String:
	var out: PackedStringArray = []
	for l: Variant in lines:
		out.append(JSON.stringify(l))
	return "\n".join(out) + "\n"


func _write(path: String, text: String) -> void:
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(path), FileAccess.WRITE)
	f.store_string(text)
	f.close()


func test_folders_and_archives_make_one_summary() -> void:
	var anna: String = _jsonl([
		{"t": 0.0, "kind": "session_start", "build": "b7"},
		{"t": 30.0, "kind": "say", "dialogue": "talk", "option": "yes", "react_s": 4.0},
		{"t": 31.0, "kind": "say", "dialogue": "talk", "option": "yes", "react_s": 1.0, "replay": true},
		{"t": 60.0, "kind": "death", "cause": "fall", "life_s": 60.0},
		{"t": 70.0, "kind": "cards", "cards": [{"skill": "stealth"}, {"skill": "speech"}]},
		{"t": 75.0, "kind": "card_taken", "skill": "stealth", "blind": false, "think_s": 5.0},
		{"t": 90.0, "kind": "screen_time", "seconds": {"world": 80.0, "cards": 10.0}},
		{"t": 120.0, "kind": "exit", "screen": "world"},
	])
	_write(ROOT + "anna/session_logs/session_1.jsonl", anna)
	var bob: String = _jsonl([
		{"t": 0.0, "kind": "session_start", "build": "b7"},
		{"t": 20.0, "kind": "say", "dialogue": "talk", "option": "yes", "react_s": 1.0},
		{"t": 50.0, "kind": "breakdown", "voluntary": true, "think_s": 3.0},
		{"t": 55.0, "kind": "menu", "what": "pause_close", "by": "esc"},
		{"t": 60.0, "kind": "exit", "screen": "journal"},
	])
	var zip: ZIPPacker = ZIPPacker.new()
	assert_eq(zip.open(ProjectSettings.globalize_path(ROOT + "bob.zip")), OK)
	zip.start_file("session/session_2.jsonl")
	zip.write_file(bob.to_utf8_buffer())
	zip.close_file()
	zip.start_file("info.txt")
	zip.write_file("сборка b7".to_utf8_buffer())
	zip.close_file()
	zip.close()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(ROOT + "bob"))
	_write(ROOT + "bob/session_2.jsonl", bob)  # та же сессия ещё и папкой — один раз
	var sessions: Dictionary = LogDigest.collect(ProjectSettings.globalize_path(ROOT))
	assert_eq(sessions.keys().size(), 2)
	assert_eq((sessions["bob"] as Dictionary).size(), 1, "сессия из папки и из архива — одна")
	var d: Dictionary = LogDigest.digest(sessions)
	var talk: Dictionary = (d["says"] as Dictionary)["talk · yes"]
	assert_eq(int(talk["n"]), 2, "повтор пути в выборы не идёт")
	assert_eq((talk["who"] as Dictionary).size(), 2)
	assert_eq(int(talk["quick"]), 1)
	assert_eq(int(((d["cards"] as Dictionary)["speech"] as Dictionary)["offered"]), 1)
	assert_eq(int(((d["cards"] as Dictionary)["stealth"] as Dictionary)["taken"]), 1)
	assert_eq(int((d["totals"] as Dictionary)["voluntary"]), 1)
	var text: String = LogDigest.markdown(d)
	assert_string_contains(text, "| anna | 1 | 2 | 1 | 60.0 | 0 | — | b7 |")
	assert_string_contains(text, "| talk · yes | 2 | 2 | 2.5 | 1 |")
	assert_string_contains(text, "| stealth | 1 | 1 | 0 | 5.0 |")
	assert_string_contains(text, "| pause_close (esc) | 1 |")
	assert_eq(text, LogDigest.markdown(LogDigest.digest(LogDigest.collect(ProjectSettings.globalize_path(ROOT)))),
			"сводка одна и та же при каждом запуске")


func test_empty_folder_has_nothing() -> void:
	assert_true(LogDigest.collect(ProjectSettings.globalize_path(ROOT)).is_empty(), "пустые папки — нет тестеров")
	assert_true(LogDigest.collect("user://нет_такой_папки/").is_empty())
