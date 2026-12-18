extends SceneTree
## Проверка «мир без Ноя» (#303) без графики — для заглушек тестов и всех арок игры:
##   godot_console --headless -s res://tools/no_noah.gd [-- --seeds=3 --days=60]
## Арка от начала до своего конца на нескольких зёрнах мира, Ноя в мире нет. Отчёт — только числа
## (содержание серой арки автору не пересказывать). Ничего не сохраняет.


func _initialize() -> void:
	var seeds: int = 3
	var days: int = 60
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			seeds = maxi(1, int(a.trim_prefix("--seeds=")))
		elif a.begins_with("--days="):
			days = maxi(1, int(a.trim_prefix("--days=")))
	var runner: GDScript = load("res://tools/no_noah_run.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	var all_ok: bool = true
	arcs.call("run", func() -> bool:
		for i: int in range(seeds):
			var label: String = "зерно арки" if i == 0 else "зерно %d" % i
			var r: Dictionary = runner.call("run", "" if i == 0 else str(1000 + i), days)
			if not (r["errors"] as Array).is_empty():
				print("  %s: ошибки данных — %d" % [label, (r["errors"] as Array).size()])
				all_ok = false
				continue
			print("  " + str(runner.call("line", label, r)))
			if bool(r["stuck"]):
				all_ok = false
		return true)
	quit(0 if all_ok else 1)
