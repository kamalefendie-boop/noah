extends GutTest
## Бой (пачка «бой» очереди, 10 декабря 2026): цели боя (раздел 15, «Цели боя»), подготовка доходит
## до боя и предметы на поле (раздел 13), повтор боя по ходам (раздел 15, «Повтор»). Вожак — в
## test_combat_ai.

const FIGHT: String = "test_goals"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	Thoughts.clear()


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	Thoughts.clear()


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _merc(id: String, cell: Array, dir: int) -> Dictionary:
	return {"id": id, "name": id, "side": "ours", "kind": "human", "cell": cell, "dir": dir,
			"armor": "light", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}


func _fight(units: Array, noah: Vector2i, goals: Array = []) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0
	var errors: Array[String] = []
	var compiled: Array[Dictionary] = Combat.compile_goals(goals, units, "тест", errors)
	assert_eq(errors, [] as Array[String])
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary], "goals": compiled}
	Combat.start(FIGHT)
	assert_true(Combat.is_noah_turn())
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


## Ной кончает ход; мир живёт раунд до следующего хода Ноя (или до конца боя).
func _round() -> void:
	World.submit("cend")
	World.step()
	var n: int = 0
	while Combat.is_active() and not Combat.is_noah_turn() and n < 400:
		World.step()
		n += 1


## Гоблин далеко и смотрит прочь: Ноя не видит, бой идёт, никто никого не бьёт.
func _idle_goblin(id: String = "far") -> Dictionary:
	return _goblin(id, [6, 6], 4)


# --- цели боя -------------------------------------------------------------------

func test_hold_n_turns_done_at_the_end_of_the_round_with_consequences() -> void:
	var c: Dictionary = _fight([_idle_goblin()], Vector2i(20, 30),
			[{"id": "hold", "kind": "hold", "turns": 2, "on_success": ["set:ravine_held"]}])
	# Гоблин знает, где Ной (видел его) — ходы «продержаться» идут (решено автором 13 декабря 2026).
	(c["units"]["far"]["seen"] as Dictionary)["noah"] = [20, 30]
	_round()
	assert_eq(Combat.goal_status("hold"), "", "после первого хода ещё рано")
	_round()
	assert_eq(Combat.goal_status("hold"), "done")
	assert_true(bool(WorldState.flags["ravine_held"]), "последствия цели — в мир")
	assert_true((WorldState.combat["routed"] as Array).has("enemy"), "продержались — враги отступают")
	assert_eq(int(WorldState.combat["morale"]["enemy"]), 2, "их сторона бежит")


func test_hold_turns_do_not_run_while_enemies_know_nothing() -> void:
	_fight([_idle_goblin()], Vector2i(20, 30), [{"id": "hold", "kind": "hold", "turns": 2, "on_success": ["set:ravine_held"]}])
	_round()
	_round()
	_round()
	assert_eq(Combat.goal_status("hold"), "", "о Ное не знают — отсидеться не считается")
	assert_eq(int(WorldState.combat["engaged_turns"]), 0)


func test_failed_protect_does_not_end_the_fight() -> void:
	_fight([_idle_goblin(), _merc("ward", [24, 30], 0)], Vector2i(20, 30),
			[{"id": "save_ward", "kind": "protect", "who": "ward", "on_fail": ["count:camp_suspicion+1"]}])
	var before: int = WorldState.counter("camp_suspicion")
	_u("ward")["out"] = "dead"
	_round()
	assert_eq(Combat.goal_status("save_ward"), "failed")
	assert_eq(WorldState.counter("camp_suspicion"), before + 1)
	assert_true(Combat.is_active(), "проваленная цель бой не кончает: поражение одно — смерть Ноя")


func test_kill_goal_closes_with_the_fight() -> void:
	_fight([_idle_goblin(), _goblin("target", [8, 6], 4)], Vector2i(20, 30),
			[{"id": "kill_t", "kind": "kill", "who": "target", "on_success": ["set:ravine_held"]}])
	_u("target")["out"] = "dead"
	_u("far")["out"] = "fled"
	_round()
	assert_false(Combat.is_active(), "чужих не осталось — бой кончен")
	assert_true(bool(WorldState.flags["ravine_held"]), "цель решена при конце боя")


