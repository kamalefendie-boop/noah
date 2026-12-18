extends GutTest
## Мир помнит неделю, поступки Ноя — всю жизнь (аудит 17.12, Н1; решение автора 17.12; #258).


func before_each() -> void:
	TestKit.reset()


func _entry(step: int, type: String, parts: Dictionary) -> Dictionary:
	return {"step": step, "type": type, "participants": parts, "response": "", "speaker": ""}


func test_old_changes_are_forgotten_but_noahs_deeds_stay() -> void:
	var week: int = ArcData.return_setting("keep_wake_days") * Clock.STEPS_PER_DAY
	var now: int = WorldState.step + week + Clock.STEPS_PER_DAY
	var old: int = now - week - 1
	var log_in: Array[Dictionary] = [
		_entry(old, "item_lost", {"cell": "1,1", "item": "x"}),
		_entry(old, "noah_acted", {"who": "yon", "act": "theft"}),
		_entry(old, "relation_changed", {"who": "yon", "other": "noah", "relation": "debt"}),
		_entry(old, "relation_changed", {"who": "yon", "other": "noah", "relation": "trust"}),
		_entry(now - 10, "item_lost", {"cell": "2,2", "item": "y"}),
	]
	ResponsesState.of().changes = log_in
	WorldState.step = now
	Responses.forget_old()
	var kept: Array[String] = []
	for ch: Dictionary in ResponsesState.of().changes:
		kept.append("%s/%s" % [ch["type"], (ch["participants"] as Dictionary).get("relation", "")])
	assert_eq(kept, ["noah_acted/", "relation_changed/debt", "item_lost/"] as Array[String])
	assert_true(Rescues.acted_on("yon"), "поступок Ноя старше недели — по-прежнему связь")


func test_within_a_week_nothing_is_forgotten() -> void:
	var entries: Array[Dictionary] = [_entry(WorldState.step, "item_lost", {"cell": "1,1", "item": "x"})]
	ResponsesState.of().changes = entries
	WorldState.step += Clock.STEPS_PER_DAY
	Responses.forget_old()
	assert_eq(ResponsesState.of().changes.size(), 1)
