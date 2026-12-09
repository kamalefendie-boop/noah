extends RefCounted
## Работа tools/record_paths.gd: план → команды → проверка, что путь приходит к исходу.


static func record_all() -> bool:
	var world: Node = Engine.get_main_loop().root.get_node("World")
	world.call("load_arc")
	var errors: Array = world.get("data_errors")
	if not errors.is_empty():
		for e: Variant in errors:
			printerr("Данные арки: ", e)
		return false
	var all_ok: bool = true
	for p: Dictionary in Paths.load_all():
		if (p["plan"] as Array).is_empty():
			print("%s — без плана, пропускаю" % p["id"])
			continue
		var done: Dictionary = Paths.execute_plan(p)
		var plan_errors: Array = done["errors"]
		if not plan_errors.is_empty():
			all_ok = false
			for e: Variant in plan_errors:
				printerr(e)
			continue
		p["commands"] = done["commands"]
		var result: Dictionary = Paths.run(p)
		var missing: Array = result["missing_keys"]
		if str(result["outcome"]) != str(p["outcome"]) or not missing.is_empty():
			all_ok = false
			printerr("%s — пришёл к «%s» (нужно «%s»), умер: %s, не случились ключи: %s" % [
					p["id"], result["outcome"], p["outcome"], result["died"], missing])
			continue
		_write(str(p["id"]), done["commands"])
		print("%s — записан: %d команд, исход «%s»" % [p["id"], (done["commands"] as Array).size(), result["outcome"]])
	for problem: String in Paths.audit(Paths.load_all()):
		all_ok = false
		printerr("Правило путей: ", problem)
	return all_ok


static func _write(id: String, commands: Array) -> void:
	var file: String = Paths.dir_path() + id + ".json"
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(file))
	d["commands"] = commands
	var f: FileAccess = FileAccess.open(ProjectSettings.globalize_path(file), FileAccess.WRITE)
	f.store_string(JSON.stringify(d, "\t", false) + "\n")
	f.close()
