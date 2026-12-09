extends SceneTree
## Пересборка канонических снимков точек возврата без графики:
##   godot_console --headless -s res://tools/rebuild_snapshots.gd
## Скрипт сборки грузится во время работы: при запуске через -s автозагрузки
## ещё не видны компилятору этого файла.


func _initialize() -> void:
	var builder: GDScript = load("res://core/snapshot_builder.gd")
	var ok: bool = builder.call("rebuild_and_write")
	print("Снимки пересобраны." if ok else "Ошибка: снимки не пересобраны.")
	quit(0 if ok else 1)
