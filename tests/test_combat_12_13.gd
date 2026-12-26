extends GutTest
## Бой по решениям автора 13 декабря 2026 («Летопись», раздел 15). Сторона удара — по телу цели («Внимание
## и спина»): спереди три клетки, сбоку две, сзади три. Сзади — открыт; сбоку, если знает о бьющем, — готов (#639).

const FIGHT: String = "test_fight_sides"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 6, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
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
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func test_side_of_eight_cells() -> void:
	var me: Vector2i = Vector2i(10, 10)
	# Смотрит на восток (0): спереди — В, СВ, ЮВ; сбоку — С и Ю; сзади — З, СЗ, ЮЗ.
	for d: Vector2i in [Vector2i(1, 0), Vector2i(1, 1), Vector2i(1, -1)]:
		assert_eq(Combat.side_of(me, 0, me + d), "front", str(d))
	for d: Vector2i in [Vector2i(0, 1), Vector2i(0, -1)]:
		assert_eq(Combat.side_of(me, 0, me + d), "side", str(d))
	for d: Vector2i in [Vector2i(-1, 0), Vector2i(-1, 1), Vector2i(-1, -1)]:
		assert_eq(Combat.side_of(me, 0, me + d), "back", str(d))
	assert_eq(Combat.side_of(me, 0, me + Vector2i(5, 1)), "front", "издали — по направлению к бьющему")
	assert_eq(Combat.side_of(me, 0, me + Vector2i(0, 6)), "side")


func test_noah_knife_front_side_back_on_light_armor() -> void:
	# Гоблин в лёгкой броне справа от Ноя (Ной на (9,18)).
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 0, "спереди и видит — лёгкая броня держит нож")
	after_each()
	before_each()
	c = _fight([_goblin("g", [10, 18], 2, {"armor": "light"})], Vector2i(9, 18), 0)
	assert_false(Combat.sees(c, "g", "noah"))
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "сбоку и не знал о Ное — открыт")
	c["units"]["g"]["seen"]["noah"] = [9, 18]
	assert_eq(CombatStrikes.noah_blow(c, "g"), 0, "сбоку, но знает о Ное — закрылся, броня держит")
	after_each()
	before_each()
	c = _fight([_goblin("g", [10, 18], 0, {"armor": "light"})], Vector2i(9, 18), 0)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "со спины — две раны")


func test_strike_on_noah_side_does_not_kill_back_does() -> void:
	# Ной смотрит на север, гоблин справа — бок: одна рана (две полураны из четырёх).
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4)], Vector2i(9, 18), 6)
	assert_eq(CombatStrikes.would_wound(c, "g", "noah"), 1)
	CombatStrikes.land(c, "g", "noah")
	assert_eq(int(WorldState.noah_wounds), Combat.WOUND_HALVES, "сбоку Ноя не убивает")
	after_each()
	before_each()
	# Ной смотрит на запад, гоблин за спиной — две раны: насмерть.
	c = _fight([_goblin("g", [10, 18], 4)], Vector2i(9, 18), 4)
	assert_eq(CombatStrikes.would_wound(c, "g", "noah"), 2, "со спины — насмерть")


func test_turning_side_on_costs_one_wound_back_two() -> void:
	# Наёмник держит гоблина спереди; гоблин поворачивается боком — удар вне очереди, рана одна.
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4), _merc("m", [9, 18], 0)], Vector2i(2, 30), 0)
	Combat.turn(c, "g", 2)
	assert_eq(int(c["units"]["g"]["wounds"]), 1, "бок к держащему — одна рана")
	after_each()
	before_each()
	c = _fight([_goblin("g", [10, 18], 4), _merc("m", [9, 18], 0)], Vector2i(2, 30), 0)
	Combat.turn(c, "g", 0)
	assert_eq(int(c["units"]["g"]["wounds"]), 2, "спиной к держащему — две")