func test_unresolved_goals_close_by_outcome() -> void:
	_fight([_idle_goblin()], Vector2i(20, 30), [
		{"id": "go", "kind": "leave", "on_success": ["set:ravine_held"]},
		{"id": "hold", "kind": "hold", "turns": 9, "on_fail": ["count:camp_suspicion+1"]},
	])
	var before: int = WorldState.counter("camp_suspicion")
	Combat._end(WorldState.combat, "flee")
	assert_true(bool(WorldState.flags["ravine_held"]), "ушёл за край — «уйти» сделано")
	assert_eq(WorldState.counter("camp_suspicion"), before + 1, "не продержался — провал")


## Ной ушёл: защищаемый достался тем, кто остался и дерётся; если враги бегут — спасён.
func test_running_away_abandons_the_ward() -> void:
	var goal: Array = [{"id": "save_ward", "kind": "protect", "who": "ward"}]
	for broken: bool in [false, true]:
		_fight([_idle_goblin(), _merc("ward", [24, 30], 0)], Vector2i(20, 30), goal)
		var c: Dictionary = WorldState.combat
		c["morale"]["enemy"] = 2 if broken else 0
		Combat._end(c, "flee")
		assert_eq(str(c["goals"]["save_ward"]), "done" if broken else "failed")


func test_noah_remembers_the_goal_only_if_he_knows_it() -> void:
	var said: Array = []
	var f: Callable = func(kind: String, text: String) -> void: said.append([kind, text])
	Head.noah_thought.connect(f)
	var goal: Dictionary = {"id": "hold", "kind": "hold", "turns": 3, "known_if": ["fact:dogs_bark_at_night"],
			"thought": "Продержаться."}
	_fight([_idle_goblin()], Vector2i(20, 30), [goal])
	assert_eq(said, [], "не знает — мысли нет, на экране цели нет")
	WorldState.combat = {}
	Head.facts.append("dogs_bark_at_night")
	_fight([_idle_goblin()], Vector2i(20, 30), [goal])
	Head.noah_thought.disconnect(f)
	assert_eq(said, [["combat_goal", "Продержаться."]])
	assert_true(Thoughts.rank_of("combat_goal") >= 0, "вид мысли есть в таблице")


func test_ravine_data_has_goals() -> void:
	assert_false((Combat.combats["goblin_ravine"]["goals"] as Array).is_empty())


# --- предметы на поле ---------------------------------------------------------------

func _beside(cell: Vector2i) -> Vector2i:
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(cell + d):
			return cell + d
	return cell


func test_douse_the_lantern_reaches_the_goal() -> void:
	var lamp: Vector2i = Actions.object_cells["lantern_post"]
	_fight([_idle_goblin()], _beside(lamp),
			[{"id": "dark", "kind": "reach", "object": "lantern_post", "state": "out", "on_success": ["set:ravine_held"]}])
	var fa: Array[Dictionary] = Combat.field_actions()
	assert_lte(fa.size(), Combat.FIELD_SHOWN, "подсвечено не больше трёх")
	assert_eq(str(fa[0]["object"]), "lantern_post", "ближний первым")
	assert_true(bool(fa[0]["near"]))
	World.submit("cuse:lantern_post,douse")
	World.step()
	assert_eq(str(WorldState.objects["lantern_post"]), "out")
	assert_true(bool(WorldState.combat["acted"]), "это действие хода")
	assert_gt(Combat.field_actions().size(), 0, "второе действие — за силы")
	WorldState.combat["noah_force"] = 0
	assert_eq(Combat.field_actions(), [] as Array[Dictionary], "действие потрачено, сил нет — больше ничего")
	_round()
	assert_eq(Combat.goal_status("dark"), "done")
	assert_true(bool(WorldState.flags["ravine_held"]))


func test_far_object_cannot_be_used() -> void:
	var lamp: Vector2i = Actions.object_cells["lantern_post"]
	_fight([_idle_goblin()], Vector2i(lamp.x - 6, lamp.y + 6))
	World.submit("cuse:lantern_post,douse")
	World.step()
	assert_eq(str(WorldState.objects["lantern_post"]), "lit", "издалека не дотянуться")
	assert_false(bool(WorldState.combat["acted"]))


