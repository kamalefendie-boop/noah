extends GutTest
## Память боя по бойцам, значки, правило трёх раз, «увидел — знаю», воры, стрелка
## (раздел 15; решено 10 декабря 2026).

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.no_quiet = false
	Grid._bushes.erase(Vector2i(12,18))
	Grid._bushes.erase(Vector2i(8,18))
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	Settings.slow_needle = false


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _merc(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "side": "ours", "kind": "human", "cell": cell, "dir": dir,
			"armor": "light", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.combat = {}
	WorldState.noah_wounds = 0
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func _end_turn() -> void:
	World.submit("cend")
	World.step()


# --- память по бойцам ----------------------------------------------------------

func test_return_recalls_the_bush_but_never_tracks_the_hidden_enemy() -> void:
	Combat.no_quiet = true
	var bush := Vector2i(12,18)
	Grid._bushes[bush] = true
	Grid._bushes[Vector2i(8,18)] = true
	var c := _fight([_goblin("g",[12,18],4)],Vector2i(8,18),0)
	assert_true(Combat.noah_sees_cell(c,bush))
	assert_false(Combat.noah_sees("g"))
	assert_true(Head.bush_memory.is_empty())
	c = _fight([_goblin("g",[12,18],4)],Vector2i(10,18),0)
	assert_true(Combat.noah_sees("g"))
	assert_eq(Head.bush_memory.size(),1)
	WorldState.noah_x = 8
	assert_true(CombatMemory.remembered_bushes(c).is_empty())
	Head.from_dict(JSON.parse_string(JSON.stringify(Head.to_dict())))
	LoopManager.die("debug")
	LoopManager.resolve_death()
	WorldState.step = Clock.time_to_step(2,12,0)
	Combat.no_quiet = true
	Grid._bushes[bush] = true
	Grid._bushes[Vector2i(8,18)] = true
	c = _fight([_goblin("g",[12,18],4)],Vector2i(8,18),0)
	assert_eq(Combat.pos(c,"g"),bush)
	assert_false(Combat.noah_sees("g"))
	assert_eq(CombatMemory.remembered_bushes(c).size(),1)
	c.smoke.append([10,18,2])
	assert_true(CombatMemory.remembered_bushes(c).is_empty())
	c.smoke.clear()
	CombatFatigue._go_quiet(c)
	assert_eq(CombatMemory.remembered_bushes(WorldState.quiet_combat).size(),1)
	c.units.g.x = 7
	var memories := CombatMemory.remembered_bushes(c)
	assert_eq(memories.size(),1)
	if not memories.is_empty():
		assert_eq(memories.values()[0].x,12)
	WorldState.noah_dir = 4
	assert_true(CombatMemory.remembered_bushes(c).is_empty())
	WorldState.noah_dir = 0
	WorldState.noah_x = 10
	CombatMemory.observe_bushes(c)
	WorldState.noah_x = 8
	assert_true(CombatMemory.remembered_bushes(c).is_empty())


func test_a_plan_seen_executed_is_remembered_per_fighter() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	var plan: String = Combat.intent("g")
	assert_true(Combat.noah_sees("g"))
	assert_true(Combat.shown_icons().is_empty(), "в первый раз значков нет")
	_end_turn()
	assert_eq(Combat.seen_count(FIGHT, "g", plan), 1, "Ной видел, как гоблин выполнял план")
	# Та же расстановка в другой жизни: план тот же — значок есть, бледный.
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	assert_eq(Combat.intent("g"), plan)
	assert_true(Combat.shown_icons().has("g"))
	assert_eq(Combat.icon_strength("g"), 1, "видел раз — бледный")
	_end_turn()
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	assert_eq(Combat.icon_strength("g"), 2, "дважды — плотнее")
	_end_turn()
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	assert_eq(Combat.icon_strength("g"), 3, "трижды — твёрдый")


func test_an_unseen_fighter_is_not_remembered() -> void:
	_fight([_goblin("g", [1, 18], 0)], Vector2i(9, 18), 0)
	assert_false(Combat.noah_sees("g"), "гоблин далеко за спиной у Ноя")
	var plan: String = Combat.intent("g")
	_end_turn()
	assert_eq(Combat.seen_count(FIGHT, "g", plan), 0, "не видел и не получил от него — не помнит")


## Б1 (ревью боя 11.12): кто ударил самого Ноя, того план помнится, даже если Ной его не видел.
func test_the_one_who_hit_noah_is_remembered_unseen() -> void:
	_fight([_goblin("g", [6, 18], 0)], Vector2i(9, 18), 0)
	assert_false(Combat.noah_sees("g"), "гоблин за спиной у Ноя")
	var plan: String = Combat.intent("g")
	_end_turn()
	assert_eq(Combat.seen_count(FIGHT, "g", plan), 1, "ударил в спину — Ной это помнит")


func test_a_new_plan_hides_only_that_fighters_icon() -> void:
	_fight([_goblin("a", [12, 18], 4), _goblin("b", [12, 16], 4)], Vector2i(9, 18), 0)
	_end_turn()
	# Подготовка изменила только одного: b теперь стоит в другом месте, у него другой план.
	_fight([_goblin("a", [12, 18], 4), _goblin("b", [20, 30], 0)], Vector2i(9, 18), 0)
	assert_true(Combat.shown_icons().has("a"), "у неизменившегося значок остался")
	assert_false(Combat.shown_icons().has("b"), "у того, чей план стал новым, — пропал")


func test_only_plans_with_noah_are_always_visible() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	Combat.shown_for = CombatMemory._shown_key(c)
	Combat.shown = {"g": {"value": "move", "seen": 3}}
	assert_eq(Combat.icon("g", false), "", "без Ноя — только под курсором")
	assert_ne(Combat.icon("g", true), "")
	Combat.shown = {"g": {"value": "strike:noah", "seen": 1}}
	assert_ne(Combat.icon("g", false), "", "удар по Ною — всегда")


# --- правило трёх раз ------------------------------------------------------------

func _stress_for(id: String) -> int:
	for st: Variant in ArcData.stress_data()["stages"]:
		if str((st as Dictionary)["id"]) == id:
			return int((st as Dictionary)["from"])
	return 0


func _lies(seen: int) -> int:
	var n: int = 0
	for i: int in range(120):
		if CombatMemory._lies(FIGHT, "u%d" % i, "strike:noah", seen):
			n += 1
	return n


func test_false_icons_follow_the_rule_of_three() -> void:
	assert_eq(_lies(1), 0, "до «кошмаров» значки не врут")
	Head.stress = _stress_for("nightmares")
	var once: int = _lies(1)
	var twice: int = _lies(2)
	assert_between(once, 25, 55, "видел раз — врёт примерно в одном случае из трёх")
	assert_lt(twice, once, "дважды — реже")
	assert_eq(_lies(3), 0, "трижды — никогда")
	Head.stress = _stress_for("edge")
	assert_gt(_lies(1), once, "на грани врёт чаще")
	assert_eq(_lies(3), 0)


func test_a_lie_does_not_flicker_within_a_life_but_changes_between_lives() -> void:
	Head.stress = _stress_for("nightmares")
	var first: Array[bool] = []
	for i: int in range(40):
		first.append(CombatMemory._lies(FIGHT, "u%d" % i, "strike:noah", 1))
	for i: int in range(40):
		assert_eq(CombatMemory._lies(FIGHT, "u%d" % i, "strike:noah", 1), first[i], "в одной жизни — одинаково")
	Head.total_lives += 1
	var changed: bool = false
	for i: int in range(40):
		changed = changed or CombatMemory._lies(FIGHT, "u%d" % i, "strike:noah", 1) != first[i]
	assert_true(changed, "в другой жизни бросок другой")


func test_a_wrong_icon_shows_another_plan() -> void:
	Head.combat_memory = {FIGHT: {"g": {"strike:noah": 1, "move": 2}}}
	assert_eq(CombatMemory._false_plan(FIGHT, "g", "strike:noah"), "move", "другой план, который Ной у него видел")
	Head.combat_memory = {FIGHT: {"g": {"strike:noah": 1}}}
	assert_ne(CombatMemory._false_plan(FIGHT, "g", "strike:noah"), "strike:noah")


# --- «увидел — знаю» ----------------------------------------------------------

func test_seeing_a_reaction_shows_held_cells_for_that_weapon() -> void:
	var c: Dictionary = _fight([_goblin("s", [12, 18], 4, {"reach": 2}), _merc("m", [9, 17], 0)], Vector2i(9, 18), 0)
	assert_true(Combat.noah_sees("s"))
	assert_true(Combat.known_threat_cells().is_empty(), "реакцию копья Ной ещё не видел")
	Combat.walk(c, "m", [Vector2i(10, 17)] as Array[Vector2i], 1)
	assert_gt(int(Head.reactions_seen.get("reach", 0)), 0, "видел удар зоны копья")
	var cells: Array[Vector2i] = Combat.known_threat_cells()
	assert_true(cells.has(Vector2i(10, 18)), "клетки под копьём подсвечены")
	assert_false(cells.has(Vector2i(14, 18)), "за спиной копейщика — нет")


func test_reactions_survive_save() -> void:
	Head.reactions_seen = {"heavy": 2}
	var d: Dictionary = Head.to_dict()
	Head.reactions_seen = {}
	Head.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(int(Head.reactions_seen["heavy"]), 2)


# --- воры ----------------------------------------------------------------------

func test_thief_does_not_take_knives_mid_fight() -> void:
	_fight([_goblin("t", [12, 18], 4, {"traits": ["thief"]}), _merc("m", [20, 30], 0)], Vector2i(9, 18), 0)
	(WorldState.combat["knives"] as Array).append([11, 18])
	Combat.begin_turn(WorldState.combat)
	assert_ne(Combat.intent("t"), "steal", "посреди боя ножи не таскают")


func test_thief_picks_a_knife_on_the_way_when_his_side_runs() -> void:
	var c: Dictionary = _fight([_goblin("t", [12, 18], 4, {"traits": ["thief"]})], Vector2i(9, 18), 0)
	(c["knives"] as Array).append([13, 18])
	(c["knives"] as Array).append([10, 18])
	c["morale"]["enemy"] = 2
	_u("t")["plan"] = CombatAI.choose_plan(c, "t")
	assert_eq(Combat.intent("t"), "steal", "бежит — по пути прочь подбирает нож")
	assert_eq(Array(_u("t")["plan"]["cell"]), [13, 18], "только тот, что не ближе к Ною")


func test_one_thief_in_the_ravine() -> void:
	var n: int = 0
	for u: Variant in Combat.combats["goblin_ravine"]["units"]:
		if ((u as Dictionary).get("traits", []) as Array).has("thief"):
			n += 1
	assert_eq(n, 1)


# --- стрелка -------------------------------------------------------------------

func test_slow_needle_is_half_speed_and_off_by_default() -> void:
	Settings.slow_needle = false
	var normal: float = Settings.needle_speed()
	Settings.slow_needle = true
	assert_almost_eq(Settings.needle_speed(), normal / 2.0, 0.001)
