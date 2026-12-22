extends GutTest
## Приметы колдовства и подозрения лагеря (раздел 8, «Невозможное знание»; раздел 9):
## три ступени witchcraft перед костром с видимыми приметами; приметы общего подозрения.
## Механика общая (@noah в распорядке, every/for, toward_noah), сами приметы — данные.


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 13, 0)  # день, люди на ногах
	for code: String in ArcData.npc_codes():
		(WorldState.npcs[code]["states"] as Dictionary)["awake"] = 1


func _put(code: String, cell: Vector2i, dir: int = 2) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.path.clear()


func test_first_step_whispers_behind_his_back() -> void:
	WorldState.witchcraft = 1
	_noah(Vector2i(42, 42))
	_put("laska", Vector2i(44, 42))
	World.step()
	assert_true(WorldState.fired_once.has("witch_whispers"))


func test_second_step_people_cross_themselves_and_step_away() -> void:
	WorldState.witchcraft = 2
	_noah(Vector2i(42, 42))
	_put("laska", Vector2i(44, 42))
	WorldState.step = (WorldState.step / Clock.STEPS_PER_MINUTE + 1) * Clock.STEPS_PER_MINUTE - 1
	World.step()
	World.step()
	var goto: Array = WorldState.npcs["laska"]["goto"]
	assert_false(goto.is_empty(), "отходит от Ноя")
	assert_gt(Rules.dist(Vector2i(int(goto[0]), int(goto[1])), WorldState.noah_cell()), 2)
	assert_eq(str(WorldState.npcs["laska"]["sign"]), "крестится")


func test_second_step_hilda_follows_noah_and_watches() -> void:
	WorldState.witchcraft = 2
	_noah(Vector2i(42, 42))
	TestKit.steps(40 * Clock.STEPS_PER_MINUTE)
	var h: Vector2i = WorldState.person_cell("hilda")
	assert_lte(Rules.dist(h, WorldState.noah_cell()), 4, "Хильда держится рядом")
	assert_eq(str(WorldState.npcs["hilda"]["activity"]), "watch_noah")
	assert_true(Perception.can_see("hilda", "noah"), "и смотрит на него")


func test_second_step_yon_does_not_let_him_eat() -> void:
	WorldState.witchcraft = 2
	Timeline.fire("supper_portion")
	assert_false(WorldState.has_item("supper_bowl"))
	WorldState.witchcraft = 1
	Timeline.fire("supper_portion")
	assert_true(WorldState.has_item("supper_bowl"))


func test_third_step_denounced_and_summoned_last_warning() -> void:
	WorldState.witchcraft = 3
	_noah(Vector2i(42, 42))
	World.step()
	assert_true(bool(WorldState.flags.get("witch_summoned", false)), "донос Хорсту")
	TestKit.steps(40 * Clock.STEPS_PER_MINUTE)
	assert_true(bool(WorldState.flags.get("witch_warned", false)), "Йон пришёл за Ноем и передал")
	assert_eq(Head.deaths.size(), 0, "это ещё предупреждение")


func test_fourth_is_the_pyre() -> void:
	WorldState.witchcraft = 4
	World.step()
	assert_eq(str(Head.deaths[-1]["cause"]), "burned")


func test_camp_suspicion_guards_glance_at_noah() -> void:
	WorldState.set_counter("camp_suspicion", 2)
	_noah(Vector2i(42, 42))
	_put("sivy", Vector2i(50, 42), 0)  # отвернулся
	var none: Array[Dictionary] = []
	Schedules.entries["sivy"] = none
	WorldState.step = (WorldState.step / (5 * Clock.STEPS_PER_MINUTE) + 1) * 5 * Clock.STEPS_PER_MINUTE - 1
	World.step()
	World.step()
	assert_eq(int(WorldState.npcs["sivy"]["dir"]), Rules.dir_towards(Vector2i(50, 42), Vector2i(42, 42)), "косится на Ноя")


func test_camp_suspicion_yon_checks_where_noah_is_now_and_then() -> void:
	WorldState.set_counter("camp_suspicion", 3)
	var list: Array = Schedules.entries["yon"]
	var idx: int = -1
	for i: int in range(list.size()):
		if str((list[i] as Dictionary)["do"]) == "check_noah":
			idx = i
	assert_ne(idx, -1)
	var e: Dictionary = list[idx]
	var cycle_start: int = int(e["from"]) + 10 * int(e["every"])
	assert_eq(Schedules.active_entry("yon", cycle_start + Clock.STEPS_PER_MINUTE), idx, "первые минуты часа — ищет Ноя")
	assert_ne(Schedules.active_entry("yon", cycle_start + 30 * Clock.STEPS_PER_MINUTE), idx, "потом — своими делами")
