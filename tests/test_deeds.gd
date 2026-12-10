extends GutTest
## Поступки и «В этот раз — дальше» (раздел 5, «Поступки»; раздел 16, «Страница «Ной»»; ревью наград
## R6, R7, R8).


func before_each() -> void:
	TestKit.reset()


func test_first_deed_of_each_kind_is_remembered_and_never_rolled_back() -> void:
	assert_eq(Head.deeds, [] as Array[String])
	Actions._finish("ring_alarm")
	assert_eq(Head.deeds, ["raised_alarm"] as Array[String])
	Actions._finish("ring_alarm")
	assert_eq(Head.deeds.size(), 1, "без счётчика: второй раз того же вида не пишется")
	assert_true(World.check(World.compile_conditions(["deed:raised_alarm"], "тест")))
	assert_false(World.check(World.compile_conditions(["deed:framed"], "тест")))
	TestKit.die("debug")
	assert_eq(Head.deeds, ["raised_alarm"] as Array[String], "мир забыл, Ной помнит")


func test_passive_runs_do_not_record_deeds() -> void:
	SnapshotBuilder.building = true
	Actions._finish("ring_alarm")
	SnapshotBuilder.building = false
	assert_eq(Head.deeds, [] as Array[String])


func test_deeds_survive_the_save() -> void:
	Actions._finish("ring_alarm")
	LoopManager.save()
	Head.reset()
	assert_true(LoopManager.load_save_data(SaveFile.read(TestKit.SAVE_PATH)))
	assert_eq(Head.deeds, ["raised_alarm"] as Array[String])


func test_unknown_deed_kind_is_a_data_error() -> void:
	var a: Dictionary = ArcData.load_json("actions.json")
	((a["actions"] as Array)[0] as Dictionary)["deed"] = "no_such_deed"
	ArcData.overlay = {"actions.json": a}
	var errors: Array[String] = []
	Actions.load_arc(errors)
	var found: bool = false
	for e: String in errors:
		found = found or e.contains("no_such_deed")
	assert_true(found, "вид поступка — только из deeds.json")
	ArcData.overlay = {}
	ArcData.clear_cache()
	Actions.load_arc([] as Array[String])


func test_epilogue_sees_the_order_of_reliefs() -> void:
	Head.relieved.assign(["closeness:shchuka", "revenge"])
	assert_true(World.check(World.compile_conditions(["relief:closeness,revenge"], "тест")), "грелся у людей — и зарезал")
	assert_false(World.check(World.compile_conditions(["relief:revenge,closeness"], "тест")))
	assert_true(World.check(World.compile_conditions(["relief:revenge"], "тест")))
	assert_false(World.check(World.compile_conditions(["relief:spite"], "тест")))
	var errors: Array[String] = []
	Rules.compile_conditions(["relief:hugs"], "тест", errors)
	assert_false(errors.is_empty())


# --- «В этот раз — дальше» -------------------------------------------------------

func test_further_mark_when_a_new_chain_or_combat_turn_was_reached() -> void:
	Head.add_chain(["a:x@1", "e:y@2"])
	TestKit.die("debug")
	assert_true(bool(Head.deaths[-1]["further"]), "новая цепочка — дальше")
	TestKit.die("debug")
	assert_false(bool(Head.deaths[-1]["further"]), "ничего нового — пометки нет")
	Head.combat_turns = {"goblin_ravine": 2}
	Head.further += 1  # то же, что делает бой, дожив до третьего хода
	TestKit.die("debug")
	assert_true(bool(Head.deaths[-1]["further"]))
	assert_ne(Hud.further_mark(), "")
	assert_true(Thoughts.rank_of("further") >= 0, "мысль после возврата — вид в таблице")
