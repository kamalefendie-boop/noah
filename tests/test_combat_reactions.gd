extends GutTest
## Удары вне очереди (концепт — «Атака по возможности»): кто держит бойца, бьёт, когда тот
## уходит или отворачивается, — если сам не занят другим противником. Правило общее для всех,
## кто дерётся, Ной тоже. Плюс зона удара, повадки бойцов, щит спереди и аура.

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _merc(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "side": "ours", "kind": "human", "cell": cell, "dir": dir,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	assert_true(Combat.is_noah_turn())
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func _cell(id: String) -> Vector2i:
	return Vector2i(int(_u(id)["x"]), int(_u(id)["y"]))


func _wounds(id: String) -> int:
	return int(_u(id)["wounds"])


func _step(id: String, to: Vector2i) -> void:
	Combat.walk(WorldState.combat, id, [to] as Array[Vector2i], 1)


# --- атака по возможности ----------------------------------------------------

func test_turning_away_from_a_free_merc_costs_a_blow_in_the_back() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0), _merc("merc", [11, 18], 4)], Vector2i(2, 18), 0)
	Combat.turn(c, "g", 4)
	assert_eq(int(_u("g")["dir"]), 4, "повернулся")
	assert_eq(_wounds("g"), 2, "наёмник оказался за спиной и ударил в открытую спину")


func test_turning_is_free_when_the_merc_has_a_second_goblin() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0), _merc("merc", [11, 18], 4),
			_goblin("g2", [12, 18], 4)], Vector2i(2, 18), 0)
	Combat.turn(c, "g", 4)
	assert_eq(_wounds("g"), 0, "наёмник занят вторым гоблином — поворот без удара")


func test_stepping_away_provokes_unless_the_merc_is_busy() -> void:
	_fight([_goblin("g", [10, 18], 0), _merc("merc", [11, 18], 4)], Vector2i(2, 18), 0)
	_step("g", Vector2i(9, 18))
	assert_eq(_cell("g"), Vector2i(9, 18), "отошёл")
	assert_eq(_wounds("g"), 1, "отход лицом к наёмнику — одна рана вне очереди")
	assert_true(bool(_u("merc")["reacted"]), "удар вне очереди один за ход")
	after_each()
	before_each()
	_fight([_goblin("g", [10, 18], 0), _merc("merc", [11, 18], 4), _goblin("g2", [12, 18], 4)],
			Vector2i(2, 18), 0)
	_step("g", Vector2i(9, 18))
	assert_eq(_wounds("g"), 0, "против наёмника двое — один отходит свободно")


func test_one_blow_per_round() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"wounds_max": 5}), _merc("merc", [11, 18], 4)],
			Vector2i(2, 18), 0)
	_step("g", Vector2i(10, 17))
	assert_eq(_wounds("g"), 1)
	_step("g", Vector2i(10, 16))
	assert_eq(_wounds("g"), 1, "реакция за ход уже потрачена")
	Combat.begin_turn(c)
	assert_false(bool(_u("merc")["reacted"]), "новый ход — новая реакция")


func test_noah_walking_away_provokes_unless_the_goblin_is_busy() -> void:
	_fight([_goblin("g", [10, 18], 4)], Vector2i(9, 18), 0)
	_do("cmove:7,18")
	_do("cdodge:no")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "гоблин держал Ноя и ударил, когда тот ушёл")
	after_each()
	before_each()
	_fight([_goblin("g", [10, 18], 4), _merc("merc", [11, 18], 4)], Vector2i(9, 18), 0)
	_do("cmove:7,18")
	assert_eq(WorldState.noah_wounds, 0, "гоблин занят наёмником — Ной уходит свободно")


func test_noah_strikes_a_goblin_that_walks_off() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0)], Vector2i(9, 18), 0)
	_step("g", Vector2i(11, 18))
	assert_eq(_wounds("g"), 2, "ушёл, не видя Ноя, — нож в спину, две раны")
	assert_true(bool(c["noah_reacted"]))



# --- зона удара ---------------------------------------------------------------

func test_spear_meets_the_first_who_steps_into_its_zone() -> void:
	_fight([_goblin("s", [10, 18], 4, {"reach": 2}),
			_merc("m1", [7, 18], 0), _merc("m2", [7, 17], 0)], Vector2i(2, 30), 0)
	_step("m1", Vector2i(8, 18))
	assert_eq(_wounds("m1"), 1, "вошёл в зону копья — удар")
	_step("m2", Vector2i(8, 17))
	assert_eq(_wounds("m2"), 0, "зона бьёт раз за ход")


