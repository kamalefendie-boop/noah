extends GutTest
## Сторож каркаса (#139): старые привязки к сюжету — ошибки загрузки на заглушках.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func test_stub_arc_is_clean() -> void:
	assert_eq(Guard.check(), [] as Array[String])
	assert_eq(World.legacy, [] as Array[String])


func _errors_with(file: String, data: Variant) -> String:
	ArcData.overlay[file] = data
	return ", ".join(World.read_arc())


func test_old_fields_are_errors() -> void:
	var facts: Array = (ArcData.load_json("facts.json") as Dictionary)["facts"]
	(facts[0] as Dictionary)["important"] = true
	assert_string_contains(_errors_with("facts.json", {"facts": facts}), "important устарел")
	TestKit.reset()
	var skills: Dictionary = ArcData.load_json("skills.json")
	var first: String = str((skills["skills"] as Dictionary).keys()[0])
	(skills["skills"][first] as Dictionary)["offered_on"] = ["death:hanged"]
	(skills["skills"][first] as Dictionary)["requires"] = ["fact:horst_temper"]
	var e: String = _errors_with("skills.json", skills)
	assert_string_contains(e, "по способу смерти")
	assert_string_contains(e, "учитель")
	TestKit.reset()
	var events: Dictionary = ArcData.load_json("events.json")
	(events["events"][0] as Dictionary)["crisis"] = true
	assert_string_contains(_errors_with("events.json", events), "crisis устарел")


## Остаток #139 (#181): killer, смерть по часам, код человека вместо роли.
func test_killer_is_an_error() -> void:
	var deaths: Dictionary = ArcData.load_json("deaths.json")
	(deaths["causes"]["beaten_sivy"] as Dictionary)["killer"] = "sivy"
	assert_string_contains(_errors_with("deaths.json", deaths), "beaten_sivy — killer устарел")


func test_die_by_the_clock_is_an_error() -> void:
	var events: Dictionary = ArcData.load_json("events.json")
	var timed: Dictionary = _event(events, "outriders")
	timed["then"] = ["die:outrider_arrow"]
	assert_string_contains(_errors_with("events.json", events), "outriders — die: по часам")
	TestKit.reset()
	events = ArcData.load_json("events.json")
	var crisis: Dictionary = _event(events, "crisis")
	crisis["else"] = ["set:massacre", "die:massacre"]
	assert_string_contains(_errors_with("events.json", events), "crisis — die: по часам", "и в ветке else")
	TestKit.reset()
	events = ArcData.load_json("events.json")
	var shot: Dictionary = _event(events, "outrider_shot")
	shot["when"] = ["time:d3 01:15-d3 01:16", "at:noah,ford"]
	assert_string_contains(_errors_with("events.json", events), "outrider_shot — die: по часам", "time: в when — тоже часы")


func test_reactive_death_is_not_by_the_clock() -> void:
	for e: Variant in ArcData.events():
		var ed: Dictionary = e
		if str(ed.get("id", "")) in ["massacre_finds_noah", "outrider_shot", "ravine_death"]:
			assert_false(Guard._by_clock(ed), str(ed["id"]))
			assert_true(Guard._kills(ed), str(ed["id"]))


func test_person_with_a_role_is_an_error() -> void:
	var murder: Dictionary = ArcData.load_json("murder.json")
	murder["report_to"] = "horst"
	assert_string_contains(_errors_with("murder.json", murder), "report_to «horst» — у человека есть роль, ссылайся на неё: «@command»")
	TestKit.reset()
	var npcs: Dictionary = ArcData.load_json("npcs.json")
	(npcs["lia"]["snitch"] as Dictionary)["to"] = "yon"
	assert_string_contains(_errors_with("npcs.json", npcs), "lia — snitch.to «yon»: у человека есть роль, ссылайся на неё: «@cook»")
	TestKit.reset()
	npcs = ArcData.load_json("npcs.json")
	(npcs["lia"]["snitch"] as Dictionary)["to"] = "sivy"
	ArcData.overlay["npcs.json"] = npcs
	assert_false(", ".join(Guard.check()).contains("snitch.to"), "без роли — код человека можно")


func _event(events: Dictionary, id: String) -> Dictionary:
	for e: Variant in events["events"]:
		if str((e as Dictionary).get("id", "")) == id:
			return e
	fail_test("нет события %s" % id)
	return {}


## #138: прежнее имя стороны своих — ошибка у заглушек; бой со старым именем всё равно читается.
func test_old_side_name_is_an_error_but_still_reads() -> void:
	var lesson: Dictionary = (ArcData.load_json("combats/lesson.json") as Dictionary).duplicate(true)
	for u: Variant in lesson["units"]:
		if str((u as Dictionary).get("side", "")) == Combat.OURS:
			(u as Dictionary)["side"] = Combat.LEGACY_OURS
	lesson["attacker"] = Combat.LEGACY_OURS
	assert_string_contains(_errors_with("combats/lesson.json", lesson), "combats/lesson.json — сторона «camp» устарела")
	assert_eq(str(Combat.combats["lesson"]["attacker"]), Combat.OURS)
	var sides: Array = []
	for u: Variant in Combat.combats["lesson"]["units"]:
		sides.append(str((u as Dictionary).get("side", "enemy")))
	assert_true(sides.has(Combat.OURS), "side «camp» читается как свои")
	assert_false(sides.has(Combat.LEGACY_OURS))


func test_old_side_in_a_save_reads_as_ours() -> void:
	assert_eq(CombatSchema.side("camp"), Combat.OURS)
	assert_eq(CombatSchema.side("enemy"), "enemy")



## Аудит В9: без combat_fallback и у бойца без своей причины — в списке сторожа; у заглушек — нет.
func test_combat_fallback_and_fighter_cause() -> void:
	assert_eq(Combat.fallback_cause(), "unseen_blow", "у заглушек — настоящая причина")
	var deaths: Dictionary = ArcData.load_json("deaths.json")
	deaths.erase("combat_fallback")
	var npcs: Dictionary = ArcData.load_json("npcs.json")
	(npcs["horst"] as Dictionary).erase("cause")
	ArcData.overlay["deaths.json"] = deaths
	ArcData.overlay["npcs.json"] = npcs
	var e: String = ", ".join(Guard.check())
	assert_string_contains(e, "combat_fallback")
	assert_string_contains(e, "horst — боец без cause")
	assert_eq(Combat.fallback_cause(), Combat.FALLBACK_CAUSE)