func test_tipped_barrel_spills_and_knocks_down_who_stands_there() -> void:
	var barrel: Vector2i = Actions.object_cells["wine_barrel"]
	var noah: Vector2i = _beside(barrel)
	var g_cell: Vector2i = Vector2i(-1, -1)
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(barrel + d) and barrel + d != noah:
			g_cell = barrel + d
			break
	_fight([_goblin("g", [g_cell.x, g_cell.y], 4)], noah)
	World.submit("cuse:wine_barrel,tip")
	World.step()
	assert_eq(str(WorldState.objects["wine_barrel"]), "empty")
	assert_false((WorldState.combat["oil"] as Array).is_empty(), "лужа вокруг бочки")
	assert_gt(int(_u("g")["down"]), 0, "стоял рядом — поскользнулся")


# --- подготовка доходит до боя ----------------------------------------------------------

func _join_patrol() -> Dictionary:
	_fight([_goblin("g", [10, 30], 0)], Vector2i(20, 34))
	WorldState.npcs["patrol_1"]["out"] = ""
	WorldState.npcs["patrol_1"]["x"] = 11
	WorldState.npcs["patrol_1"]["y"] = 30
	Combat.join(WorldState.combat, "patrol_1")
	return _u("patrol_1")


func test_sawn_spear_breaks_on_the_first_hit() -> void:
	WorldState.objects["guard_spear"] = "sawn"
	var p: Dictionary = _join_patrol()
	assert_eq(str(p["gear"]), "breaks_on_first_hit", "подпиленное копьё — его копьё")
	CombatStrikes.strike(WorldState.combat, "patrol_1", "g")
	assert_eq(int(_u("g")["wounds"]), 0, "первый удар — впустую, древко сломалось")
	assert_true(bool(p["broken"]))
	assert_eq(int(p["reach"]), 1)
	CombatStrikes.strike(WorldState.combat, "patrol_1", "g")
	assert_eq(int(_u("g")["wounds"]), 1, "дальше бьёт, но вблизи")


func test_whole_spear_hits_at_once() -> void:
	var p: Dictionary = _join_patrol()
	assert_eq(str(p["gear"]), "")
	CombatStrikes.strike(WorldState.combat, "patrol_1", "g")
	assert_eq(int(_u("g")["wounds"]), 1)


func test_a_dose_from_peace_weakens_in_the_fight() -> void:
	(WorldState.npcs["patrol_1"]["doses"] as Dictionary)["laxative_herbs"] = 10
	assert_eq(Actions.dose_tier("patrol_1", "laxative_herbs"), "low")
	var p: Dictionary = _join_patrol()
	assert_eq(int(p["wounds"]), 1, "живот крутит — входит в бой раненым")
	assert_lt(int(p["wounds"]), int(p["wounds_max"]), "но на ногах")
	assert_eq(Actions.dose_tier("yon", "laxative_herbs"), "", "не давали — ничего")


# --- повтор боя по ходам ---------------------------------------------------------------

func test_fight_step_is_where_the_last_fight_began() -> void:
	var r: Dictionary = {"commands": [[100, 0, "move:1,1"], [5000, 1, "cmove:2,2"], [5000, 2, "look:3"], [5000, 3, "cend"],
			[5200, 4, "cthrow:g,body,auto"], [6000, 5, "move:3,3"], [9000, 6, "cstab:h"]], "fingerprints": []}
	assert_eq(Replay.fight_step(r), 9000, "последний бой")
	r["commands"] = (r["commands"] as Array).slice(0, 6)
	assert_eq(Replay.fight_step(r), 5000)
	assert_eq(Replay.fight_step({"commands": [[1, 0, "move:1,1"]]}), -1, "боя не было")


func test_replay_of_a_fight_rewinds_without_drawing_until_it_begins() -> void:
	assert_false(Replay.start(0, true), "записей нет — нечего")
	Head.recordings[Head.current_point] = [{"commands": [[WorldState.step + 40, 0, "move:20,21"]], "fingerprints": []}]
	assert_false(Replay.has_fight(0), "в той жизни боя не было — к бою нельзя")
	assert_false(Replay.start(0, true))
