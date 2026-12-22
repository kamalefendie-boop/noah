extends SceneTree
## Проверка петли случайной игрой (#471) — без графики:
##   godot_console --headless -s res://tools/fuzz_loop.gd
## Несколько жизней подряд одной игрой: мир, разговоры, бои, смерть и возврат, карты, срыв (в том числе
## добровольный), «Повторить путь», «Прощающий режим». Один и тот же набор проигрывается дважды и ещё
## раз с сохранениями в разных местах. Сохранение — как в игре (LoopManager.save_data и load_save_data),
## и между записью и загрузкой идёт чужая игра: всё, что осталось в памяти, а не в файле, вылезет.
## Отпечатки мира и головы должны совпасть. Файлы и мир игры не меняет.
var impl: GDScript


func _work() -> bool:
	return bool(impl.call("run"))


func _initialize() -> void:
	impl = load("res://tools/fuzz_loop_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
