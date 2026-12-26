extends GutTest
## Стелс читается без текста (решение автора 21.12.2026, #436): цвет конуса по последствию
## (Perception.danger_at) и время на реакцию от «?» до поимки.

const DAY: Array[int] = [2, 12, 0]
const NIGHT: Array[int] = [2, 23, 30]
const GUARD: String = "patrol_1"


func before_each() -> void:
	TestKit.reset()
	_at(DAY)
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func _at(t: Array[int]) -> void:
	WorldState.step = Clock.time_to_step(t[0], t[1], t[2])


## Дозорный ловит везде, где запретно; у шатра капитана, лицом к Ною.
func _guard(at: Vector2i = Vector2i(26, 6), facing: Vector2i = Vector2i(26, 9)) -> Dictionary:
	var n: Dictionary = WorldState.npcs[GUARD]
	n["out"] = ""
	n["x"] = at.x
	n["y"] = at.y
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1
	n["dir"] = Rules.dir_towards(at, facing)
	return n


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path = [] as Array[Vector2i]


## Что было бы, стой Ной в клетке на самом деле: -1 не видит, иначе по _violation.
func _real_danger(cell: Vector2i) -> int:
	var keep: Vector2i = WorldState.noah_cell()
	_noah(cell)
	var out: int = -1
	if Perception.can_see(GUARD, "noah"):
		var v: Dictionary = Perception._violation(GUARD)
		out = Perception.DANGER_NONE
		if not v.is_empty():
			out = Perception.DANGER_CATCH if str(v["kind"]) == "catch" else Perception.DANGER_NOTICE
	_noah(keep)
	return out


func _check_cone(label: String) -> int:
	var origin: Vector2i = WorldState.person_cell(GUARD)
	var checked: int = 0
	var r: int = Senses.max_view()
	for y: int in range(origin.y - r, origin.y + r + 1):
		for x: int in range(origin.x - r, origin.x + r + 1):
			var cell: Vector2i = Vector2i(x, y)
			if cell == origin or not Grid.astar.region.has_point(cell) or not Grid.is_walkable(cell):
				continue
			var predicted: int = Perception.danger_at(GUARD, cell)
			var real: int = _real_danger(cell)
			if predicted != real:
				fail_test("%s: клетка %s — конус %d, на деле %d" % [label, cell, predicted, real])
				return checked
			if real >= 0:
				checked += 1
	return checked


func test_cone_colour_matches_what_really_happens_day_and_night() -> void:
	_guard()
	_noah(Vector2i(2, 2))
	assert_gt(_check_cone("день"), 0, "днём в конусе есть клетки")
	_at(NIGHT)
	_check_cone("ночь")
	WorldState.sneak = true
	Head.skills["stealth"] = 1
	_check_cone("ночь, крадётся, «Замереть»")


func test_cone_shows_catch_in_forbidden_and_nothing_behind_the_back() -> void:
	_guard()
	_noah(Vector2i(2, 2))
	assert_eq(Perception.access_at(Vector2i(26, 9)), "forbidden", "у шатра капитана запретно")
	assert_eq(Perception.danger_at(GUARD, Vector2i(26, 9)), Perception.DANGER_CATCH)
	assert_eq(Perception.danger_at(GUARD, Vector2i(26, 3)), -1, "за спиной не видит")


func test_cone_in_the_cell_of_noah_is_exactly_can_see() -> void:
	_guard()
	_noah(Vector2i(26, 9))
	assert_eq(Perception.sees_noah_at(GUARD, Vector2i(26, 9)), Perception.can_see(GUARD, "noah"))
	WorldState.hidden = true
	assert_eq(Perception.sees_noah_at(GUARD, Vector2i(26, 9)), Perception.can_see(GUARD, "noah"))


