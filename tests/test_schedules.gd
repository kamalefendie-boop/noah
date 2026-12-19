extends GutTest
## Распорядки людей: люди идут туда, куда велит распорядок, с той же скоростью, что Ной;
## записи с условием сильнее обычных, priority — ещё сильнее.

var code: String
var zone_a: String
var zone_b: String


func before_each() -> void:
	TestKit.reset()
	code = ArcData.npc_codes()[0]
	var zones: Array = Schedules.spots.keys()
	zone_a = str(zones[0])
	zone_b = str(zones[1])


func _entry(zone: String, from_step: int, to_step: int, cond: Array = [], prio: int = 0, act: String = "idle") -> Dictionary:
	var errors: Array[String] = []
	var c: Array[Dictionary] = Rules.compile_conditions(cond, "тест", errors)
	assert_eq(errors, [] as Array[String])
	return {"from": from_step, "to": to_step, "zone": zone, "do": act, "if": c,
			"has_if": not c.is_empty(), "prio": prio, "gait": "walk", "spot": 0}


func _set_entries(list: Array) -> void:
	var typed: Array[Dictionary] = []
	for e: Variant in list:
		typed.append(e)
	Schedules.entries[code] = typed


func test_people_reach_their_places() -> void:
	# Полчаса после начала арки: каждый, у кого есть запись, дошёл до своей точки.
	var s0: int = WorldState.step
	var expected: Dictionary = {}
	for c: String in Schedules.codes:
		var idx: int = Schedules.active_entry(c, s0)
		if idx >= 0:
			expected[c] = Schedules.target_cell(c, Schedules.entries[c][idx])
	assert_gt(expected.size(), 0)
	TestKit.steps(30 * Clock.STEPS_PER_MINUTE)
	# Одна клетка — один человек (#400): чьё место делят двое (или там Ной), тот встаёт рядом.
	var shared: Dictionary = {WorldState.noah_cell(): 1}
	for c: Variant in expected:
		shared[expected[c]] = int(shared.get(expected[c], 0)) + 1
	for c: Variant in expected:
		var at: Vector2i = WorldState.person_cell(str(c))
		if int(shared[expected[c]]) > 1:
			assert_lte(Rules.dist(at, expected[c]), 2, "%s встал рядом со своим местом" % c)
		else:
			assert_eq(at, expected[c], "%s дошёл" % c)
		assert_ne(WorldState.npcs[c]["activity"], "walk")


func test_conditional_entry_beats_plain_and_priority_beats_both() -> void:
	var flag: String = str(ArcData.declared_flags().keys()[0])
	var s0: int = WorldState.step
	_set_entries([
		_entry(zone_a, s0, s0 + 100000),
		_entry(zone_b, s0, s0 + 100000, ["flag:" + flag]),
	])
	assert_eq(Schedules.active_entry(code, s0), 0, "без флага — обычная запись")
	WorldState.flags[flag] = true
	assert_eq(Schedules.active_entry(code, s0), 1, "с флагом — запись с условием")
	var list: Array[Dictionary] = Schedules.entries[code]
	list.append(_entry(zone_a, s0, s0 + 100000, [], 10))
	assert_eq(Schedules.active_entry(code, s0), 2, "priority сильнее условия")


func test_switching_entry_reroutes_person() -> void:
	var flag: String = str(ArcData.declared_flags().keys()[0])
	var s0: int = WorldState.step
	_set_entries([
		_entry(zone_a, s0, s0 + 100000),
		_entry(zone_b, s0, s0 + 100000, ["flag:" + flag]),
	])
	TestKit.steps(60 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.person_cell(code), Schedules.spots[zone_a][0])
	WorldState.flags[flag] = true
	TestKit.steps(60 * Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.person_cell(code), Schedules.spots[zone_b][0])


func test_people_walk_at_noah_speed() -> void:
	var s0: int = WorldState.step
	_set_entries([_entry(zone_b, s0, s0 + 100000)])
	TestKit.steps(1)
	var npc: Dictionary = WorldState.npcs[code]
	if (npc["path"] as Array).is_empty():
		pass_test("уже на месте")
		return
	assert_eq(int(npc["next_cell_step"]) - int(npc["move_started_step"]), int(Grid.STEPS_PER_CELL["walk"]))
	var cell: Vector2i = WorldState.person_cell(code)
	TestKit.steps(int(Grid.STEPS_PER_CELL["walk"]) - 1)
	assert_eq(WorldState.person_cell(code), cell, "ещё в пути")
	TestKit.steps(1)
	assert_ne(WorldState.person_cell(code), cell, "через 4 шага — на следующей клетке")


func test_sleep_and_wake() -> void:
	var s0: int = WorldState.step
	var here: Vector2i = WorldState.person_cell(code)
	# Зона, в которой человек уже стоит: точка — его клетка.
	var only_here: Array[Vector2i] = [here]
	Schedules.spots["t_here"] = only_here
	_set_entries([_entry("t_here", s0, s0 + 16, [], 0, "sleep"), _entry("t_here", s0 + 16, s0 + 100, [], 0, "idle")])
	TestKit.steps(1)
	assert_eq(WorldState.npcs[code]["activity"], "sleep")
	assert_eq(WorldState.npc_state(code, "awake"), 0)
	TestKit.steps(16)
	assert_eq(WorldState.npc_state(code, "awake"), 1, "проснулся, когда запись сна кончилась")


func test_no_entry_means_idle() -> void:
	_set_entries([])
	TestKit.steps(2)
	assert_eq(WorldState.npcs[code]["activity"], "idle")
	assert_eq(int(WorldState.npcs[code]["entry"]), -1)
