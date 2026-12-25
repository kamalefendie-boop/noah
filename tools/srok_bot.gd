extends SceneTree
## Бот проходит арку «Срок» без графики: доходит ли до конца, где встаёт время, что ни разу не случилось.
##   godot_console --headless -s res://tools/srok_bot.gd -- --point=rp4 --seed=1 --runs=5
## Точка — код из data/srok/return_points.json (rp0 — начало). «встало» в итоге — ошибка: время не идёт.
## Печатает только коды и числа. Мир и файлы игры не меняет.


func _initialize() -> void:
	(load("res://tools/srok_bot_impl.gd") as GDScript).new().call("run")
	quit()
