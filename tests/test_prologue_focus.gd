extends GutTest
## Условия фокуса зависят только от мира. При показе меняется только память о подсказке.


func before_each() -> void:
	TestKit.reset()
	var start: Dictionary = ArcData.start().duplicate(true)
	start["time"] = Clock.format_step(int(ArcData.return_points()[0]["step"]) - Clock.STEPS_PER_HOUR)
	ArcData.overlay["start.json"] = start


func after_each() -> void:
	ArcData.overlay = {}
	World.load_arc()


func _load(focus: Array) -> Array[String]:
	ArcData.overlay["prologue.json"] = {"focus": focus}
	var errors: Array[String] = []
	Prologue.load_arc(errors)
	return errors


func test_focus_rejects_unknown_references_and_head_conditions() -> void:
	for bad: Dictionary in [{"zone": "missing"}, {"object": "missing"}, {"npc": "missing"},
			{"cell": [-1, 0]}, {"cell": [0.5, 1]}, {"cell": [0, 0], "zone": "campfire"},
			{"cell": [0, 0], "light": "missing"}, {"cell": [0, 0], "button": "b:pick:missing"},
			{"cell": [0, 0], "seconds": 0}, {"cell": [0, 0], "if": ["!fact:horst_temper"]}]:
		bad["id"] = "check"
		assert_false(_load([bad]).is_empty(), str(bad))
	var same: Dictionary = {"id": "twice", "cell": [0, 0]}
	assert_false(_load([same, same]).is_empty())
	ArcData.overlay["start.json"]["time"] = Clock.format_step(Prologue.first_step)
	assert_false(_load([same]).is_empty(), "до первой точки должно быть время для обучения")


func test_brief_condition_waits_for_camera_and_uses_current_position() -> void:
	var flag: String = str(ArcData.declared_flags().keys()[0])
	var who: String = ArcData.npc_codes()[0]
	assert_eq(_load([{"id": "here", "cell": [1, 2]}, {"id": "there", "npc": who,
			"if": ["flag:" + flag], "seconds": 1.5, "button": "b:hide"}]), [])
	LoopManager.new_game(999)
	WorldState.flags.erase(flag)
	var seen_pending: Array[String] = []
	var fp: String = WorldState.fingerprint()
	var first: Dictionary = Prologue.take_focus(seen_pending)
	assert_eq(first.get("id"), "here")
	assert_eq(first.get("seconds"), 2.0)
	assert_eq(WorldState.fingerprint(), fp)
	assert_true(Head.dirty)
	WorldState.flags[flag] = true
	Prologue.collect(seen_pending)
	Prologue.collect(seen_pending)
	assert_eq(seen_pending, ["there"])
	WorldState.flags.erase(flag)
	WorldState.npcs[who]["x"] = 7
	var next: Dictionary = Prologue.take_focus(seen_pending)
	assert_eq(next.get("cell"), WorldState.person_cell(who))
	assert_eq(next.get("seconds"), 1.5)
	assert_eq(next.get("button"), "b:hide")
	WorldState.flags[flag] = true
	assert_true(Prologue.take_focus(seen_pending).is_empty())
	assert_eq(Head.prologue_seen, ["here", "there"])


func test_zone_and_object_focus_stop_after_first_death() -> void:
	assert_eq(_load([{"id": "place", "zone": "campfire"}, {"id": "thing", "object": "wine_barrel",
			"light": "wine_barrel"}, {"id": "later", "cell": [2, 3]}]), [])
	LoopManager.new_game(321)
	var zone: Rect2i = Rules.ctx()["zone_rects"]["campfire"]
	assert_eq(Prologue.take_focus().get("cell"), zone.get_center())
	assert_eq(Prologue.take_focus().get("cell"), Actions.object_cells["wine_barrel"])
	TestKit.die()
	assert_true(Prologue.take_focus().is_empty())
	assert_false(Head.prologue_seen.has("later"))
