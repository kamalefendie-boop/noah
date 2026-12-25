extends GutTest
## Убийство в лагере (раздел 9): тело остаётся, нашедший поднимает тревогу (розыск),
## свидетель через report_minutes доводит до петли; удар по своему держащему в бою.

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	var none: Array[Dictionary] = []
	for code: String in ArcData.npc_codes():
		WorldState.npcs[code]["out"] = "gone"
		Schedules.entries[code] = none.duplicate()


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


## Человек на клетке, бодрствует, смотрит в направлении dir.
func _put(code: String, cell: Vector2i, dir: int) -> void:
	var n: Dictionary = WorldState.npcs[code]
	n["out"] = ""
	n["x"] = cell.x
	n["y"] = cell.y
	n["dir"] = dir
	n["path"] = []
	(n["states"] as Dictionary)["awake"] = 1


func _noah(cell: Vector2i) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y


func _kill(code: String) -> void:
	Rules.apply(Rules.compile_effects(["kill:" + code], "тест", [] as Array[String]))


func _died_within(minutes: int) -> bool:
	var deaths: int = Head.deaths.size()
	for i: int in range(minutes):
		TestKit.steps(Clock.STEPS_PER_MINUTE)
		if Head.deaths.size() > deaths:
			return true
	return false


func test_witness_raises_the_alarm_and_walks_to_report() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 4)  # смотрит на Ноя
	_put("horst", Vector2i(20, 18), 4)
	var susp: int = WorldState.counter("camp_suspicion")
	_kill("sivy")
	var rec: Dictionary = WorldState.murders[0]
	assert_eq(rec["witnesses"], ["yon"])
	assert_true(bool(rec["found"]), "видел удар — тело найдено сразу")
	assert_true(bool(WorldState.flags.get("manhunt", false)), "начался розыск")
	assert_eq(WorldState.counter("camp_suspicion"), susp + 2)
	assert_eq(int(WorldState.npc_state("yon", "alert")), 1, "все на ногах настороже")
	TestKit.steps(Clock.STEPS_PER_MINUTE * 2)
	assert_lt(Rules.dist(WorldState.person_cell("yon"), Vector2i(20, 18)), 7, "Йон идёт к Хорсту")
	assert_true(_died_within(40), "дошёл и доложил, за Ноем послали — петля")
	assert_eq(str(Head.deaths[-1]["cause"]), "hanged")


func test_tough_witness_punishes_himself() -> void:
	_noah(Vector2i(10, 18))
	_put("yon", Vector2i(11, 18), 4)
	_put("sivy", Vector2i(14, 18), 4)  # видит; за убийство забивает сам
	_put("horst", Vector2i(30, 30), 4)
	_kill("yon")
	assert_eq(WorldState.murders[0]["witnesses"], ["sivy"])
	assert_true(_died_within(5), "подошёл и забил")
	assert_eq(str(Head.deaths[-1]["cause"]), "beaten_sivy")


func test_nobody_to_report_to_means_no_noose_yet() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 4)
	_kill("sivy")
	assert_false(_died_within(30), "Хорста нет — доложить некому")
	assert_gt(int(WorldState.murders[0]["report_at"]), 0, "свидетель ждёт")


func test_without_witness_the_body_waits_to_be_found_and_no_noose() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 0)  # отвернулся
	_kill("sivy")
	var rec: Dictionary = WorldState.murders[0]
	assert_eq(rec["witnesses"], [])
	assert_false(bool(rec["found"]))
	assert_eq(str(WorldState.npcs["sivy"]["out"]), "dead", "тело на клетке")
	assert_eq(WorldState.person_cell("sivy"), Vector2i(11, 18))
	_noah(Vector2i(20, 25))  # Ной ушёл
	WorldState.npcs["yon"]["dir"] = 4  # Йон обернулся и видит тело
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_true(bool(rec["found"]), "нашли тело")
	assert_true(bool(WorldState.flags.get("manhunt", false)))
	_put("horst", Vector2i(20, 25), 4)
	assert_false(_died_within(25), "свидетеля не было — петли нет")


