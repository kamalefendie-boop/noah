extends SceneTree
## Проверка боя случайной игрой (#468) — без графики:
##   godot_console --headless -s res://tools/fuzz_combat.gd
## Каждый бой обеих арок с первой точки возврата: случайные ходы Ноя (шаг, удар, бросок, поворот,
## затаиться, конец хода, ответ на хватку). Набор проигрывается дважды подряд и ещё раз с сохранением
## мира в JSON посреди боя: отпечатки после каждой команды должны совпасть (детерминизм, полнота
## снимка). Каждую команду — проверки: бойцы на проходимых клетках, двое на одной клетке не стоят.
## Файлы и мир игры не меняет.
var impl: GDScript


func _work() -> bool:
	return bool(impl.call("run"))


func _initialize() -> void:
	impl = load("res://tools/fuzz_combat_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