func test_there_is_time_to_react_after_glance_whatever_the_multipliers() -> void:
	var keep: Dictionary = Senses.notice.duplicate(true)
	Senses.notice["forbidden_mult"] = 20
	Senses.notice["alert_mult"] = 20
	var guard: Dictionary = _guard()
	_noah(Vector2i(26, 9))
	guard["states"]["alert"] = 1
	WorldState.path.assign([Vector2i(26, 8)])
	WorldState.gait = "run"
	var glance: int = -1
	var caught_at: int = -1
	for i: int in range(Senses.notice_full()):
		Perception._watch_noah(GUARD, WorldState.step)
		if glance < 0 and Perception.notice_mark(GUARD) == "?":
			glance = i
		if int(guard["catches"]) > 0:
			caught_at = i
			break
	Senses.notice = keep
	assert_gte(glance, 0, "сначала «?»")
	assert_gt(caught_at, 0, "потом поймал")
	assert_gte(caught_at - glance, int(keep["min_react_steps"]), "между «?» и поимкой — не меньше min_react_steps шагов")


func test_danger_map_is_danger_at_for_every_seen_cell_and_follows_the_step() -> void:
	_guard()
	_noah(Vector2i(2, 2))
	var map: Dictionary = Perception.danger_map(GUARD)
	assert_false(map.is_empty())
	for cell: Variant in map:
		assert_eq(int(map[cell]), Perception.danger_at(GUARD, cell as Vector2i))
	assert_false(map.has(Vector2i(26, 3)), "за спиной клеток нет")
	assert_eq(Perception.danger_map(GUARD), map, "тот же шаг — тот же ответ")
	WorldState.npcs[GUARD]["dir"] = Rules.dir_towards(Vector2i(26, 6), Vector2i(26, 3))
	WorldState.step += 1
	assert_true(Perception.danger_map(GUARD).has(Vector2i(26, 3)), "новый шаг — посчитано заново")


func test_same_step_turn_sleep_and_lamp_refresh_the_cone() -> void:
	_noah(Vector2i(2, 2))
	var guard: Dictionary = _guard()
	var behind := Vector2i(26, 3)
	assert_false(Perception.danger_map(GUARD).has(behind))
	guard.dir = Rules.dir_towards(Vector2i(26, 6), behind)
	assert_true(Perception.danger_map(GUARD).has(behind))
	guard.states.awake = 0
	assert_true(Perception.danger_map(GUARD).is_empty())
	_at(NIGHT)
	var post := Vector2i(34, 13)
	_guard(Vector2i(34, 8), post)
	var before: Dictionary = Perception.danger_map(GUARD)
	WorldState.objects["lantern_post"] = "out"
	var after: Dictionary = Perception.danger_map(GUARD)
	assert_true(before.has(post))
	assert_false(after.has(post))


func test_zone_masks_keep_only_geometry_and_reset_on_load() -> void:
	var cells: Array[Vector2i] = [Vector2i(26, 9), Vector2i(20, 20), Vector2i(2, 2)]
	for hour: int in [12, 23]:
		WorldState.step = Clock.time_to_step(2, hour, 0)
		var memo: Dictionary = {}
		for cell: Vector2i in cells:
			assert_eq_deep(Perception._access_by_zones(cell, memo), Perception.access_info_at(cell))
	assert_eq(Perception._zone_masks.size(), Grid.astar.region.get_area())
	TestKit.reset()
	assert_true(Perception._zone_masks.is_empty())


func test_zone_masks_fall_back_when_the_last_zone_does_not_fit() -> void:
	var original: Dictionary = Perception.zone_access_data
	Perception.zone_access_data = {}
	for i: int in 64:
		Perception.zone_access_data[str(i)] = {"inside": {Vector2i.ZERO: true}}
	Perception.zone_access_data.merge(original)
	var memo: Dictionary = {}
	var outside: Dictionary = Perception._access_by_zones(Vector2i(2, 2), memo)
	var restricted: Dictionary = Perception._access_by_zones(Vector2i(26, 9), memo)
	Perception.zone_access_data = original
	assert_ne(outside.access, restricted.access)
	assert_eq(restricted.access, "forbidden")


