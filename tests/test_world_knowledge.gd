extends GutTest
## Знание в мире (раздел 8): выслеженный распорядок — пунктир к следующей точке при наведении;
## известное «слово» — значок над человеком. Только показ поверх Head.


func before_each() -> void:
	TestKit.reset()


func _fact_with(key: String) -> Dictionary:
	for f: Variant in ArcData.facts():
		if (f as Dictionary).has(key):
			return f
	return {}


func test_routine_is_known_only_after_the_fact() -> void:
	var f: Dictionary = _fact_with("routine_of")
	assert_false(f.is_empty(), "в заглушках есть факт с распорядком")
	var who: String = str(f["routine_of"])
	assert_false(Knowledge.routine_known(who))
	Knowledge.learn(str(f["id"]))
	assert_true(Knowledge.routine_known(who))
	TestKit.die("debug")
	assert_true(Knowledge.routine_known(who), "знание — в голове, мир откатился")


func test_next_cell_is_where_the_schedule_goes_next() -> void:
	var who: String = str(_fact_with("routine_of")["routine_of"])
	var s: int = WorldState.step
	var cur: int = Schedules.active_entry(who, s)
	var next: Vector2i = Schedules.next_cell(who, s)
	assert_ne(next, Vector2i(-1, -1), "в ближайшие сутки человек куда-то пойдёт")
	if cur >= 0:
		assert_ne(next, Schedules.target_cell(who, Schedules.entries[who][cur]))
	assert_eq(Schedules.next_cell(who, s), next, "одно и то же — без случайности и без шага мира")


func test_word_and_routine_must_name_a_person() -> void:
	var f: Dictionary = ArcData.load_json("facts.json")
	((f["facts"] as Array)[0] as Dictionary)["word_for"] = "nobody_here"
	ArcData.overlay = {"facts.json": f}
	var errors: Array[String] = []
	Knowledge.load_arc(errors)
	assert_true(errors.any(func(e: String) -> bool: return e.contains("nobody_here")))
	ArcData.overlay = {}
	ArcData.clear_cache()
	Knowledge.load_arc([] as Array[String])
