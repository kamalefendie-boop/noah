extends SceneTree
## Записать команды путей из их планов (data/<арка>/paths/*.json, поле plan) без графики:
##   godot_console --headless -s res://tools/record_paths.gd
## После каждой правки данных арки, как и снимки: тест 4 проигрывает записанные команды
## и падает, если путь больше не приводит к своему исходу.
## Скрипт сборки грузится во время работы: при запуске через -s автозагрузки
## ещё не видны компилятору этого файла.


func _initialize() -> void:
	var tool: GDScript = load("res://tools/record_paths_impl.gd")
	var ok: bool = tool.call("record_all")
	quit(0 if ok else 1)
