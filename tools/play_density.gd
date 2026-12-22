extends SceneTree
## Плотность игры арки (#483) — без графики:
##   godot_console --headless -s res://tools/play_density.gd
##   godot_console --headless -s res://tools/play_density.gd -- --text   (со строками: спойлеры!)
## Любопытный Ной без знаний прошлых жизней: идёт по поручениям, в свободное время подходит к людям.
## По дням — сколько раз он что-то услышал, подумал и узнал, самый долгий пустой промежуток в секундах
## игры на ×1 и сколько минут играл. Без --text содержание арки не печатается. Мир и файлы не меняет.
var impl: GDScript


func _work() -> bool:
	return bool(impl.call("run", OS.get_cmdline_user_args().has("--text")))


func _initialize() -> void:
	impl = load("res://tools/play_density_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
