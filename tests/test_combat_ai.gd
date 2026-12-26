extends GutTest
## Глубокий ИИ боя (раздел 15, «Поведение бойцов»; концепт — «Внимание и спина»,
## «Берегут спину», «Бьют в открытую спину»): план по отпечатку, удар в спину на две раны
## для всех, занятый не оборачивается, бережёт спину, бьёт в открытую спину, цели, дух,
## защита Ноя, перекрытый путь, люди лагеря вступают в бой.

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # бой с незамеченным Ноем проверяет другое — не затихает
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	# Люди лагеря далеко: в этих сценариях они не вмешиваются.
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Grid._bushes.clear()
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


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


func _fight(units: Array, noah: Vector2i, noah_dir: int, zone: String = "camp") -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	Combat.combats[FIGHT] = {"label": "Тест", "zone": zone, "round_steps": 16, "attacker": "noah", "units": units, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	assert_true(Combat.is_noah_turn())
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func test_bush_conceals_both_sides_without_blocking_sight_through_it() -> void:
	var c := _fight([_goblin("g", [10, 18], 0)], Vector2i(12, 18), 4)
	var bush := WorldState.noah_cell()
	Grid._bushes[bush] = true
	assert_true(CombatNoah.hide_spot(bush))
	assert_false(Combat.sees(c, "g", Combat.NOAH))
	assert_false(Combat.unit_sees_noah(_u("g")))
	assert_true(Perception.can_see_cell(Vector2i(10,18), 0, Vector2i(13,18)))
	WorldState.sneak = false
	assert_true(Combat.sees(c, "g", Combat.NOAH))
	WorldState.noah_x = 14
	Grid._bushes[WorldState.noah_cell()] = true
	assert_false(Combat.sees(c, "g", Combat.NOAH))
	Grid._bushes[Vector2i(10,18)] = true
	assert_false(Combat.noah_sees("g"))
	assert_gt(Senses.step_noise("run", bush), Senses.step_noise("walk", bush))


func test_witness_can_attack_until_they_look_away() -> void:
	var c := _fight([_goblin("g", [10, 18], 0)], Vector2i(12, 18), 4)
	var bush := Vector2i(13, 18)
	Grid._bushes[bush] = true
	CombatNoah._noah_move(bush)
	assert_eq(WorldState.noah_cell(), bush)
	assert_eq(_u("g").seen[Combat.NOAH], [13,18])
	assert_true(Combat.enemy_sees_noah(c))
	assert_true(Combat.unit_sees_noah(_u("g")))
	assert_false(CombatNoah.can_hide())
	assert_true(Combat.sees(CombatSchema.combat(c), "g", Combat.NOAH))
	Combat.turn(c, "g", 4)
	Combat.turn(c, "g", 0)
	assert_false(Combat.enemy_sees_noah(c))
	assert_true(Combat.remembers_bush(c, "g", Combat.NOAH))
	CombatAI.act(c,"g")
	assert_eq(Rules.dist(Combat.pos(c,"g"), bush), 1)
	assert_true(Combat.enemy_sees_noah(c))


func test_only_archer_who_saw_entry_can_shoot_until_smoke_breaks_contact() -> void:
	var bow := {"ai":"ranged", "range":6}
	var c := _fight([_goblin("a",[10,18],0,bow), _goblin("b",[10,19],4,bow)], Vector2i(12,18),4)
	Grid._bushes[Vector2i(13,18)] = true
	CombatNoah._noah_move(Vector2i(13,18))
	Combat.turn(c,"b",0)
	assert_true(CombatAI._can_shoot_from(c,"a",Combat.pos(c,"a"),Combat.NOAH))
	assert_false(CombatAI._can_shoot_from(c,"b",Combat.pos(c,"b"),Combat.NOAH))
	assert_false(Combat.sees(c,"b",Combat.NOAH))
	Combat.area(c,"smoke",Vector2i(12,18),"test")
	c.smoke.clear()
	assert_false(Combat.sees(c,"a",Combat.NOAH))
	assert_true(Combat.remembers_bush(c,"a",Combat.NOAH))


func test_bush_noise_and_empty_search_do_not_reveal_current_position() -> void:
	var c := _fight([_goblin("g", [10,18], 4)], Vector2i(12,18), 4)
	var bush := Vector2i(13,18)
	Grid._bushes[bush] = true
	CombatNoah._noah_move(bush)
	assert_false(_u("g").seen.has(Combat.NOAH))
	Combat.noise(c, bush, Senses.step_noise("run", bush))
	assert_eq(_u("g").seen[Combat.NOAH], [13,18])
	WorldState.noah_x = 8
	CombatAI.act(c,"g")
	assert_true(Combat.pos(c,"g").x > 10)
	assert_false(_u("g").seen.has(Combat.NOAH))
	assert_false(Combat.remembers_bush(c, "g", Combat.NOAH))


func _cell(id: String) -> Vector2i:
	return Vector2i(int(_u(id)["x"]), int(_u(id)["y"]))


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


## Пересчитать планы после ручной расстановки (то же, что в начале хода).
func _replan() -> void:
	Combat.begin_turn(WorldState.combat)


func test_busy_goblin_takes_two_wounds_from_behind() -> void:
	_fight([_goblin("g", [10, 18], 0), _merc("merc", [11, 18], 4)], Vector2i(8, 18), 0)
	assert_eq(Combat.intent("g"), "strike:merc", "гоблин занят наёмником")
	assert_eq(Combat.intent("merc"), "strike:g")
	_do("cmove:9,18")
	assert_false(Perception.can_see_cell(_cell("g"), int(_u("g")["dir"]), WorldState.noah_cell()), "Ной у него за спиной")
	_do("cstab:g")
	assert_eq(int(_u("g")["wounds"]), 2, "удар по тому, кто не ждёт, — две раны")


func test_goblin_guards_its_back_from_a_free_merc() -> void:
	# Живучий гоблин, Ной бросил нож издалека: уйти из-под наёмника стоит удара вне очереди,
	# но не жизни, — гоблин уходит туда, откуда видны оба.
	_fight([_goblin("g", [10, 18], 0, {"wounds_max": 5}), _merc("merc", [11, 18], 4)], Vector2i(8, 18), 0)
	_do("cthrow:g,body,auto")
	assert_eq(int(_u("g")["wounds"]), 1, "бросок ранит")
	_u("g")["lost"] = 0  # здесь важно место, а не рука
	Combat._run_others(WorldState.combat)
	var me: Vector2i = _cell("g")
	var dir: int = int(_u("g")["dir"])
	assert_ne(me, Vector2i(10, 18), "сдвинулся")
	assert_true(Perception.can_see_cell(me, dir, WorldState.noah_cell()), "видит Ноя")
	assert_true(Perception.can_see_cell(me, dir, _cell("merc")), "и наёмника")
	assert_gte(int(_u("g")["wounds"]), 3, "наёмник ударил вне очереди (и потом в свой ход)")


func test_wounded_goblin_does_not_step_out_under_a_killing_blow() -> void:
	# Ной вплотную сзади: уход — это удар наёмника и удар Ноя в спину. Гоблин держит фронт.
	_fight([_goblin("g", [10, 18], 0, {"wounds_max": 5}), _merc("merc", [11, 18], 4)], Vector2i(8, 18), 0)
	_do("cmove:9,18")
	_do("cstab:g")
	Combat._run_others(WorldState.combat)
	assert_eq(_cell("g"), Vector2i(10, 18), "три раны осталось, а уход стоит трёх: наёмник и Ной в спину")
	assert_eq(int(_u("g")["dir"]), 0, "и спиной к наёмнику не поворачивается")


func test_goblin_holds_front_when_no_spot_covers_both() -> void:
	# Гоблин зажат: со всех сторон, кроме спины и фронта, камни. Видеть обоих неоткуда.
	_fight([_goblin("g", [10, 18], 0, {"moves": 0}), _merc("merc", [11, 18], 4)], Vector2i(8, 18), 0)
	_do("cmove:9,18")
	_do("cstab:g")
	Combat._run_others(WorldState.combat)
	assert_eq(int(_u("g")["dir"]), 0, "не повернулся к Ною: перед ним свободный наёмник")
	assert_eq(WorldState.noah_wounds, 0)
	assert_eq(str(_u("merc")["hurt_by"]), "g", "бьёт того, кто перед ним (лёгкую броню в лоб не пробить)")


func test_goblin_turns_on_noah_when_the_merc_is_busy() -> void:
	# Наёмника окружили: его план — на сильного гоблина справа, к нашему он спиной.
	_fight([_goblin("g", [10, 18], 0, {"moves": 0}), _goblin("g2", [12, 18], 4, {"power": 3, "moves": 0}),
			_merc("merc", [11, 18], 0)], Vector2i(8, 18), 0)
	assert_eq(Combat.intent("merc"), "strike:g2", "наёмник бьёт опасного, к нашему гоблину спиной")
	_do("cmove:9,18")
	_do("cstab:g")
	_do("cend")
	_do("cdodge:no")
	assert_eq(int(_u("g")["dir"]), 4, "наёмник занят — гоблин повернулся к Ною")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES)


