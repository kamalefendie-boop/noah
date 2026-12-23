extends SceneTree
## Окупается ли смерть: что даёт Ною память прошлых жизней — без графики:
##   godot_console --headless -s res://tools/payback.gd
##   godot_console --headless -s res://tools/payback.gd -- --text   (с кодами и строками: спойлеры!)
## Ной четырёх характеров играет по нескольку жизней подряд. По каждой жизни: сколько в ней нового, сколько
## повторов, самый долгий промежуток без нового, что открыло знание прошлых жизней (действия, ответы,
## разговоры, которых без этой памяти не было бы) и когда впервые. В конце — поступки без ответа мира.
## Без --text содержание арки не печатается. Мир и файлы игры не меняет.
var impl: GDScript


func _work() -> bool:
	return bool(impl.call("run", OS.get_cmdline_user_args().has("--text")))


func _initialize() -> void:
	impl = load("res://tools/payback_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
