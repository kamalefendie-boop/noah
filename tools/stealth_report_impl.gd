extends RefCounted
## Работа stealth_report.gd: проиграть пути и сосчитать события стелса из Trace («notice»).

const PHASES: Array[String] = ["glance", "reset", "caught", "chase"]


static func report() -> bool:
	var root: Window = Engine.get_main_loop().root
	root.get_node("LoopManager").call("reset", "user://tool_save.json")
	root.get_node("Outcomes").call("reset", "user://tool_gift_memory.json")
	var keep: Callable = Trace.sink
	var counts: Dictionary = {}
	Trace.sink = func(event: String, args: Array) -> void:
		if event == "notice" and args.size() >= 2:
			counts[str(args[1])] = int(counts.get(str(args[1]), 0)) + 1
	var total: Dictionary = {}
	var rows: int = 0
	print("путь  ?  ушёл  поймали  погони  исход")
	for p: Dictionary in Paths.load_all():
		if (p["commands"] as Array).is_empty():
			continue
		counts.clear()
		var done: Dictionary = Paths.run(p)
		var line: Array[String] = [str(p["id"])]
		for ph: String in PHASES:
			line.append(str(int(counts.get(ph, 0))))
			total[ph] = int(total.get(ph, 0)) + int(counts.get(ph, 0))
		line.append(str(done.get("outcome", "")))
		print("  ".join(line))
		rows += 1
	Trace.sink = keep
	print("итого по %d путям: ? %d, ушёл %d, поймали %d, погони %d" % [rows, int(total.get("glance", 0)),
			int(total.get("reset", 0)), int(total.get("caught", 0)), int(total.get("chase", 0))])
	return true
