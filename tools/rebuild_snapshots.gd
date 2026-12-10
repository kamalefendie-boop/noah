extends SceneTree
## Пересборка канонических снимков точек возврата без графики — у заглушек тестов и у всех арок игры:
##   godot_console --headless -s res://tools/rebuild_snapshots.gd
## Скрипт сборки грузится во время работы: при запуске через -s автозагрузки
## ещё не видны компилятору этого файла.


func _initialize() -> void:
	var builder: GDScript = load("res://core/snapshot_builder.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	var ok: bool = arcs.call("run", func() -> bool: return builder.call("rebuild_and_write"))
	print("Снимки пересобраны." if ok else "Ошибка: снимки не пересобраны.")
	quit(0 if ok else 1)