func test_ai_that_cannot_pierce_head_on_goes_behind() -> void:
	# Гоблин в лёгкой броне смотрит на наёмника: в лоб лёгкое оружие его не берёт.
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"armor": "light"}), _merc("m", [12, 18], 4, {"moves": 6})],
			Vector2i(2, 30), 0)
	assert_eq(CombatStrikes.would_wound(c, "m", "g", Vector2i(11, 18)), 0, "в лоб не пробить")
	var spot: Vector2i = CombatAI._best_spot(c, "m", "g")
	assert_ne(spot, Vector2i(-1, -1))
	assert_gt(CombatStrikes.would_wound(c, "m", "g", spot), 0, "выбрал место за спиной, откуда пробьёт")


# --- «Пуганый» вздрагивает один раз за бой -------------------------------------------------

func test_jumpy_flinches_once_per_fight() -> void:
	Head.scars.append("jumpy")
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4, {"weapon": "heavy"})], Vector2i(9, 18), 0)
	CombatStrikes._loud(c, Vector2i(10, 18), "g")
	assert_true(bool(c["startled"]), "первое громкое — вздрогнул")
	assert_true(bool(c["jumped"]))
	c["startled"] = false  # следующий ход
	CombatStrikes._loud(c, Vector2i(10, 18), "g")
	assert_false(bool(c["startled"]), "второй раз в этом бою — уже привык")
	after_each()
	before_each()
	c = _fight([_goblin("g", [10, 18], 4, {"weapon": "heavy"})], Vector2i(9, 18), 0)
	assert_false(bool(c["jumped"]), "в новом бою — снова может вздрогнуть")


# --- «Кто режет наших — того бьют первым» ------------------------------------------------

func _raider(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "side": "enemy", "kind": "human", "cell": cell, "dir": dir,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 1, "cause": "goblin_blade"}
	u.merge(extra, true)
	return u


func test_who_saw_noah_cut_a_comrade_goes_for_noah_first() -> void:
	# Ной на (9,18) лицом на восток; r1 к нему спиной, r2 смотрит на Ноя, r3 смотрит прочь.
	var c: Dictionary = _fight([_raider("r1", [10, 18], 0), _raider("r2", [12, 18], 4), _raider("r3", [12, 21], 0),
			_merc("m", [15, 18], 4, {"power": 3})], Vector2i(9, 18), 0)
	(c["units"]["r2"]["seen"] as Dictionary)["m"] = [15, 18]
	assert_ne(str(CombatAI.choose_plan(c, "r2")["target"]), "noah", "до удара — самый опасный, наёмник")
	World.submit("cstab:r1")
	World.step()
	assert_true((c["avengers"] as Array).has("r2"), "r2 видел удар")
	assert_false((c["avengers"] as Array).has("r3"), "r3 смотрел прочь — не видел")
	assert_eq(str(CombatAI.choose_plan(c, "r2")["target"]), "noah", "видевший бьёт Ноя первым")


func test_busy_avenger_holds_the_front() -> void:
	var c: Dictionary = _fight([_raider("r1", [10, 18], 0), _raider("r2", [12, 18], 4),
			_merc("m", [13, 18], 4)], Vector2i(9, 18), 0)
	World.submit("cstab:r1")
	World.step()
	assert_true((c["avengers"] as Array).has("r2"))
	# Наёмник вплотную метит в r2 — повернуться к Ною значит подставить ему спину.
	c["units"]["m"]["plan"] = {"way": "strike", "target": "r2", "cell": [0, 0]}
	c["units"]["r2"]["plan"] = {"way": "strike", "target": "noah", "cell": [0, 0]}
	CombatAI.act(c, "r2")
	var side: String = Combat.side_of(Vector2i(int(c["units"]["r2"]["x"]), int(c["units"]["r2"]["y"])),
			int(c["units"]["r2"]["dir"]), Vector2i(int(c["units"]["m"]["x"]), int(c["units"]["m"]["y"])))
	assert_ne(side, "back", "спину наёмнику не подставил")


# --- Очередь хода: сторона за стороной, начинает напавший ------------------------------------

