extends GutTest
## Пути к исходам (тест 4): каждый путь приходит к своему исходу и его ключи случаются;
## у каждого исхода минимум два несводимых пути; из начала арки есть путь к каждому исходу (#137);
## записанные команды не устарели относительно плана.


func before_each() -> void:
	TestKit.reset()


func test_every_path_reaches_its_outcome() -> void:
	var paths: Array[Dictionary] = Paths.load_all()
	assert_gt(paths.size(), 0)
	var errors: Array[String] = []
	Paths.check_data(paths, errors)
	assert_eq(errors, [] as Array[String])
	for p: Dictionary in paths:
		var r: Dictionary = Paths.run(p)
		assert_eq(r["outcome"], p["outcome"], "путь %s" % p["id"])
		assert_false(bool(r["died"]), "путь %s: Ной не умирает" % p["id"])
		assert_eq(r["missing_keys"], [] as Array[String], "путь %s: ключи случились" % p["id"])


func test_paths_follow_the_rule() -> void:
	assert_eq(Paths.audit(Paths.load_all()), [] as Array[String])


func test_recorded_commands_match_the_plans() -> void:
	for p: Dictionary in Paths.load_all():
		if (p["plan"] as Array).is_empty():
			continue
		var done: Dictionary = Paths.execute_plan(p)
		assert_eq(done["errors"], [] as Array[String], "план %s" % p["id"])
		assert_eq(JSON.stringify(done["commands"]), JSON.stringify(p["commands"]),
				"команды пути %s устарели: godot_console --headless -s res://tools/record_paths.gd" % p["id"])


func test_audit_catches_a_single_path() -> void:
	var one: Array[Dictionary] = []
	for p: Dictionary in Paths.load_all():
		if p["outcome"] == "averted" and (p["keys"] as Array).has("action:douse_lantern"):
			one.append(p)
	var problems: Array[String] = Paths.audit(one)
	assert_false(problems.is_empty())


func test_audit_wants_every_outcome_from_the_start() -> void:
	var later: Array[Dictionary] = []
	for p: Dictionary in Paths.load_all():
		if p["from"] != ArcData.first_point_id() or p["outcome"] != "averted":
			later.append(p)
	assert_true(", ".join(Paths.audit(later)).contains("из начала арки нет пути к исходу «averted»"))
