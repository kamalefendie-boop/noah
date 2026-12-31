extends SceneTree
## Отчёт о звуке (#334): godot_console --headless -s res://tools/sound_report.gd
## Какие события со звуком, какие молчат, лишние файлы (опечатка в имени) и файлы без лицензии.

## Скрипт звука грузится во время работы: при запуске через -s автозагрузки ещё не видны компилятору.


func _initialize() -> void:
	var sfx: GDScript = load("res://scenes/sfx.gd")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(sfx.get_script_constant_map()["DATA"])))
	var events: Dictionary = (parsed as Dictionary).get("events", {}) if parsed is Dictionary else {}
	var found: Dictionary = sfx.call("scan", str(sfx.get_script_constant_map()["ROOT"]))
	var r: Dictionary = sfx.call("report", found, events, sfx.call("licensed_files"))
	print("Звук: событий %d, со звуком %d, молчат %d." % [events.size(), (r["ready"] as Array).size(),
			(r["silent"] as Array).size()])
	for e: String in r["ready"]:
		# Как в Sfx._take: явное поле files важнее старых файлов под именем события.
		var key: String = str((events[e] as Dictionary).get("files", e))
		var n: String = "%d файл(ов)" % (found[key] as Array).size() if found.has(key) else "файлы поверхностей"
		print("  ✓ %s — %s: %s" % [e, n, (events[e] as Dictionary).get("what", "")])
	for e: String in r["silent"]:
		print("  · %s молчит — %s" % [e, (events[e] as Dictionary).get("what", "")])
	for path: String in r["stray"]:
		print("  ? лишний файл (нет такого события — опечатка?): %s" % path)
	for path: String in r["unlicensed"]:
		print("  ! нет строки в LICENSES.csv: %s" % path)
	quit()
