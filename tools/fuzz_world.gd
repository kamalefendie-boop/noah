extends SceneTree
## Проверка мира случайной игрой (#438) — без графики:
##   godot_console --headless -s res://tools/fuzz_world.gd
## Из каждой точки возврата обеих арок — случайные команды (ходьба, крадучись, действия, ответы
## в разговоре и на поимке). Один и тот же набор проигрывается дважды подряд и ещё раз с сохранением
## мира в JSON посреди пути: отпечатки раз в минуту должны совпасть (детерминизм, полнота снимка).
## Каждый шаг — проверки (Ной и люди на проходимых клетках, путь без разрывов, внимание в пределах).
## Файлы и мир игры не меняет.
var impl: GDScript


func _work() -> bool:
	return bool(impl.call("run"))


func _initialize() -> void:
	impl = load("res://tools/fuzz_world_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
