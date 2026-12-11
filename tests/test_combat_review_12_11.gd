extends GutTest
## Починки боя по ревью Fable 11 декабря 2026 (`claude/review-fable-2026-12-11-combat.md`):
## Б2 спина по телу, Б3 поворот к ближайшему направлению, Б4 двое на одной клетке, Б5 причина
## «прикрылись мной», Б6 остался один — бежит, П10 нож и бросок, П11 вне очереди, П12 второй бой.

const FIGHT: String = "test_fight_review"


func before_each() -> void:
	TestKit.reset()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _goblin(id: String, cell: Array, dir: int) -> Dictionary:
	return {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> void:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "units": units,
			"camp": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)


func test_b3_turns_to_the_nearest_of_eight() -> void:
	var o: Vector2i = Vector2i(10, 10)
	assert_eq(Rules.dir_towards(o, o + Vector2i(5, 1)), WorldState.DIRS.find(Vector2i(1, 0)), "почти по горизонтали — прямо")
	assert_eq(Rules.dir_towards(o, o + Vector2i(1, 5)), WorldState.DIRS.find(Vector2i(0, 1)), "почти по вертикали — прямо")
	assert_eq(Rules.dir_towards(o, o + Vector2i(3, 2)), WorldState.DIRS.find(Vector2i(1, 1)), "между — диагональ")


func test_b2_noah_back_is_his_body_not_his_head() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	WorldState.noah_dir = 4  # голова за курсором — назад
	assert_eq(Combat._dir(WorldState.combat, Combat.NOAH), WorldState.noah_heading, "спина — по телу")


func test_b4_no_path_onto_another_fighter() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	assert_true(Combat._path(WorldState.combat, Combat.NOAH, Vector2i(12, 18)).is_empty(), "на клетку бойца пути нет")


func test_b5_shield_death_cause_exists_in_both_arcs() -> void:
	assert_true(ArcData.has_death_cause(Combat.SHIELD_CAUSE))


func test_b6_last_one_of_a_side_flees_but_not_beside_noah() -> void:
	_fight([_goblin("g1", [14, 18], 4), _goblin("g2", [14, 20], 4)], Vector2i(9, 18), 0)
	var c: Dictionary = WorldState.combat
	c["units"]["g1"]["out"] = "dead"
	Combat._update_morale(c)
	assert_eq(int((c["morale"] as Dictionary).get("enemy", 0)), 2, "остался один гоблин — бежит")


func test_p10_no_stab_without_a_knife_no_throw_at_the_unseen() -> void:
	_fight([_goblin("g", [10, 18], 4), _goblin("b", [7, 18], 0)], Vector2i(9, 18), 0)
	assert_true(Combat.can_stab("g"))
	WorldState.items["knives"] = 0
	assert_false(Combat.can_stab("g"), "без ножа вплотную не ударить")
	WorldState.items["knives"] = 4
	assert_false(Combat.noah_sees("b"))
	assert_false(Combat.can_throw("b"), "за спиной — не во что бросать")


func test_p11_hidden_or_startled_noah_does_not_react() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	var c: Dictionary = WorldState.combat
	assert_true(Combat._can_react(c, Combat.NOAH))
	WorldState.hidden = true
	assert_false(Combat._can_react(c, Combat.NOAH), "затаился — вне очереди не бьёт")
	WorldState.hidden = false
	c["startled"] = true
	assert_false(Combat._can_react(c, Combat.NOAH), "вздрогнул — вне очереди не бьёт")


func test_p12_second_combat_waits_for_the_first() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	Combat.combats["test_second"] = Combat.combats[FIGHT].duplicate(true)
	Combat.combats["test_second"]["label"] = "Второй"
	Combat.start("test_second")
	assert_eq(str(WorldState.combat["id"]), FIGHT, "идёт первый")
	assert_eq(WorldState.combat["pending"], ["test_second"], "второй отложен")
	Combat.combats.erase("test_second")