func test_fighters_take_an_open_back() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 0), _goblin("g2", [11, 15], 2, {"power": 3}),
			_merc("merc", [11, 18], 6)], Vector2i(20, 25), 4)
	_u("merc")["seen"] = {"g": [12, 18], "g2": [11, 15]}
	_u("g")["dir"] = 0  # смотрит прочь от наёмника
	_replan()
	assert_eq(Combat.intent("merc"), "strike:g", "открытая спина рядом важнее самого опасного")
	assert_eq(c["phase"], "noah")


func test_busy_fighter_ignores_steps_idle_one_turns() -> void:
	_fight([_goblin("busy", [10, 18], 0), _merc("merc", [11, 18], 4), _goblin("idle", [10, 23], 0)],
			Vector2i(6, 22), 0)
	assert_eq(Combat.intent("idle"), "wait")
	WorldState.sneak = false
	_do("cmove:8,20")
	assert_eq(int(_u("idle")["dir"]), Rules.dir_towards(_cell("idle"), WorldState.noah_cell()), "без цели — обернулся на шаги")
	assert_true((_u("idle")["seen"] as Dictionary).has("noah"))
	assert_eq(int(_u("busy")["dir"]), 0, "занятый наёмником не оборачивается")


func test_goblins_pick_the_weakest_and_skip_standing_plate() -> void:
	_fight([_goblin("g", [10, 18], 4),
			_merc("civ", [8, 18], 0, {"ai": "civilian", "armor": "none", "power": 0}),
			_merc("light", [9, 17], 0), _merc("plate", [11, 18], 4, {"armor": "plate", "power": 3})],
			Vector2i(9, 19), 0)
	_u("g")["seen"] = {"civ": [8, 18], "light": [9, 17], "plate": [11, 18], "noah": [9, 19]}
	_replan()
	assert_eq(Combat.intent("g"), "strike:civ", "сначала небоец")
	_u("civ")["out"] = "fled"
	_replan()
	assert_eq(Combat.intent("g"), "strike:noah", "потом бездоспешный")
	WorldState.noah_x = 30
	WorldState.noah_y = 30
	_replan()
	assert_eq(Combat.intent("g"), "strike:light", "потом лёгкая броня; латника не трогают")


