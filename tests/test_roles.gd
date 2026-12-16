extends GutTest
## Роли, шаг 1 (#126): общий список ролей (data/roles.json), сюжет назначает людей (npcs.json → roles);
## данные ссылаются на роль («@роль»); условия role:, alive>=N, последствие role:роль=кто; опора арки —
## условие конца (outcomes.json → end.if) на ролях и числе людей.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _cond(text: String) -> bool:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_world_conditions([text], "тест", errors)
	assert_eq(errors, [] as Array[String])
	return Rules.check(c)


func _drop(who: String) -> void:
	WorldState.npcs[who]["out"] = "dead"


func test_data_has_no_errors() -> void:
	assert_eq(World.data_errors, [] as Array[String])


func test_holder_comes_from_data_and_empties_when_out() -> void:
	var boss: String = Roles.base_holder("command")
	assert_ne(boss, "", "в тестовой арке у командира есть носитель")
	assert_eq(Roles.holder("command"), boss)
	assert_eq(Roles.resolve("@command"), boss)
	assert_eq(Roles.resolve("yon"), "yon", "код человека — как есть")
	_drop(boss)
	assert_eq(Roles.holder("command"), "", "выбыл — роль пуста")
	assert_eq(Perception.report_to(), "", "докладывать некому")


func test_report_and_snitch_go_to_role_holder() -> void:
	assert_eq(Perception.report_to(), Roles.holder("command"))
	var snitch: String = ""
	for who: String in ArcData.npc_codes():
		if Catches.is_snitch(who):
			snitch = who
			break
	assert_eq(Catches.snitch_target(snitch), Roles.holder("cook"))
	var other: String = Roles.base_holder("watch")
	Rules.apply(_effects(["role:cook=" + other]))
	assert_eq(Catches.snitch_target(snitch), other, "роль перешла — доносят новому")


func _effects(list: Array) -> Array[Dictionary]:
	var errors: Array[String] = []
	var e: Array[Dictionary] = Rules.compile_effects(list, "тест", errors)
	assert_eq(errors, [] as Array[String])
	return e


func test_role_conditions_and_effect_roll_back() -> void:
	var boss: String = Roles.base_holder("command")
	assert_true(_cond("role:command"))
	assert_true(_cond("role:command==" + boss))
	Rules.apply(_effects(["role:command="]))
	assert_false(_cond("role:command"), "освободили")
	assert_true(_cond("!role:command"))
	var snap: Dictionary = WorldState.snapshot()
	Rules.apply(_effects(["role:command=yon"]))
	assert_true(_cond("role:command==yon"))
	WorldState.restore(snap)
	assert_false(_cond("role:command"), "носитель — в мире, откатывается")


func test_alive_counts_people_on_their_feet() -> void:
	var n: int = ArcData.npc_codes().size()
	assert_true(_cond("alive>=%d" % n))
	_drop(ArcData.npc_codes()[0])
	assert_false(_cond("alive>=%d" % n))
	assert_true(_cond("alive==%d" % (n - 1)))


func test_bad_role_words_are_data_errors() -> void:
	var errors: Array[String] = []
	Rules.compile_conditions(["role:nobody"], "тест", errors)
	Rules.compile_effects(["role:command"], "тест", errors)
	Rules.compile_conditions(["alive:3"], "тест", errors)
	assert_eq(errors.size(), 3)


func test_squad_support_falls_and_arc_ends() -> void:
	var data: Dictionary = ArcData.load_json("outcomes.json")
	data["end"] = {"if": ["any:!role:command|alive<3"]}
	ArcData.overlay["outcomes.json"] = data
	var errors: Array[String] = []
	Outcomes.load_arc(errors)
	assert_eq(errors, [] as Array[String])
	assert_eq(Outcomes.end_reached(), "", "отряд на месте — опора стоит")
	_drop(Roles.base_holder("command"))
	assert_ne(Outcomes.end_reached(), "", "командира нет — опора рухнула, арка кончается")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_ne(WorldState.arc_outcome, "", "мир кончил арку сам")
