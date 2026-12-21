extends GutTest
## Пять действий (решение автора 21.12.2026, #440): рычаг Ноя — один из пяти, у него подсказка
## с результатом и сроком, кто видел — знает, что это Ной.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)


func test_every_lever_is_one_of_five_and_has_a_hint() -> void:
	var count: int = 0
	for id: String in Actions.actions:
		var lever: String = Actions.lever_of(id)
		if lever == "":
			continue
		count += 1
		assert_true(Actions.LEVERS.has(lever), id)
		assert_ne(Actions.hint(id), Actions.NO_HINT, "%s: у рычага есть подсказка" % id)
	assert_gt(count, 0, "в заглушках есть рычаги")


func test_unknown_lever_or_lever_without_hint_is_a_data_error() -> void:
	var data: Dictionary = {"actions": [
		{"id": "x_bad", "label": "x", "target": "self", "lever": "bribe", "hint": [{"if": [], "text": "x"}]},
		{"id": "x_mute", "label": "x", "target": "self", "lever": "spoil"}]}
	ArcData.overlay["actions.json"] = data
	ArcData.clear_cache()
	var errors: Array[String] = []
	Actions.load_arc(errors)
	ArcData.overlay.erase("actions.json")
	ArcData.clear_cache()
	World.load_arc()
	assert_true(str(errors).contains("lever бывает"), "неизвестный рычаг")
	assert_true(str(errors).contains("нужна подсказка"), "рычаг без подсказки")


func test_who_saw_a_lever_knows_it_was_noah() -> void:
	var id: String = "knock_pots"
	assert_eq(Actions.lever_of(id), "distract")
	var pots: Vector2i = Actions.object_cells["pots"]
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(pots + d):
			WorldState.noah_x = pots.x + d.x
			WorldState.noah_y = pots.y + d.y
			break
	var watcher: String = ""
	for c: String in ArcData.npc_codes():
		if watcher == "" and c != "noah":
			watcher = c
		else:
			WorldState.npcs[c]["out"] = "gone"
	var n: Dictionary = WorldState.npcs[watcher]
	n["out"] = ""
	n["x"] = WorldState.noah_x + 2
	n["y"] = WorldState.noah_y
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1
	n["dir"] = Rules.dir_towards(Vector2i(int(n["x"]), int(n["y"])), WorldState.noah_cell())
	assert_true(Perception.can_see(watcher, "noah"))
	Actions._finish(id)
	assert_true(Relations.knows(watcher, "deed"), "видел — знает, что это Ной")


func test_levers_on_a_target_for_the_far_icon() -> void:
	assert_eq(Actions.levers_on("object:pots"), ["distract"] as Array[String])
	assert_eq(Actions.levers_on("object:lantern_post"), ["spoil"] as Array[String])
	assert_true(Actions.levers_on("object:nothing_here").is_empty())