func test_drunk_heavy_weapon_holds_no_zone() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4), _merc("h", [8, 18], 0, {"weapon": "heavy"})],
			Vector2i(2, 30), 0)
	assert_true(CombatStrikes._has_zone(c, "h"), "тяжёлое оружие держит зону")
	_u("h")["npc"] = "horst"
	WorldState.npcs["horst"]["states"]["drunk"] = 1
	assert_false(CombatStrikes._has_zone(c, "h"), "пьяный зону не держит")


func test_ai_does_not_walk_into_a_killing_zone() -> void:
	var c: Dictionary = _fight([_goblin("s", [10, 18], 4, {"reach": 2}), _merc("m", [7, 18], 0, {"wounds_max": 1})],
			Vector2i(2, 30), 0)
	assert_eq(CombatStrikes.zone_cost(c, "m", Vector2i(7, 18), Vector2i(8, 18)), 1, "вход в зону стоит раны")
	assert_eq(CombatAI._best_spot(c, "m", "s"), Vector2i(-1, -1), "последняя рана — к копью не лезет")


# --- повадки ------------------------------------------------------------------

## Копью вплотную не размахнуться (#645): отходит, даже когда отход стоит удара.
func test_spear_steps_back_to_strike() -> void:
	var c: Dictionary = _fight([_goblin("s", [10, 18], 4, {"reach": 2, "style": "keep_distance"}),
			_merc("m", [9, 18], 0)], Vector2i(2, 30), 0)
	Combat.begin_turn(c)
	CombatAI.act(c, "s")
	assert_eq(Rules.dist(_cell("s"), _cell("m")), 2)
	assert_gt(_wounds("s"), 0, "наёмник свободен — отход стоил удара")
	after_each()
	before_each()
	c = _fight([_goblin("s", [10, 18], 4, {"reach": 2, "style": "keep_distance"}),
			_merc("m", [9, 18], 0), _goblin("g2", [8, 18], 0)], Vector2i(2, 30), 0)
	Combat.begin_turn(c)
	CombatAI.act(c, "s")
	assert_eq(Rules.dist(_cell("s"), _cell("m")), 2, "наёмник занят — копейщик отошёл на длину копья")
	assert_eq(_wounds("s"), 0)
	assert_gt(_wounds("m"), 0, "и ударил")


func test_flanker_goes_around_to_the_side() -> void:
	var c: Dictionary = _fight([_goblin("f", [7, 18], 0, {"style": "flanker"}), _merc("m", [10, 18], 4)],
			Vector2i(2, 30), 0)
	Combat.begin_turn(c)
	CombatAI.act(c, "f")
	assert_eq(Rules.dist(_cell("f"), _cell("m")), 1, "дошёл")
	assert_false(Perception.can_see_cell(_cell("m"), int(_u("m")["dir"]), _cell("f")), "встал вне взгляда наёмника")
	assert_eq(_wounds("f"), 0, "обошёл, не подставившись")
	# Сторона — по телу цели (13.12.2026): сбоку — рана одна, со спины — две.
	var side: String = Combat.side_of(_cell("m"), int(_u("m")["dir"]), _cell("f"))
	assert_ne(side, "front", "зашёл не спереди")
	assert_eq(_wounds("m"), 2 if side == "back" else 1, "удар с неожиданной стороны")


func test_skirmisher_backs_off_only_when_it_is_free() -> void:
	var c: Dictionary = _fight([_goblin("a", [10, 18], 4, {"ai": "ranged", "range": 6, "style": "skirmisher"}),
			_merc("m", [9, 18], 0)], Vector2i(2, 30), 0)
	Combat.begin_turn(c)
	CombatAI.act(c, "a")
	assert_eq(_cell("a"), Vector2i(10, 18), "отход стоил бы удара — лучник стоит")
	assert_eq(_wounds("a"), 0)
	after_each()
	before_each()
	c = _fight([_goblin("a", [10, 18], 4, {"ai": "ranged", "range": 6, "style": "skirmisher"}),
			_merc("m", [9, 18], 0), _goblin("g2", [8, 18], 0)], Vector2i(2, 30), 0)
	Combat.begin_turn(c)
	CombatAI.act(c, "a")
	assert_gte(Rules.dist(_cell("a"), _cell("m")), 2, "наёмник занят — лучник отошёл")
	assert_eq(_wounds("a"), 0)


