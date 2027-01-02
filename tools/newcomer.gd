extends SceneTree
## Новичок без знаний: от точки ноль до первой смерти, не дольше двух с половиной дней (#756) — без графики:
##   godot_console --headless -s res://tools/newcomer.gd
##   godot_console --headless -s res://tools/newcomer.gd -- --arc=srok --text   (что пропустил — кодами: спойлеры!)
## Четыре привычки: слушается, сидит у подстилки, бродит, подходит к людям. Печатает, когда игрок умер впервые,
## сколько приказов получил, сколько событий с репликами услышал и пропустил и самую долгую тишину в секундах
## игры на ×1. Мир и файлы не меняет.
var impl: GDScript


func _work() -> bool:
	var only: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--arc="):
			only = arg.trim_prefix("--arc=")
	return bool(impl.call("run", OS.get_cmdline_user_args().has("--text"), only))


func _initialize() -> void:
	impl = load("res://tools/newcomer_impl.gd")
	var arcs: GDScript = load("res://tools/each_arc.gd")
	arcs.call("run", _work)
	quit(0)