func test_dead_witness_reports_nothing() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 4)
	_put("horst", Vector2i(20, 18), 4)
	_kill("sivy")
	WorldState.npcs["yon"]["out"] = "dead"
	assert_false(_died_within(25))
	assert_eq(int(WorldState.murders[0]["report_at"]), -1)


func test_sleepers_neither_witness_nor_find() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 4)
	(WorldState.npcs["yon"]["states"] as Dictionary)["awake"] = 0
	_kill("sivy")
	TestKit.steps(Clock.STEPS_PER_MINUTE)
	assert_eq(WorldState.murders[0]["witnesses"], [])
	assert_false(bool(WorldState.murders[0]["found"]))


func test_murders_survive_save() -> void:
	_noah(Vector2i(10, 18))
	_put("sivy", Vector2i(11, 18), 4)
	_put("yon", Vector2i(13, 18), 4)
	_kill("sivy")
	var snap: Dictionary = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	var fp: String = WorldState.fingerprint()
	WorldState.restore(snap)
	assert_eq(WorldState.fingerprint(), fp)


# --- удар по своему держащему в бою ------------------------------------------

func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	_noah(noah)
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	WorldState.items["knives"] = 4
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func _held_by_merc(extra_units: Array = []) -> Dictionary:
	var m: Dictionary = {"id": "m", "name": "Наёмник", "side": "ours", "kind": "human", "cell": [10, 18], "dir": 0,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2,
			"traits": ["meat_shield"], "wounds": 2}
	var g: Dictionary = {"id": "x", "name": "x", "kind": "goblin", "cell": [11, 18], "dir": 4, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	var c: Dictionary = _fight([g, m] + extra_units, Vector2i(9, 18), 0)
	CombatGrid.move_noah(c, Combat.pos(c, "m") + Vector2i.LEFT)
	Combat.place_unit(c, "x", Combat.pos(c, "m") + Vector2i.RIGHT)
	_u("x")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	c["phase"] = "others"
	Combat._run_others(c)
	World.submit("cgrab:hold")
	World.step()
	assert_eq(Combat.holder(), "m")
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = Combat.NOAH_MOVES
	return c


func test_holder_can_be_stabbed_only_with_the_rank() -> void:
	_held_by_merc()
	assert_false(Combat.can_stab("m"), "без «удара по тому, кто держит» — только вырваться")
	after_each()
	before_each()
	Head.skills["knife_close"] = 2
	_held_by_merc()
	assert_true(Combat.can_stab("m"), "со ступенью — можно, хоть он и свой")


func test_killing_own_holder_unseen_leaves_a_body_but_no_witness() -> void:
	Head.skills["knife_close"] = 2
	_held_by_merc()
	World.submit("cstab:m")
	World.step()
	assert_eq(str(_u("m")["out"]), "dead")
	assert_eq(WorldState.murders.size(), 1)
	var rec: Dictionary = WorldState.murders[0]
	assert_eq(str(rec["who"]), "~Наёмник")
	assert_eq(rec["witnesses"], [])


func test_killing_own_holder_before_the_squad_is_murder_in_camp() -> void:
	Head.skills["knife_close"] = 2
	# Второй свой стоит далеко: в этот ход ни до кого не дотянется, только видит (свидетель).
	var m2: Dictionary = {"id": "w", "name": "Другой", "side": "ours", "kind": "human", "cell": [9, 25], "dir": 6,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	_held_by_merc([m2])
	Combat.place_unit(WorldState.combat, "w", CombatGrid.noah() + Vector2i.DOWN * 6)
	_u("w")["dir"] = 6  # смотрит на Ноя
	World.submit("cstab:m")
	World.step()
	var rec: Dictionary = WorldState.murders[0]
	assert_eq(rec["witnesses"], [Witnesses.SQUAD], "отряд видел")
	assert_gt(int(rec["report_at"]), 0, "доложат — петля")
