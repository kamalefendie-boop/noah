extends SceneTree
## Сколько раз Ноя замечают и ловят на путях арок (#436, подгонка чисел стелса) — без графики:
##   godot_console --headless -s res://tools/stealth_report.gd
## Проигрывает записанные пути заглушек тестов и всех арок игры и печатает по каждому пути:
## «?» (обернулся), ушёл после «?», поймали, погони. Мир и файлы арок не меняет.
## Скрипт грузится во время работы: при запуске через -s автозагрузки ещё не видны компилятору.


func _initialize() -> void:
	var tool: GDScript = load("res://tools/stealth_report_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	var ok: bool = arcs.call("run", func() -> bool: return tool.call("report"))
	quit(0 if ok else 1)
