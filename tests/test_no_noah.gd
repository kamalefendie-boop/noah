extends GutTest
## Проверка «мир без Ноя» (#303): переключатель и прогон на заглушках.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	RunState.no_noah = false
	RunState.building = false
	TestKit.reset()


func test_switch_hides_noah_and_keeps_him_alive() -> void:
	var code: String = ArcData.npc_codes()[0]
	RunState.no_noah = true
	RunState.no_noah_deaths.clear()
	assert_false(Perception.can_see(code, "noah"), "Ноя никто не видит")
	assert_false(Perception.present("noah"), "Ноя нет на месте")
	assert_eq(Drama.notice(), 0, "заметность — ноль")
	DeathMark.mark(str(ArcData.death_causes().keys()[0]))
	assert_false(DeathMark.pending(), "убить нельзя")
	assert_eq(RunState.no_noah_deaths.size(), 1, "смерть посчитана")
	RunState.no_noah = false
	assert_true(Perception.present("noah"), "без переключателя Ной на месте")


func test_run_reports_numbers_and_restores_flags() -> void:
	var r: Dictionary = NoNoahRun.run("", 1)
	assert_eq(r["errors"], [] as Array[String])
	assert_false(bool(r["stuck"]), "время не встало")
	assert_true(str(r["outcome"]) != "" or int(r["days"]) == 1, "дошла до конца или прошёл день")
	assert_gt(int(r["named"]), 0)
	assert_eq(int(r["alive"]) + int(r["dead"]) + int(r["out"]), int(r["named"]))
	assert_false(RunState.no_noah, "переключатель снят")
	assert_false(RunState.building)
	assert_string_contains(NoNoahRun.line("зерно", r), "именных")


func test_conditions_about_noah_place_are_false() -> void:
	# #308: без Ноя в мире «Ной в зоне» и «кто-то рядом с Ноем» ложны, иначе смерть от места
	# убивает отсутствующего Ноя на клетке начала.
	var zone: String = str((Rules.ctx()["zone_rects"] as Dictionary).keys()[0])
	var code: String = ArcData.npc_codes()[0]
	var at: Dictionary = {"k": "at", "who": "noah", "zone": zone}
	var near: Dictionary = {"k": "near", "a": code, "b": "noah"}
	RunState.no_noah = true
	assert_false(Rules.check_one(at), "Ноя нет ни в одной зоне")
	assert_false(Rules.check_one(near), "рядом с Ноем никого")
	assert_true(Rules.check_one(at.merged({"neg": true})), "«Ноя нет в зоне» — правда")
