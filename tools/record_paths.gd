extends SceneTree
## Записать команды путей из их планов (data/<арка>/paths/*.json, поле plan) без графики —
## у заглушек тестов и у всех арок игры:
##   godot_console --headless -s res://tools/record_paths.gd
## После каждой правки данных арки, как и снимки: тест 4 проигрывает записанные команды
## и падает, если путь больше не приводит к своему исходу.
## Скрипт сборки грузится во время работы: при запуске через -s автозагрузки
## ещё не видны компилятору этого файла.


func _initialize() -> void:
	var tool: GDScript = load("res://tools/record_paths_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	var ok: bool = arcs.call("run", func() -> bool: return tool.call("record_all"))
	quit(0 if ok else 1)
