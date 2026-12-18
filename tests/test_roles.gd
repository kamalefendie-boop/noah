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


# --- Смута и порядок (шаги 2–3) ------------------------------------------------

func test_holder_out_starts_unrest_then_most_trusted_candidate_takes_role() -> void:
	var boss: String = Roles.base_holder("command")
	_drop(boss)
	Roles.on_minute(WorldState.step)
	assert_true(Roles.in_unrest("command"), "носитель выбыл — смута")
	assert_true(_cond("unrest:command"))
	assert_true(_cond("unrest:any"))
	assert_eq(Roles.holder("command"), "")
	var cands: Array[String] = []
	for who: String in ArcData.npc_codes():
		if who != boss and Roles._fits(who, ["punishes", "armed"]):
			cands.append(who)
	assert_gt(cands.size(), 0, "в тестовой арке есть кандидат")
	Roles.on_minute(int(FacesState.of().unrest["command"]))
	assert_false(Roles.in_unrest("command"), "срок вышел")
	assert_eq(Roles.holder("command"), cands[0], "кандидат с чертой")


func test_trust_of_the_squad_decides_who_takes_role() -> void:
	var ov: Dictionary = ArcData.load_json("npcs.json")
	(ov["yon"]["character"] as Dictionary)["armed"] = {}
	ArcData.overlay["npcs.json"] = ov
	var boss: String = Roles.base_holder("command")
	_drop(boss)
	Roles.on_minute(WorldState.step)
	for who: String in ArcData.npc_codes():
		if who != "yon":
			Relations.shift(who, "yon", "trust", 3)
	Roles.on_minute(int(FacesState.of().unrest["command"]))
	assert_eq(Roles.holder("command"), "yon", "Ною удалось склонить отряд — роль у того, кому доверяют")


func test_no_candidates_leaves_role_empty_for_good() -> void:
	var hilda: String = Roles.base_holder("healer")
	_drop(hilda)
	Roles.on_minute(WorldState.step)
	Roles.on_minute(int(FacesState.of().unrest["healer"]))
	assert_eq(Roles.assigned("healer"), "", "некому — роль пуста")
	Roles.on_minute(WorldState.step + Clock.STEPS_PER_MINUTE)
	assert_false(Roles.in_unrest("healer"), "смута второй раз не начинается")


func test_unrest_rolls_back_with_world() -> void:
	var snap: Dictionary = WorldState.snapshot()
	_drop(Roles.base_holder("command"))
	Roles.on_minute(WorldState.step)
	assert_true(Roles.in_unrest("command"))
	WorldState.restore(snap)
	assert_false(Roles.in_unrest("command"))


func test_order_follows_traits_of_the_boss() -> void:
	var ov: Dictionary = ArcData.load_json("npcs.json")
	var boss: String = Roles.base_holder("command")
	ov[boss]["character"] = {"drinks": {}, "punishes": {}}
	ArcData.overlay["npcs.json"] = ov
	assert_true(_cond("order:drinking"), "главный пьёт — в лагере пьют")
	assert_true(_cond("order:strict"))
	assert_false(_cond("order:short_rations"))
	Rules.apply(_effects(["role:command=yon"]))
	assert_false(_cond("order:drinking"), "сменился главный — сменился порядок")
	assert_true(_cond("order:no_idling"), "Йон не терпит бездельников")
	_drop("yon")
	Roles.on_minute(WorldState.step)
	assert_false(_cond("order:no_idling"), "смута — порядка нет")


func test_bad_order_and_unrest_words_are_data_errors() -> void:
	var errors: Array[String] = []
	Rules.compile_conditions(["order:nothing"], "тест", errors)
	Rules.compile_conditions(["unrest:nobody"], "тест", errors)
	assert_eq(errors.size(), 2)
