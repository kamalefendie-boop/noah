extends GutTest
## Причина смерти = способ + исполнитель (каркас 14.12, раздел 2; #116).


func before_each() -> void:
	TestKit.reset()


func _die(cause: String, by: String = "") -> void:
	LoopManager.die(cause, LoopManager.NO_CELL, by)
	World.step()


func test_pair_is_written_to_the_death_record() -> void:
	_die("hanged", "horst")
	var d: Dictionary = Head.deaths[-1]
	assert_eq(str(d["way"]), "noose")
	assert_eq(str(d["by"]), "horst")


## Запасной killer — только для старых данных (серая арка до перевода); у заглушек его нет (сторож, #181).
func _with_old_killer(cause: String, who: String) -> void:
	var deaths: Dictionary = (ArcData.load_json("deaths.json") as Dictionary).duplicate(true)
	(deaths["causes"][cause] as Dictionary)["killer"] = who
	ArcData.overlay["deaths.json"] = deaths


func test_no_executor_falls_back_to_killer_then_unknown() -> void:
	_die("beaten_sivy")
	assert_eq(str(Head.deaths[-1]["by"]), LoopManager.UNKNOWN, "у заглушек killer нет — без исполнителя неизвестный")
	TestKit.wait_unfrozen()
	_with_old_killer("beaten_sivy", "sivy")
	_die("beaten_sivy")
	assert_eq(str(Head.deaths[-1]["by"]), "sivy", "запасной killer из deaths.json")
	TestKit.wait_unfrozen()
	_die("goblin_arrow")
	assert_eq(str(Head.deaths[-1]["by"]), LoopManager.UNKNOWN, "никто не назван — неизвестный")


func test_novelty_is_by_pair_not_by_cause_code() -> void:
	_die("goblin_blade", "kind:goblin")
	assert_true(bool(Head.deaths[-1]["new"]))
	TestKit.wait_unfrozen()
	_die("goblin_spear", "kind:goblin")
	assert_false(bool(Head.deaths[-1]["new"]), "другой код, тот же клинок того же гоблина — не новая")
	TestKit.wait_unfrozen()
	_die("goblin_blade", LoopManager.UNKNOWN)
	assert_true(bool(Head.deaths[-1]["new"]), "тот же клинок, но Ной не видел кто — новая пара")


func test_mortal_grudge_goes_to_the_executor() -> void:
	_die("goblin_blade", "yon")
	assert_true(Development.has_grudge("yon", "mortal"), "убил человек — обида на него")
	TestKit.wait_unfrozen()
	_die("goblin_blade", "kind:goblin")
	assert_eq(Head.grudges.size(), 1, "безымянному обиды нет")


func test_death_condition_by_way_and_pair() -> void:
	_die("flogged", "horst")
	for key: String in ["flogged", "beating", "beating:horst"]:
		assert_true(Rules.check(Rules.compile_conditions(["death:" + key], "тест", [] as Array[String])), key)
	assert_false(Rules.check(Rules.compile_conditions(["death:beating:sivy"], "тест", [] as Array[String])))


func test_die_and_wound_effects_take_an_executor() -> void:
	var errors: Array[String] = []
	Rules.compile_effects(["die:hanged,horst", "wound:1,beaten_patrol,kind:goblin"], "тест", errors)
	assert_eq(errors, [] as Array[String])
	Rules.compile_effects(["die:hanged,nobody"], "тест", errors)
	assert_eq(errors.size(), 1, "неизвестный исполнитель — ошибка загрузки")
	Rules.apply(Rules.compile_effects(["die:hanged,horst"], "тест", [] as Array[String]))
	World.step()
	assert_eq(str(Head.deaths[-1]["by"]), "horst")


func test_poison_remembers_who_wounded() -> void:
	WorldState.poison(1, "poison", "kind:goblin")
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.cure_poison()
	WorldState.restore(saved)
	assert_eq(WorldState.poison_by, "kind:goblin", "переживает сохранение")
	while Head.deaths.is_empty():
		World.step()
	assert_eq(str(Head.deaths[-1]["way"]), "poison")
	assert_eq(str(Head.deaths[-1]["by"]), "kind:goblin")


func test_old_save_records_read_as_pairs() -> void:
	_with_old_killer("beaten_sivy", "sivy")
	Head.deaths = [{"cause": "beaten_sivy", "step": 0, "x": 0, "y": 0, "from": "", "to": "", "new": true}]
	assert_true(Head.has_died_by("beating", "sivy"), "старая запись: способ из причины, исполнитель — killer")
