extends GutTest
## Конец арки условием на мир (каркас, раздел 17; #135): «кризиса арки» в системах нет; данные задают
## outcomes.json → end.if, исход считается по миру — первый по порядку, чьи if верны, иначе худший.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	TestKit.reset()


func _with_end(end_if: Array, outcome_if: Dictionary) -> void:
	var data: Dictionary = ArcData.load_json("outcomes.json")
	data["end"] = {"if": end_if}
	for id: String in outcome_if:
		(data["outcomes"][id] as Dictionary)["if"] = outcome_if[id]
	ArcData.overlay["outcomes.json"] = data
	var errors: Array[String] = []
	Outcomes.load_arc(errors)
	assert_eq(errors, [] as Array[String])


func test_no_end_condition_means_only_arc_end_effects() -> void:
	assert_eq(Outcomes.end_reached(), "")


func test_end_condition_ends_arc_with_outcome_by_world() -> void:
	var ids: Array = ArcData.outcomes().keys()
	_with_end(["flag:dogs_barked"], {str(ids[0]): ["flag:massacre"]})
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.arc_outcome, "", "условие конца ещё не выполнено")
	WorldState.flags["dogs_barked"] = true
	assert_eq(Outcomes.end_reached(), str(ids[1]), "первый исход не подошёл — следующий по порядку")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.arc_outcome, str(ids[1]), "мир кончил арку сам")


func test_no_outcome_matches_then_worst() -> void:
	var cond: Dictionary = {}
	for id: Variant in ArcData.outcomes():
		cond[str(id)] = ["flag:massacre"]
	_with_end(["flag:dogs_barked"], cond)
	WorldState.flags["dogs_barked"] = true
	assert_eq(Outcomes.end_reached(), Outcomes.worst_outcome())


func test_crisis_field_is_ignored() -> void:
	var data: Dictionary = ArcData.load_json("events.json")
	(data["events"][0] as Dictionary)["crisis"] = true
	ArcData.overlay["events.json"] = data
	var errors: Array[String] = []
	Timeline.load_arc(errors)
	assert_eq(errors, [] as Array[String], "старое поле принимается, пока серая арка не переведена")