func test_humans_hit_the_one_who_hurt_them_then_the_most_dangerous() -> void:
	_fight([_goblin("bandit", [10, 18], 0, {"kind": "human"}), _merc("weak", [11, 18], 4, {"power": 1}),
			_merc("strong", [11, 19], 4, {"power": 3})], Vector2i(20, 25), 4)
	_u("bandit")["seen"] = {"weak": [11, 18], "strong": [11, 19]}
	_u("bandit")["dir"] = 6
	_u("weak")["dir"] = 4
	_u("strong")["dir"] = 4
	_replan()
	assert_eq(Combat.intent("bandit"), "strike:strong", "самый опасный")
	_u("bandit")["grudge"] = "weak"
	_replan()
	assert_eq(Combat.intent("bandit"), "strike:weak", "тот, кто ранил")


func test_morale_leader_and_half_out() -> void:
	_fight([_goblin("boss", [10, 18], 0, {"traits": ["leader"]}), _goblin("coward", [10, 19], 0, {"traits": ["coward"]}),
			_goblin("mad", [10, 20], 0, {"traits": ["berserk"]}), _goblin("plain", [10, 21], 0)],
			Vector2i(20, 25), 4)
	for id: String in ["coward", "mad", "plain"]:
		_u(id)["seen"] = {"noah": [20, 25]}
	_u("boss")["out"] = "dead"
	_replan()
	assert_eq(int(WorldState.combat["morale"]["enemy"]), 1, "вожак выбыл — дрогнули")
	assert_eq(Combat.intent("coward"), "flee", "трус бежит, когда сторона дрогнула")
	assert_eq(Combat.intent("plain"), "strike:noah", "остальные держатся")
	_u("plain")["out"] = "dead"
	_replan()
	assert_eq(int(WorldState.combat["morale"]["enemy"]), 2, "вожак и половина — бегут")
	assert_eq(Combat.intent("mad"), "strike:noah", "бешеный не бежит")


