extends RefCounted
## Для команд без графики: выполнить работу для заглушек тестов (ArcData.TEST_ARC) и для каждой
## арки игры из data/arcs.json. Арка игры — серая (её содержание автору не пересказывать).


static func run(work: Callable) -> bool:
	var all_ok: bool = true
	var world: Node = (Engine.get_main_loop() as SceneTree).root.get_node("World")
	var configs: Array = [{"override": [ArcData.TEST_ARC.duplicate()], "id": str(ArcData.TEST_ARC["id"])}]
	ArcData.arcs_override = []
	for a: Dictionary in ArcData.arcs():
		configs.append({"override": [], "id": str(a["id"])})
	for c: Dictionary in configs:
		ArcData.arcs_override = c["override"]
		ArcData.clear_cache()
		ArcData.use_arc(str(c["id"]))
		print("— %s" % ArcData.dir())
		world.call("load_arc")
		if not bool(work.call()):
			all_ok = false
	ArcData.arcs_override = []
	return all_ok