func _fight_as(attacker: String, units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": attacker, "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func test_turn_order_alternates_sides_attacker_first_nearest_first() -> void:
	# Враги далеко друг от друга и от Ноя: в первый ход никто никого не достанет.
	var c: Dictionary = _fight_as("enemy", [_goblin("far", [20, 10], 4), _goblin("near", [16, 18], 4),
			_merc("m", [3, 18], 0)], Vector2i(9, 18), 0)
	assert_eq(c["queue"], ["near", "noah", "far", "m"], "враг, свой, враг, свой; внутри стороны — кто ближе к противнику")
	assert_true(Combat.is_noah_turn(), "до Ноя сходил ближний гоблин — теперь ход Ноя")
	after_each()
	before_each()
	c = _fight_as("ours", [_goblin("far", [20, 10], 4), _goblin("near", [16, 18], 4),
			_merc("m", [13, 18], 0)], Vector2i(9, 18), 0)
	assert_eq(c["queue"], ["m", "near", "noah", "far"], "напали свои: свой ближний первым")
	after_each()
	before_each()
	c = _fight_as("noah", [_goblin("far", [20, 10], 4), _goblin("near", [16, 18], 4),
			_merc("m", [13, 18], 0)], Vector2i(9, 18), 0)
	assert_eq(c["queue"][0], "noah", "напал сам Ной — ходит первым")


func test_ravine_ambush_enemies_move_before_noah() -> void:
	assert_eq(str(Combat.combats["goblin_ravine"].get("attacker", "enemy")), "enemy")
	WorldState.noah_x = 6
	WorldState.noah_y = 30
	Combat.start("goblin_ravine")
	var c: Dictionary = WorldState.combat
	assert_ne(str(c["queue"][0]), "noah", "засада: первыми ходят враги")


# --- Погоня и приманка ------------------------------------------------------------------

func _fight_in(zone: String, units: Array, noah: Vector2i, noah_dir: int, extra: Dictionary = {}) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	var cd: Dictionary = {"label": "Тест", "zone": zone, "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	cd.merge(extra, true)
	Combat.combats[FIGHT] = cd
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func _to_noah_turn() -> void:
	var n: int = 0
	while Combat.is_active() and not Combat.is_noah_turn() and n < 400:
		if Combat.waits_for_noah():
			World.submit("cdodge:no")  # преследователь догнал и бьёт (#694)
		World.step()
		n += 1


func test_seen_noah_is_chased_beyond_the_edge_then_escapes() -> void:
	var ended: Array[String] = []
	var on_end: Callable = func(o: String) -> void: ended.append(o)
	Combat.combat_ended.connect(on_end)
	_fight_in("yard", [_goblin("g", [12, 18], 0)], Vector2i(16, 18), 0, {"chase_turns": 0})
	assert_true(Combat.sees(WorldState.combat, "g", "noah"), "гоблин видит Ноя")
	World.submit("cmove:17,18")
	World.step()
	assert_true(Combat.is_active(), "за краем, а его видят — бой не кончился: за ним гонятся")
	assert_eq(int(WorldState.combat["chase"]), 1)
	World.submit("cend")
	World.step()
	_to_noah_turn()
	Combat.combat_ended.disconnect(on_end)
	assert_false(Combat.is_active(), "погоня кончилась (chase_turns) — Ной ушёл")
	assert_eq(ended, ["flee"] as Array[String])


func test_unseen_noah_leaves_and_allies_finish_the_fight_without_him() -> void:
	var lines: Array[String] = []
	var on_log: Callable = func(t: String) -> void: lines.append(t)
	Combat.combat_log.connect(on_log)
	var c: Dictionary = _fight_in("yard", [_goblin("g", [13, 17], 4), _merc("m", [12, 17], 0)], Vector2i(16, 18), 0)
	(c["units"]["g"]["seen"] as Dictionary)["m"] = [12, 17]
	(c["units"]["m"]["seen"] as Dictionary)["g"] = [13, 17]
	assert_false(Combat.sees(c, "g", "noah"), "гоблин смотрит на наёмника — Ноя не видит")
	World.submit("cmove:17,18")
	World.step()
	Combat.combat_log.disconnect(on_log)
	assert_false(Combat.is_active(), "ушёл незаметно — бой для Ноя кончился")
	var fought: bool = false
	for t: String in lines:
		fought = fought or t.contains("ранен") or t.contains("убит") or t.contains("броня держит")
	assert_true(fought, "свои с врагами досчитали бой без Ноя: %s" % [lines])