## Вожак (решено 10 декабря 2026): пока жив и свои его видят, сторона не бежит — самое большее
## дрогнет; не видят — правило обычное.
func test_live_leader_seen_by_his_side_holds_it_from_running() -> void:
	_fight([_goblin("terror", [16, 18], 4, {"traits": ["fearsome"]}),
			_merc("cap", [8, 17], 0, {"traits": ["leader"]}), _merc("m1", [8, 19], 0),
			_merc("m2", [8, 21], 0), _merc("m3", [8, 23], 0)], Vector2i(9, 25), 0)
	_u("m2")["out"] = "dead"
	_u("m3")["out"] = "dead"
	_u("m1")["dir"] = Rules.dir_towards(Vector2i(8, 19), Vector2i(8, 17))
	_replan()
	assert_eq(int(WorldState.combat["morale"]["ours"]), 1, "половина выбыла и страшный враг, но вожак жив и на виду — только дрогнули")
	_u("m1")["dir"] = posmod(Rules.dir_towards(Vector2i(8, 19), Vector2i(8, 17)) + 4, 8)
	_replan()
	assert_eq(int(WorldState.combat["morale"]["ours"]), 2, "свои вожака не видят — бегут")
	_u("m1")["dir"] = Rules.dir_towards(Vector2i(8, 19), Vector2i(8, 17))
	_u("cap")["out"] = "dead"
	_replan()
	assert_eq(int(WorldState.combat["morale"]["ours"]), 2, "вожак выбыл — ступенью ниже, бегут")


func test_idle_merc_protects_noah() -> void:
	# Наёмник видит двоих: g целится в Ноя, g3 опаснее, но ни на кого не нацелен.
	_fight([_goblin("g", [10, 18], 4), _goblin("g3", [14, 22], 0, {"power": 3}), _merc("merc", [8, 17], 0)],
			Vector2i(9, 18), 0)
	_u("g")["seen"] = {"noah": [9, 18], "merc": [8, 17]}
	_u("g")["dir"] = 4
	_u("g3")["seen"] = {}
	_u("merc")["seen"] = {"g": [10, 18], "g3": [14, 22]}
	_replan()
	assert_eq(Combat.intent("g"), "strike:noah")
	assert_eq(Combat.intent("g3"), "wait")
	assert_eq(Combat.intent("merc"), "guard:g", "ему ничего не грозит — прикрывает Ноя от того, кто в него целится, а не бьёт самого опасного")


