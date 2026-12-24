extends GutTest
## За одну кражу Ноя не наказывают дважды (решение автора 24.12.2026, #612; Thefts): каждая кража помнится
## отдельно — что взял и кто знает. Наказали — о ней больше не доносят, новая кража — новый донос.

const FIRST: String = "yon"
const SECOND: String = "agnes"


func before_each() -> void:
	TestKit.reset()
	var i: int = 0
	for who: String in ArcData.npc_codes():
		WorldState.npcs[who]["x"] = i * 4
		WorldState.npcs[who]["y"] = 0
		i += 1
	for who: String in [FIRST, SECOND]:
		Relations.shift(who, "noah", "trust", -5)


func _boss() -> String:
	return Witnesses.report_to()


func _steal(item: String, saw: Array) -> void:
	Relations.act("theft", "", saw, item)


func _minute() -> void:
	Relations.influence_minute(WorldState.step)
	if Hunts.active():
		Hunts.settle(Hunts.hunter())  # послали и сразу догнали (погоня — test_hunts)


## Кто идёт доносить — уже у того, кому доносят.
func _arrive(who: String) -> void:
	var at: Vector2i = WorldState.person_cell(_boss())
	WorldState.npcs[who]["x"] = at.x + 1
	WorldState.npcs[who]["y"] = at.y


func _report(who: String) -> String:
	return str(FacesState.of().reports.get(who, ""))


func _catches() -> int:
	return int(WorldState.npcs[_boss()]["catches"])


func test_the_second_one_does_not_report_the_punished_theft() -> void:
	_steal("coins", [FIRST, SECOND])
	_minute()
	assert_eq([_report(FIRST), _report(SECOND)], ["theft", "theft"], "оба пошли доносить")
	_arrive(FIRST)
	_minute()
	assert_eq(_report(FIRST), "done")
	assert_eq(_catches(), 1, "наказали")
	_arrive(SECOND)
	_minute()
	assert_eq(_report(SECOND), "", "за это уже наказали — остановился")
	assert_eq(_catches(), 1, "второй раз не наказывают")
	assert_true(Relations.knows(SECOND, "theft"), "но что Ной крал, помнит")


func test_a_new_theft_is_reported() -> void:
	_steal("coins", [FIRST, SECOND])
	_minute()
	_arrive(FIRST)
	_minute()
	_minute()
	assert_eq(_report(SECOND), "")
	_steal("wine_jug", [SECOND])
	_minute()
	assert_eq(_report(SECOND), "theft", "новая кража")
	_arrive(SECOND)
	_minute()
	assert_eq(_catches(), 2)


## Изгоя за новую кражу вешают, как прежде, а за старую — нет.
func test_an_outcast_hangs_only_for_a_new_theft() -> void:
	_steal("coins", [FIRST, SECOND])
	_minute()
	_arrive(FIRST)
	_minute()
	WorldState.flags["outcast"] = true
	_arrive(SECOND)
	_minute()
	_minute()
	assert_eq(_catches(), 1)
	assert_eq(_report(SECOND), "")
	_steal("wine_jug", [SECOND])
	_minute()
	assert_eq(_report(SECOND), "done", "рядом — донёс сразу")
	assert_eq(_catches(), 2, "поимка изгоя — петля (after_outcast)")


func test_a_theft_the_informer_did_not_know_stays_unpunished() -> void:
	_steal("coins", [FIRST])
	_steal("wine_jug", [SECOND])
	_minute()
	_arrive(FIRST)
	_minute()
	assert_false(Thefts.knows(FIRST))
	assert_true(Thefts.knows(SECOND), "о другой краже никто не доносил")
	_arrive(SECOND)
	_minute()
	assert_eq(_catches(), 2)


## Нашли при поимке саму вещь — за эту кражу ответил; за вещь, которой не нашли, — нет.
func test_found_on_him_is_punished() -> void:
	var stolen: String = ""
	for it: String in ArcData.items():
		if str((ArcData.items()[it] as Dictionary).get("search", "")) == "theft":
			stolen = it
			break
	assert_ne(stolen, "")
	_steal(stolen, [FIRST])
	_steal("что-то другое", [SECOND])
	WorldState.give_item(stolen)
	Catches.punish(_boss())
	assert_false(Thefts.knows(FIRST), "нашли и наказали")
	assert_true(Thefts.knows(SECOND))


## Поймали за другое и краденого не нашли — о краже ещё могут донести.
func test_another_catch_does_not_pay_for_the_theft() -> void:
	_steal("coins", [FIRST])
	Catches.punish(_boss())
	assert_true(Thefts.knows(FIRST))
	_minute()
	assert_eq(_report(FIRST), "theft")


## Молва: о прежней краже слушатель знает, а новая для него — новость.
func test_rumor_carries_a_new_theft_to_those_who_know_the_old_one() -> void:
	_steal("coins", [FIRST, SECOND])
	Thefts.punished_by_word_of(FIRST)
	assert_true(Relations._news(FIRST, SECOND).is_empty(), "рассказывать нечего")
	_steal("wine_jug", [FIRST])
	assert_eq(Relations._news(FIRST, SECOND), ["theft"] as Array[String])
	var trust: int = Relations.value(SECOND, "noah", "trust")
	Relations._tell(FIRST, SECOND)
	assert_true(Thefts.knows(SECOND))
	assert_eq(Relations.value(SECOND, "noah", "trust"), trust, "слух о том же поступке второй раз не роняет")
	assert_true(Relations._news(FIRST, SECOND).is_empty())


## Рассказал о наказанной краже тому, кто не слышал: знает, что Ной крал, но доносить не о чем.
func test_an_old_story_is_not_a_reason_to_report() -> void:
	_steal("coins", [FIRST])
	Thefts.punished_by_word_of(FIRST)
	Relations._tell(FIRST, SECOND)
	assert_true(Relations.knows(SECOND, "theft"))
	_minute()
	assert_eq(_report(SECOND), "")


func test_nobody_saw_nobody_reports() -> void:
	_steal("coins", [])
	assert_eq(FacesState.of().thefts.size(), 0)


## Кража действием: запись с вещью, которую Ной взял.
func test_the_action_names_the_item() -> void:
	for id: Variant in Actions.actions:
		var a: Dictionary = Actions.actions[id]
		if str(a["verb"]) == "steal":
			assert_true(ArcData.items().has(Actions._got(a["effects"])), str(id))


func test_forgotten_theft_is_not_reported() -> void:
	_steal("coins", [FIRST])
	Forgetting._forget("theft")
	assert_false(Thefts.knows(FIRST))
	_minute()
	assert_eq(_report(FIRST), "")
