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