func test_sneaking_cone_matches_real_visibility_and_access() -> void:
	_guard()
	_noah(Vector2i(26, 9))
	WorldState.sneak = true
	Head.skills = {"stealth": 2}
	for hour: int in [12, 23]:
		WorldState.step = Clock.time_to_step(2, hour, 0)
		var fast: Dictionary = Perception.danger_map(GUARD)
		var origin: Vector2i = WorldState.person_cell(GUARD)
		var area := Grid.astar.region.intersection(Rect2i(origin, Vector2i.ONE).grow(Grid.cells(Senses.max_view())))
		for x: int in range(area.position.x, area.end.x):
			for y: int in range(area.position.y, area.end.y):
				var cell := Vector2i(x, y)
				if Grid.is_walkable(cell) and fast.get(cell, -1) != _real_danger(cell):
					fail_test("Не совпал прогноз для " + str(cell))
					return
		assert_true(fast.has(origin))


func test_standing_with_counts_down_to_the_flogging() -> void:
	var lists: Array = Catches._ladders.get(GUARD, [])
	assert_false(lists.is_empty(), "у дозорного есть лесенка")
	var st: Dictionary = Catches.standing_with(GUARD)
	assert_eq(int(st["catches"]), 0)
	var left: int = int(st["left"])
	var guard: int = 0
	while str(Catches.standing_with(GUARD)["next"]) == "rung" and guard < 20:
		WorldState.npcs[GUARD]["catches"] = int(WorldState.npcs[GUARD]["catches"]) + 1
		guard += 1
		assert_eq(int(Catches.standing_with(GUARD)["left"]), maxi(0, left - guard), "каждая поимка — на шаг ближе")
	assert_eq(str(Catches.standing_with(GUARD)["next"]), "flog")
	assert_eq(int(Catches.standing_with(GUARD)["left"]), 0)
	WorldState.flags[Catches._outcast_flag] = true
	assert_eq(str(Catches.standing_with(GUARD)["next"]), "end", "изгоя следующая поимка — в петлю")


func test_debts_show_time_left_and_overdue() -> void:
	assert_true(Catches.debts().is_empty())
	var n: Dictionary = WorldState.npcs[GUARD]
	(n["states"] as Dictionary)["debt"] = 1
	n["debt_until"] = WorldState.step + 100
	assert_eq(Catches.debts(), [{"who": GUARD, "until": WorldState.step + 100, "left": 100}] as Array[Dictionary])
	n["debt_until"] = -1
	assert_eq(int(Catches.debts()[0]["left"]), 0)
	assert_eq(int(Catches.debts()[0]["until"]), -1, "срок вышел — идёт взыскивать")


## Там, где Ною быть можно, на его шаги никто не отзывается (решение автора 21.12.2026).
func _walk_one_cell(from: Vector2i, to: Vector2i, gait: String) -> void:
	_noah(from)
	WorldState.gait = gait
	WorldState.sneak = false
	WorldState.path.assign([to])
	WorldState.move_started_step = WorldState.step
	Perception.clear_step()
	Perception.on_step(WorldState.step)


func test_steps_where_noah_may_be_are_nobodys_business() -> void:
	var g: Dictionary = _guard(Vector2i(20, 12), Vector2i(20, 8))
	var spot: Vector2i = Vector2i(21, 14)
	assert_eq(Perception.access_at(spot), "allowed", "двор лагеря — можно")
	var dir_before: int = int(g["dir"])
	_walk_one_cell(spot, spot + Vector2i(1, 0), "run")
	assert_eq(int(g["dir"]), dir_before, "бег там, где можно, — не обернулся")
	assert_eq(int(WorldState.npc_state(GUARD, "alert")), 0)
	_noah(Vector2i(26, 9))
	assert_eq(Perception.access_at(Vector2i(26, 9)), "forbidden")
	_guard(Vector2i(26, 12), Vector2i(26, 15))
	_walk_one_cell(Vector2i(26, 9), Vector2i(27, 9), "walk")
	assert_eq(int(WorldState.npc_state(GUARD, "alert")), 1, "в запретном месте шаги слышат")
