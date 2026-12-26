extends SceneTree
## Симуляция боя ботом (#650) — без графики. Как запускать и читать — tools/README.md:
##   godot_console --headless -s res://tools/fight_sim.gd -- --fight=duel --style=throw --runs=12
##   godot_console --headless -s res://tools/fight_sim.gd -- --arc=srok --first=noah
##   godot_console --headless -s res://tools/fight_sim.gd -- --duels
## Здесь — параметры и таблица. Бот и сами бои — fight_sim_styles.gd: он грузится во время работы, потому
## что при запуске через -s автозагрузки ещё не видны компилятору этого файла.

const PLAY: String = "res://tools/fight_sim_styles.gd"
const DEFAULTS: Dictionary = {
	"fight": "all", "style": "all", "runs": 12, "turns": 30, "aim": 80, "memory": false,
	"arc": "", "first": "", "duels": false, "pairs": "main", "sizes": "1,2,3", "profile": "user://fight_sim/",
}


func _initialize() -> void:
	_work.call_deferred()  # автозагрузки уже в дереве


func _work() -> void:
	var opts: Dictionary = options(OS.get_cmdline_user_args())
	quit(0 if run(opts, func(text: String) -> void: print(text)) else 1)


## Параметры вида --имя=значение; --memory и --duels — без значения. Незнакомое — в opts.error.
static func options(args: PackedStringArray) -> Dictionary:
	var out: Dictionary = DEFAULTS.duplicate()
	for arg: String in args:
		var key: String = arg.trim_prefix("--").get_slice("=", 0)
		var value: String = arg.get_slice("=", 1) if arg.contains("=") else ""
		if not arg.begins_with("--") or not DEFAULTS.has(key):
			out["error"] = "Нет такого параметра: %s. Есть: --%s" % [arg, ", --".join(PackedStringArray(DEFAULTS.keys()))]
		elif DEFAULTS[key] is bool:
			out[key] = value != "no"
		elif DEFAULTS[key] is int:
			if not value.is_valid_int() or value.to_int() < (0 if key == "aim" else 1):
				out["error"] = "--%s — целое число, а не «%s»" % [key, value]
			else:
				out[key] = value.to_int()
		else:
			out[key] = value
	return out


## Весь прогон. out получает текст кусками — по таблице на бой. Одинаковые параметры — одинаковый текст.
static func run(opts: Dictionary, out: Callable) -> bool:
	if opts.has("error"):
		out.call(str(opts["error"]))
		return false
	var play: GDScript = load(PLAY)
	var wrong: String = str(play.call("check", opts))
	if wrong != "":
		out.call(wrong)
		return false
	play.call("enter", str(opts["profile"]), str(opts["arc"]), str(opts["first"]))
	if bool(opts["duels"]):
		out.call("Бои без Ноя: по %d на строку, застрял — идёт дольше %d ходов\n" % [opts["runs"], opts["turns"]])
		out.call(table(play.call("duel_head"), play.call("duel_rows", opts)))
	else:
		out.call("%s: по %d на строку, застрял — идёт дольше %d ходов, меткость %d%%\n"
				% ["Ной помнит бой" if opts["memory"] else "Ной боя не помнит", opts["runs"], opts["turns"], opts["aim"]])
		for id: String in play.call("fights", str(opts["fight"])):
			out.call("### %s" % play.call("fight_title", id))
			var skip: String = str(play.call("skipped", id))
			out.call((skip if skip != "" else table(play.call("head"), play.call("rows", id, opts))) + "\n")
	play.call("leave", str(opts["profile"]))
	return true


## Таблица Markdown, выровненная для терминала. Короткая строка дополняется пустыми клетками.
static func table(head: Array[String], rows: Array[Array]) -> String:
	var width: Array[int] = []
	for i: int in head.size():
		var w: int = head[i].length()
		for row: Array in rows:
			w = maxi(w, str(row[i]).length() if i < row.size() else 0)
		width.append(w)
	var lines: PackedStringArray = [_line(head, width), "|"]
	for w: int in width:
		lines[1] += "-".repeat(w + 2) + "|"
	for row: Array in rows:
		lines.append(_line(row, width))
	return "\n".join(lines)


static func _line(row: Array, width: Array[int]) -> String:
	var text: String = "|"
	for i: int in width.size():
		text += " " + (str(row[i]) if i < row.size() else "").rpad(width[i]) + " |"
	return text