func test_outcast_is_guarded_only_by_those_he_owes() -> void:
	# То же положение, но Ноя публично выпороли: свободный наёмник за него не встаёт.
	_fight([_goblin("g", [10, 18], 4), _goblin("g3", [14, 22], 0, {"power": 3}), _merc("merc", [8, 17], 0)],
			Vector2i(9, 18), 0)
	_u("g")["seen"] = {"noah": [9, 18], "merc": [8, 17]}
	_u("g")["dir"] = 4
	_u("g3")["seen"] = {}
	_u("merc")["seen"] = {"g": [10, 18], "g3": [14, 22]}
	WorldState.flags["outcast"] = true
	_replan()
	assert_ne(Combat.intent("merc"), "guard:g", "изгоя не прикрывают")


func test_blocked_path_strike_the_blocker() -> void:
	# Овраг закрыт стеной; единственный проход — клетка (7,36), в ней стоит наёмник.
	_fight([_goblin("g", [9, 36], 4), _merc("civ", [5, 36], 0, {"ai": "civilian", "armor": "none", "power": 0}),
			_merc("merc", [7, 36], 0, {"armor": "none"})], Vector2i(20, 25), 4, "ravine")
	_u("g")["seen"] = {"civ": [5, 36], "merc": [7, 36]}
	_replan()
	assert_eq(Combat.intent("g"), "strike:civ")
	_do("cend")
	assert_gt(int(_u("merc")["wounds"]), 0, "путь перекрыт — бьёт того, кто перекрыл")


func test_hidden_target_is_searched_where_last_seen() -> void:
	_fight([_goblin("g", [10, 18], 4)], Vector2i(8, 18), 0)
	_u("g")["seen"] = {"noah": [8, 18]}
	_replan()
	assert_eq(Combat.intent("g"), "strike:noah")
	WorldState.noah_x = 8
	WorldState.noah_y = 14
	WorldState.hidden = true
	_do("cend")
	assert_eq(_cell("g"), Vector2i(8, 18), "пошёл туда, где видел Ноя последний раз")
	assert_eq(WorldState.noah_wounds, 0)


func test_camp_people_join_and_their_wounds_go_back_to_the_world() -> void:
	WorldState.npcs["sivy"]["out"] = ""
	WorldState.npcs["sivy"]["x"] = 13
	WorldState.npcs["sivy"]["y"] = 18
	_fight([_goblin("g", [10, 18], 0)], Vector2i(30, 30), 4)
	assert_true((WorldState.combat["units"] as Dictionary).has("sivy"), "Сивый слышит бой и вступает")
	assert_eq(str(_u("sivy")["side"]), "ours")
	_u("sivy")["wounds"] = 1
	Combat.sync(WorldState.combat, "sivy")
	assert_eq(int(WorldState.npcs["sivy"]["wounds"]), 1, "раны — в мир")


func test_thief_runs_off_with_a_knife() -> void:
	_fight([_goblin("thief", [10, 18], 4, {"traits": ["thief"]}), _goblin("boss", [30, 30], 0, {"traits": ["leader"]})],
			Vector2i(20, 25), 4)
	(WorldState.combat["knives"] as Array).append([9, 18])
	_u("boss")["out"] = "dead"  # вожак выбыл, половина стороны выбыла — бегут; ножи тащат только при бегстве
	_replan()
	assert_eq(Combat.intent("thief"), "steal")
	_do("cend")
	assert_eq(int(_u("thief")["loot"]), 1, "нож утащен")
	assert_eq((WorldState.combat["knives"] as Array).size(), 0)