# --- щит спереди и аура -------------------------------------------------------

func test_front_armor_does_not_cover_the_back() -> void:
	var c: Dictionary = _fight([_goblin("cut", [10, 18], 4, {"armor": "light", "armor_front": true}),
			_merc("m", [9, 18], 0)], Vector2i(2, 30), 0)
	CombatStrikes.strike(c, "m", "cut")
	assert_eq(_wounds("cut"), 0, "в лицо — щит держит")
	_u("cut")["dir"] = 0
	CombatStrikes.strike(c, "m", "cut")
	assert_eq(_wounds("cut"), 2, "в спину щита нет")


func _stage(i: int) -> void:
	Head.stress = int((Development.stages[i] as Dictionary)["from"])
	assert_eq(Growth.stage_index(), i)


func test_superstitious_goblin_avoids_noah_then_runs() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4, {"traits": ["superstitious"]}),
			_merc("m", [9, 17], 0, {"armor": "light"})], Vector2i(9, 19), 0)
	_u("g")["seen"] = {"m": [9, 17], "noah": [9, 19]}
	Combat.begin_turn(c)
	assert_eq(Combat.intent("g"), "strike:noah", "без ауры — слабейший, Ной")
	_stage(2)
	Combat.begin_turn(c)
	assert_eq(Combat.intent("g"), "strike:m", "аура: Ноя бьют последним")
	if Development.stages.size() > 3:
		_stage(3)
		Combat.begin_turn(c)
		assert_eq(str((_u("g")["plan"] as Dictionary).get("way", "")), "flee", "сильная аура рядом — бежит")


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func test_opponent_cannot_walk_through_noah_on_a_stale_route() -> void:
	var c := _fight([_goblin("g", [10, 18], 0)], Vector2i(12, 18), 4)
	var path := Combat.unit_path(c, "g", Vector2i(11, 18))
	assert_eq(path, [Vector2i(11, 18)] as Array[Vector2i])
	_do("cmove:11,18")
	assert_eq(WorldState.noah_cell(), Vector2i(11, 18))
	Combat.walk(c, "g", path, 1)
	assert_eq(_cell("g"), Vector2i(10, 18))
	assert_eq(_wounds("g"), 0, "отменённый шаг не провоцирует удар")


func test_allied_blocker_stops_the_rest_of_a_route() -> void:
	var c := _fight([_goblin("a", [10, 18], 0), _goblin("b", [12, 18], 0)], Vector2i(5, 18), 0)
	Combat.walk(c, "a", [Vector2i(11,18), Vector2i(12,18), Vector2i(13,18)] as Array[Vector2i], 3)
	assert_eq(_cell("a"), Vector2i(11,18))


func test_cannot_squeeze_diagonally_between_two_fighters() -> void:
	var c := _fight([_goblin("g", [10,18], 0), _goblin("a", [11,18], 0), _goblin("b", [10,19], 0)], Vector2i(5,18), 0)
	_step("g", Vector2i(11,19))
	assert_eq(_cell("g"), Vector2i(10,18))
	assert_ne(Combat.unit_path(c, "g", Vector2i(11,19)), [Vector2i(11,19)] as Array[Vector2i])


func test_spawn_respects_existing_fighters_and_noah() -> void:
	var c := _fight([_goblin("a", [10,18], 0), _goblin("b", [10,18], 0), _goblin("c", [11,18], 0)], Vector2i(10,18), 4)
	var taken: Array[Vector2i] = []
	for uid: String in Combat.all(c):
		var spot := Combat.pos(c, uid)
		assert_false(taken.has(spot), uid)
		assert_true(Grid.is_walkable(spot))
		taken.append(spot)
	assert_eq(WorldState.noah_cell(), Vector2i(10,18))
	assert_eq(_cell("c"), Vector2i(11,18))


func test_noah_cannot_step_through_a_hidden_fighter() -> void:
	_fight([_goblin("g", [10,18], 4, {"hidden":true})], Vector2i(9,18), 0)
	assert_true(CombatNoah.path_for_noah(Vector2i(10,18)).is_empty())
	var route := CombatNoah.path_for_noah(Vector2i(11,18))
	assert_false(route.is_empty())
	assert_false(route.has(Vector2i(10,18)))
	_do("cmove:10,18")
	assert_eq(WorldState.noah_cell(), Vector2i(9,18))
