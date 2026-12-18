extends SceneTree
## Сводка логов тестеров (#378):
##   godot_console --headless -s res://tools/log_summary.gd -- "C:\путь\к\папке"
## В папку — по папке или архиву на тестера (папка session_logs целиком или архив «Сообщить об ошибке»;
## имя папки или архива — имя тестера в сводке). Сводка пишется туда же: summary.md.


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("Укажи папку с логами: godot_console --headless -s res://tools/log_summary.gd -- \"C:\\папка\"")
		quit(1)
		return
	var folder: String = args[0]
	var digest: GDScript = load("res://tools/log_digest.gd")
	var sessions: Dictionary = digest.call("collect", folder)
	if sessions.is_empty():
		print("В папке нет логов (session_*.jsonl или архивов отчёта): ", folder)
		quit(1)
		return
	var text: String = digest.call("markdown", digest.call("digest", sessions))
	var path: String = folder.path_join("summary.md")
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		print("Не удалось записать ", path)
		quit(1)
		return
	f.store_string(text)
	f.close()
	var count: int = 0
	for tester: String in sessions:
		count += (sessions[tester] as Dictionary).size()
	print("Тестеров %d, сессий %d. Сводка: %s" % [sessions.size(), count, path])
	quit()