func _same_setup() -> Dictionary:
	_fight([_goblin("g", [10, 18], 0), _goblin("g2", [10, 20], 0), _merc("merc", [11, 19], 4)], Vector2i(8, 19), 0)
	_do("cmove:9,19")
	_do("cend")
	while Combat.is_active() and not Combat.is_noah_turn():
		World.step()
	return {"g": Combat.intent("g"), "g2": Combat.intent("g2"), "merc": Combat.intent("merc"), "fp": Combat.fingerprint()}


func test_same_position_same_plans() -> void:
	var first: Dictionary = _same_setup()
	after_each()
	before_each()
	assert_eq(_same_setup(), first, "то же положение — те же планы и тот же отпечаток")


func test_one_armor_rule_for_everyone() -> void:
	_fight([_goblin("g", [10, 18], 0), _merc("light", [11, 18], 4), _merc("plate", [10, 19], 6, {"armor": "plate"}),
			_goblin("axe", [12, 19], 4, {"kind": "human", "weapon": "heavy"})], Vector2i(30, 30), 4)
	var c: Dictionary = WorldState.combat
	CombatStrikes.strike(c, "g", "light")
	assert_eq(int(_u("light")["wounds"]), 0, "лёгкое оружие не берёт лёгкую броню того, кто ждёт удара")
	_u("light")["dir"] = 0
	CombatStrikes.strike(c, "g", "light")
	assert_eq(int(_u("light")["wounds"]), 2, "не ждёт — две раны и сквозь лёгкую броню")
	assert_false(CombatAI._can_hurt(c, "g", "plate"), "стоящего латника лёгким не ранить — целью не выбирают")
	_u("plate")["down"] = 1
	assert_true(CombatAI._can_hurt(c, "g", "plate"), "лежащего — можно")
	_u("plate")["down"] = 0
	_u("plate")["dir"] = 0
	CombatStrikes.strike(c, "axe", "plate")
	assert_eq(int(_u("plate")["wounds"]), 1, "тяжёлое ранит и латника")


func test_debt_or_no_one_else_makes_them_guard_noah() -> void:
	# Сивому самому грозит гоблин; Ной затаился, его видит только тот, кто вплотную.
	WorldState.npcs["sivy"]["out"] = ""
	WorldState.npcs["sivy"]["x"] = 8
	WorldState.npcs["sivy"]["y"] = 17
	WorldState.npcs["sivy"]["dir"] = 0
	WorldState.hidden = true
	_fight([_goblin("g", [10, 18], 4), _goblin("g3", [11, 17], 4, {"power": 3}), _merc("other", [20, 20], 0)],
			Vector2i(9, 18), 0)
	_u("g")["seen"] = {"noah": [9, 18]}
	_u("g3")["seen"] = {"sivy": [8, 17]}
	_u("sivy")["seen"] = {"g": [10, 18], "g3": [11, 17]}
	_replan()
	assert_eq(Combat.intent("g"), "strike:noah")
	assert_eq(Combat.intent("g3"), "strike:sivy", "Сивому самому грозит гоблин")
	assert_eq(Combat.intent("sivy"), "strike:g3", "без долга он бьёт свою угрозу")
	WorldState.set_npc_state("sivy", "debt", 1)
	WorldState.npcs["sivy"]["debt_until"] = WorldState.step  # срок вышел — не бережёт
	_replan()
	assert_eq(Combat.intent("sivy"), "strike:g3", "срок обещания вышел — уже не бережёт")
	WorldState.npcs["sivy"]["debt_until"] = WorldState.step + 1000
	_replan()
	assert_eq(Combat.intent("sivy"), "guard:g", "Ной должен ему, срок не вышел — встаёт за Ноя")
	WorldState.set_npc_state("sivy", "debt", 0)
	assert_false(CombatAI._alone_with_noah(WorldState.combat, "sivy"))
	_u("other")["out"] = "fled"
	assert_true(CombatAI._alone_with_noah(WorldState.combat, "sivy"), "из своих в бою больше никого")
	_replan()
	assert_eq(Combat.intent("sivy"), "guard:g", "защищать больше некого — встаёт за Ноя")
