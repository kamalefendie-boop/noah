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
