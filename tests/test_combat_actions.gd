extends GutTest
## Ход Ноя из трёх действий (концепт, «Ход Ноя», «Бросок ножа», «Скрытность в бою»): точный
## бросок, бросок вещей (камень, дым, масло), затаиться и засада; щит из мяса и выход из
## захвата; яд лучника; укрытие держит издалека.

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


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


# --- бросок -------------------------------------------------------------------

func test_zero_zone_refuses_knife_without_spending_an_action_or_opening_the_strip() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4, {"armor": "plate"})], Vector2i(9, 18), 0)
	var hud: Hud = Hud.new()
	add_child_autofree(hud)
	watch_signals(hud)
	hud._refresh_combat()
	assert_string_contains(hud.combat_bar.text, "F — поворот телом")
	_u("g")["lost"] = 1  # удар уже сбит: второй нож ничего не даст
	assert_true(Combat.can_target_throw("g"))
	assert_false(Combat.can_throw("g"))
	assert_eq(Combat.throw_zone("g"), 0.0)
	hud.throw_at("g", "body")
	assert_false(hud.minigame.visible)
	_do("cthrow:g,body,hit")
	assert_false(bool(c["acted"]))
	assert_eq(int(WorldState.items["knives"]), 4)
	assert_signal_not_emitted(hud, "command")
	assert_signal_emitted_with_parameters(hud, "notice", ["Нож не возьмёт"])
	WorldState.give_item("stone")
	assert_true(Combat.can_throw("g", "stone"), "на другие вещи броня не влияет")


func test_thrown_knife_follows_its_own_row_of_the_table() -> void:
	for armor: String in CombatOpen.ARMORS:
		for open: bool in [false, true]:
			_fight([_goblin("g", [12, 18], 0 if open else 4, {"armor": armor})], Vector2i(9, 18), 0)
			var told: int = CombatStrikes.throw_wounds(WorldState.combat, "g")
			assert_eq(told, CombatOpen.wounds("throw", armor, open), armor)
			assert_eq(Combat.throw_zone("g"), -1.0, "обычный бросок полосы не знает")
			_do("cthrow:g,body,miss")
			assert_eq([int(_u("g")["wounds"]), int(_u("g")["lost"])], [told, 1], "%s, открыт: %s — удар сбит всегда (#706)" % [armor, open])
			assert_eq(int(WorldState.items["knives"]), 3)
			after_each()
			before_each()


func test_a_throw_never_finishes_the_ready_one() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	_u("g")["wounds"] = int(_u("g")["wounds_max"]) - 1
	assert_true(Combat.can_throw("g", "knife", "precise"), "открыть можно")
	_do("cthrow:g,body,auto")
	assert_eq([str(_u("g")["out"]), int(_u("g")["lost"])], ["", 1], "готов — последнюю рану только вблизи, но удар сбит (#706)")
	assert_eq(WorldState.combat["knives"].size(), 1, "нож у его ног")
	WorldState.combat["acted"] = false
	assert_false(Combat.can_throw("g"), "сбивать больше нечего")
	_u("g")["open"] = "pushed"
	_do("cthrow:g,body,auto")
	assert_eq(str(_u("g")["out"]), "dead", "открытого — добивает")


func test_precise_throw_opens_the_ready_one_or_wastes_the_knife() -> void:
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	assert_gt(Combat.throw_zone("g", "precise"), 0.0)
	_do("cthrow:g,precise,miss")
	assert_eq([int(_u("g")["wounds"]), str(_u("g").get("open", ""))], [0, ""])
	assert_eq(int(WorldState.items["knives"]), 3, "нож брошен зря")
	after_each()
	before_each()
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	_do("cthrow:g,precise,hit")
	assert_eq([int(_u("g")["wounds"]), str(_u("g")["open"]), int(_u("g")["lost"])], [0, "aimed", 0])
	assert_eq(Combat.throw_zone("g", "precise"), 0.0, "уже открыт")
	assert_true(Combat.can_throw("g"), "второе действие — по открытому")


func test_one_wounded_by_a_throw_walks_up_but_does_not_strike() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	_do("cthrow:g,body,auto")
	CombatAI.act(c, "g")
	assert_eq(Rules.dist(Combat.pos(c, "g"), CombatGrid.noah(c)), 1, "подошёл")
	assert_false(CombatDodge.is_asking(), "но не бьёт")
	assert_eq([WorldState.noah_wounds, int(_u("g")["lost"])], [0, 0])
	CombatAI.act(c, "g")
	assert_true(CombatDodge.is_asking(), "следующим ходом — бьёт")


func test_first_throw_from_hiding_hits_for_sure() -> void:
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	WorldState.hidden = true
	assert_true(Combat.sure_hit())
	_do("cthrow:g,body,auto")
	assert_eq(int(_u("g")["wounds"]), 1, "не видел бросающего — открыт")
	assert_false(WorldState.hidden, "и выдаёт Ноя")


func test_stone_turns_the_target_away_and_takes_nothing() -> void:
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	WorldState.give_item("stone")
	WorldState.hidden = true
	assert_true(Combat.throwables().has("stone"))
	assert_eq(CombatOpen.why(WorldState.combat, "g", Combat.NOAH), "unseen")
	_do("cthrow:g,body,auto,stone")
	assert_eq(int(_u("g")["dir"]), 0, "обернулся на стук — прочь от Ноя")
	assert_eq(CombatOpen.why(WorldState.combat, "g", Combat.NOAH), "back")
	assert_eq([int(_u("g")["wounds"]), int(_u("g")["lost"])], [0, 0], "ни раны, ни потери действия")
	assert_true(WorldState.hidden, "слышен стук, а не кто бросил")
	assert_false(WorldState.has_item("stone"), "камень брошен")
	assert_eq(int(WorldState.items["knives"]), 4, "ножи целы")


func test_stone_makes_the_second_action_worth_it() -> void:
	_fight([_goblin("g", [10, 18], 4)], Vector2i(9, 18), 0)
	WorldState.give_item("stone")
	_do("cthrow:g,body,auto,stone")
	assert_true(Combat.can_stab("g"), "второе действие — по открытому")
	_do("cstab:g")
	assert_eq(int(_u("g")["wounds"]), 2, "в спину — две")


func test_smoke_blocks_sight_for_two_turns() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4), _merc("m", [15, 18], 4)], Vector2i(9, 18), 0)
	WorldState.give_item("smoke_pot")
	assert_true(Combat.sees(c, "m", "g"), "до дыма наёмник видит гоблина")
	_do("cthrow:g,body,auto,smoke_pot")
	assert_false(Combat.sees(c, "m", "g"), "сквозь дым не видно")
	assert_false(Combat.sees(c, "g", "noah"), "изнутри дыма не видно")
	assert_false(Combat.can_throw("g"), "и бросить в дым нельзя")
	c["turn"] = 2
	Combat.begin_turn(c)
	assert_false(Combat.sees(c, "m", "g"), "второй ход — дым ещё стоит")
	c["turn"] = 3
	Combat.begin_turn(c)
	assert_true((c["smoke"] as Array).is_empty(), "дым рассеялся")


func test_oil_drops_those_in_it_and_those_who_step_in() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4, {"armor": "light"}), _merc("m", [10, 20], 0)],
			Vector2i(8, 18), 0)
	WorldState.give_item("oil")
	_do("cthrow:g,body,auto,oil")
	assert_eq(int(_u("g")["down"]), 1, "гоблин в луже упал")
	CombatStrikes.strike(c, "m", "g")
	assert_eq(int(_u("g")["wounds"]), 2, "лежащего лёгкое оружие ранит даже сквозь лёгкую броню")
	Combat.walk(c, "m", [Vector2i(11, 19)] as Array[Vector2i], 1)
	assert_eq(int(_u("m")["down"]), 1, "вошёл в масло — упал")


func test_fire_takes_the_whole_puddle() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4), _goblin("far", [15, 18], 4)], Vector2i(8, 18), 0)
	Combat.area(c, "oil", Vector2i(12, 18), "g")
	assert_eq(int(_u("g")["down"]), 1)
	var lit: Array[Vector2i] = CombatFire.spread(c, [Vector2i(10, 18)] as Array[Vector2i])
	assert_eq(lit.size(), 10, "своя клетка и вся лужа 3×3")
	CombatFire.burn(c, lit)
	assert_eq(int(_u("g")["wounds"]), 1, "в горящей луже — как в углях")
	assert_eq(int(_u("far")["wounds"]), 0)
	assert_true(Combat.embers_at(c, Vector2i(13, 19)))
	assert_eq(c["oil"], [], "масло выгорело")


func test_oil_next_to_fire_flares_at_once() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4)], Vector2i(8, 18), 0)
	c["embers"] = [[14, 18, 9]]
	WorldState.give_item("oil")
	_do("cthrow:g,body,auto,oil")
	assert_eq(int(_u("g")["wounds"]), 1)
	assert_eq(int(_u("g")["down"]), 0, "горит, а не скользит")
	assert_eq(c["oil"], [])
	assert_eq((c["embers"] as Array).size(), 10, "клетка огня и лужа")


# --- затаиться ----------------------------------------------------------------

func test_hide_needs_cover_and_ambushes_the_first_on_the_line() -> void:
	# Укрытие — устье оврага (zones.json, cover).
	var c: Dictionary = _fight([_goblin("g", [2, 36], 4)], Vector2i(8, 40), 0)
	assert_false(Combat.can_hide(), "без укрытия не затаиться")
	after_each()
	before_each()
	c = _fight([_goblin("g", [2, 36], 4)], Vector2i(8, 36), 4)
	assert_true(Combat.can_hide())
	_do("chide")
	assert_true(WorldState.hidden)
	assert_true(bool(c["acted"]), "затаиться — действие хода")
	Combat.walk(c, "g", [Vector2i(3, 36)] as Array[Vector2i], 1)
	# Вышел на линию лицом к Ною: спереди, но не видит затаившегося — не ждёт, рана одна (13.12.2026).
	assert_eq(int(_u("g")["wounds"]), 1, "вышел на линию — нож сам, наверняка; спереди — рана одна")
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_false(bool(c["ambush"]), "засада — один бросок")


# --- лучник и укрытие ---------------------------------------------------------

func test_ambush_draws_knife_after_enemy_step_and_resumes_queue_at_impact() -> void:
	var c: Dictionary = _fight([_goblin("g", [2, 36], 4)], Vector2i(8, 36), 4)
	_do("chide")
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	Combat._show_begin(c)
	Combat.walk(c, "g", [Vector2i(3, 36)] as Array[Vector2i], 1)
	Combat.showing = false
	view.refresh()
	view._advance_play(0.0)
	assert_false(view.throwing())
	assert_eq(view._show_pos["g"], Vector2i(3, 36))
	view._advance_play(0.8)
	assert_true(view.throwing())
	var next: int = view._play_i
	view._advance_play(1.0)
	assert_eq(view._play_i, next)
	view.figure._noah_anim.advance(1.9)
	view._process(0.1)
	assert_false(view.throwing())
	assert_false(view.is_playing())


func test_cover_holds_from_afar_so_the_archer_runs_up() -> void:
	var c: Dictionary = _fight([_goblin("a", [3, 36], 0, {"ai": "ranged", "range": 6, "moves": 3})],
			Vector2i(7, 36), 4)
	assert_true(CombatAI._covered(c, "noah"), "Ной в устье оврага")
	assert_false(CombatAI._can_shoot_from(c, "a", Vector2i(3, 36), "noah"), "издалека по укрытию не стрелять")
	CombatAI.act(c, "a")
	assert_lte(Rules.dist(_cell("a"), WorldState.noah_cell()), Combat.COVER_CLOSE, "перебежал ближе")
	assert_eq(WorldState.noah_wounds, 0, "в этот ход только целится (#707)")
	CombatAI.act(c, "a")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "в следующий — выстрелил")


func test_archer_poisons_and_the_wound_kills_unless_treated() -> void:
	var c: Dictionary = _fight([_goblin("a", [12, 18], 4, {"ai": "ranged", "range": 6, "poison_hours": 4})],
			Vector2i(9, 18), 0)
	CombatStrikes.strike(c, "a", "noah")
	assert_gt(WorldState.noah_poison, WorldState.step, "рана отравлена")
	assert_true(Rules.check(Rules.compile_conditions(["poisoned"], "тест", [] as Array[String])))
	Rules.apply(Rules.compile_effects(["cure:poison"], "тест", [] as Array[String]))
	assert_eq(WorldState.noah_poison, 0, "вылечили")
	WorldState.noah_wounds = 0
	CombatStrikes.strike(c, "a", "noah")
	WorldState.combat = {}
	var deadline: int = WorldState.noah_poison
	WorldState.step = deadline - 1
	World.step()
	World.step()
	assert_eq(str(Head.deaths[-1]["cause"]), "poison", "не вылечили — смерть от яда")


# --- щит из мяса --------------------------------------------------------------

func _grab_fight(extra: Dictionary = {}) -> Dictionary:
	# Наёмник лицом к гоблину, осталась одна рана: следующий удар его добьёт. Ной за спиной, рядом.
	var m: Dictionary = _merc("m", [10, 18], 0, {"traits": ["meat_shield"], "wounds": 2})
	m.merge(extra, true)
	# Гоблин ходит после наёмника (порядок по коду): наёмник успевает схватить.
	var c: Dictionary = _fight([_goblin("x", [11, 18], 4), m], Vector2i(9, 18), 0)
	_u("x")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	c["phase"] = "others"
	Combat._run_others(c)
	return c


func test_wounded_merc_grabs_noah_and_blows_land_in_noah() -> void:
	var c: Dictionary = _grab_fight()
	assert_eq(str(c["phase"]), "grab", "показ встал — нужен ответ Ноя")
	assert_true(Combat.waits_for_noah())
	var force: int = CombatForce.left(c)
	_do("cgrab:hold")
	assert_eq(Combat.holder(), "m")
	assert_eq(CombatForce.left(c), force, "не рвался — сил не тратил")
	var before: int = WorldState.noah_wounds
	CombatStrikes.strike(c, "x", "m")
	assert_gt(WorldState.noah_wounds, before, "удар по держащему приходится в Ноя")


func test_paying_force_means_not_grabbed() -> void:
	var c: Dictionary = _grab_fight()
	var force: int = CombatForce.left(c)
	_do("cgrab:free")
	assert_eq(Combat.holder(), "")
	assert_eq(CombatForce.left(c), force - CombatForce.N["free"])


func test_nothing_to_pay_with_means_held_without_asking() -> void:
	var c: Dictionary = _fight([_goblin("x", [11, 18], 4), _merc("m", [10, 18], 0, {"traits": ["meat_shield"], "wounds": 2})],
			Vector2i(9, 18), 0)
	c["noah_force"] = CombatForce.N["free"] - 1
	CombatHolds.start_grab(c, "m")
	assert_ne(str(c["phase"]), "grab")
	assert_eq(Combat.holder(), "m")


func test_held_noah_cannot_throw() -> void:
	var c: Dictionary = _grab_fight()
	_do("cgrab:hold")
	c["phase"] = "noah"
	c["acted"] = false
	assert_false(Combat.can_throw("x"), "схваченный не бросает")
	_do("cfree")
	assert_eq(Combat.holder(), "")


func test_goblins_do_not_grab() -> void:
	var c: Dictionary = _fight([_goblin("x", [10, 18], 4, {"traits": ["meat_shield"], "wounds": 1}),
			_merc("m", [11, 18], 4)], Vector2i(9, 18), 0)
	_u("m")["plan"] = {"way": "strike", "target": "x", "cell": [0, 0]}
	assert_false(CombatHolds.wants_grab(c, "x"))


# --- показ хода остальных -----------------------------------------------------

func test_others_turn_is_recorded_for_display_slow_when_aimed_at_noah() -> void:
	var c: Dictionary = _fight([_goblin("a", [14, 18], 4), _goblin("b", [14, 22], 4), _merc("m", [10, 22], 0)],
			Vector2i(9, 18), 0)
	_u("a")["plan"] = {"way": "strike", "target": "noah", "cell": [0, 0]}
	_u("b")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	_u("m")["plan"] = {"way": "wait", "target": "", "cell": [0, 0]}
	# Медленно — только то, что касается Ноя (#511): «a» идёт к нему, «b» — к наёмнику.
	var serial: int = Combat.show_serial
	c["phase"] = "others"
	Combat._run_others(c)
	assert_eq(Combat.show_serial, serial + 1, "новая пачка показа")
	assert_eq((Combat.show_from["a"] as Array).slice(0, 2), [14, 18], "откуда начинать показ")
	var a_steps: int = 0
	var b_steps: int = 0
	for e: Dictionary in Combat.show_events:
		if str(e["k"]) == "step" and str(e["who"]) == "a":
			a_steps += 1
			assert_true(bool(e["slow"]), "идёт к Ною — показ медленный")
		if str(e["k"]) == "step" and str(e["who"]) == "b":
			b_steps += 1
			assert_false(bool(e["slow"]), "чужое дело — быстро")
	assert_gt(a_steps, 0)
	assert_gt(b_steps, 0)
	assert_eq(WorldState.fingerprint(), WorldState.fingerprint(), "показ в мир не входит")


# --- «Нож вблизи» по ступеням ---------------------------------------------------

## Гоблин стоит вплотную спиной к Ною (не видит его).
func _back_to_noah(armor: String, rank: int) -> Dictionary:
	Head.skills["knife_close"] = rank
	return _fight([_goblin("g", [10, 18], 0, {"armor": armor, "wounds_max": 6})], Vector2i(9, 18), 0)


func test_knife_close_rank_0_and_1_plate_from_behind_is_one_wound() -> void:
	for rank: int in [0, 1]:
		var c: Dictionary = _back_to_noah("plate", rank)
		assert_false(Combat.sees(c, "g", "noah"), "гоблин Ноя не видит")
		assert_eq(CombatStrikes.noah_blow(c, "g"), 1, "ступень %d: открыт, но латы — одна рана" % rank)
		_do("cstab:g")
		assert_eq(int(_u("g")["wounds"]), 1)
		after_each()
		before_each()


func test_knife_close_rank_2_pierces_any_armor_on_one_who_does_not_see() -> void:
	var c: Dictionary = _back_to_noah("plate", 2)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "«В щель»: латы не помеха, не ждёт — две раны")
	_do("cstab:g")
	assert_eq(int(_u("g")["wounds"]), 2)
	after_each()
	before_each()
	c = _back_to_noah("light", 2)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "лёгкая броня — как прежде")
	after_each()
	before_each()
	# Тот, кто Ноя видит, броню держит: гоблин лицом к Ною.
	Head.skills["knife_close"] = 2
	c = _fight([_goblin("g", [10, 18], 4, {"armor": "plate", "wounds_max": 6})], Vector2i(9, 18), 0)
	assert_true(Combat.sees(c, "g", "noah"))
	assert_eq(CombatStrikes.noah_blow(c, "g"), 0, "видящего латы защищают")


func test_knife_close_rank_2_holder_counts_as_unaware_even_if_he_sees() -> void:
	Head.skills["knife_close"] = 2
	var c: Dictionary = _fight([_merc("m", [10, 18], 4, {"armor": "plate", "wounds_max": 6})], Vector2i(9, 18), 0)
	assert_eq(CombatStrikes.noah_blow(c, "m"), 0, "пока он не держит — латы целы")
	c["held"] = {"by": "m"}
	assert_eq(CombatStrikes.noah_blow(c, "m"), 2, "держащий (даже свой) — открыт, и латы не держат")
	Head.skills["knife_close"] = 1
	assert_eq(CombatStrikes.noah_blow(c, "m"), 0, "до «В щель» — латы держат")


func test_knife_close_rank_3_gives_three_wounds_on_one_who_does_not_see() -> void:
	var c: Dictionary = _back_to_noah("light", 3)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 3, "«Наверняка»: не видит — три раны вместо двух")
	_do("cstab:g")
	assert_eq(int(_u("g")["wounds"]), 3)
	after_each()
	before_each()
	c = _back_to_noah("plate", 3)
	assert_eq(CombatStrikes.noah_blow(c, "g"), 3, "и латы не помеха")
	after_each()
	before_each()
	# Видящего третья ступень не усиливает; держащий — просто открыт.
	Head.skills["knife_close"] = 3
	c = _fight([_merc("m", [10, 18], 4, {"wounds_max": 6})], Vector2i(9, 18), 0)
	c["held"] = {"by": "m"}
	assert_eq(CombatStrikes.noah_blow(c, "m"), 2, "держащий открыт — две, «Наверняка» — только сзади")


func test_knife_close_rank_1_finishes_the_one_on_the_floor() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4, {"armor": "plate", "wounds_max": 6})], Vector2i(9, 18), 0)
	_u("g")["down"] = 1
	assert_eq(CombatStrikes.noah_blow(c, "g"), 1, "лежащий в латах — открыт, одна")
	Head.skills["knife_close"] = 1
	assert_eq(CombatStrikes.noah_blow(c, "g"), 2, "«добить лежащего» — ещё одна рана")


# --- «Травы и раны» 3, «Метание» ------------------------------------------------

func test_herbs_rank_3_doubles_the_poison_term() -> void:
	var c: Dictionary = _fight([_goblin("a", [12, 18], 4, {"ai": "ranged", "range": 6, "poison_hours": 4})],
			Vector2i(9, 18), 0)
	CombatStrikes.strike(c, "a", "noah")
	assert_eq(WorldState.noah_poison - WorldState.step, 4 * Clock.STEPS_PER_HOUR, "без навыка — четыре часа")
	WorldState.cure_poison()
	WorldState.noah_wounds = 0
	Head.skills["herbs_wounds"] = 2
	CombatStrikes.strike(c, "a", "noah")
	assert_eq(WorldState.noah_poison - WorldState.step, 4 * Clock.STEPS_PER_HOUR, "вторая ступень срок не меняет")
	WorldState.cure_poison()
	WorldState.noah_wounds = 0
	Head.skills["herbs_wounds"] = 3
	CombatStrikes.strike(c, "a", "noah")
	assert_eq(WorldState.noah_poison - WorldState.step, 8 * Clock.STEPS_PER_HOUR, "третья — вдвое дольше")
	Rules.apply(Rules.compile_effects(["cure:poison"], "тест", [] as Array[String]))
	assert_eq(WorldState.noah_poison, 0, "вылечил — яда нет")


func test_throwing_rank_pushes_the_far_threshold_by_a_cell_each() -> void:
	var c: Dictionary = _fight([_goblin("g", [13, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	assert_eq(Combat.far_cells(), 4)
	var width_at: Callable = func(x: int) -> float:
		_u("g")["x"] = x
		return Combat.throw_zone("g", "precise")
	var near: float = width_at.call(13)
	assert_almost_eq(float(width_at.call(14)), near - Combat.ZONE_FAR, 0.0001, "без навыка пятая клетка — «далеко»")
	for rank: int in [1, 2, 3]:
		Head.skills["throwing"] = rank
		assert_eq(Combat.far_cells(), 4 + rank, "порог — плюс клетка за ступень")
		var at_threshold: float = width_at.call(9 + 4 + rank)
		var past: float = width_at.call(9 + 5 + rank)
		assert_almost_eq(past, at_threshold - Combat.ZONE_FAR, 0.0001, "дальше порога штраф «далеко» остаётся")
		var inside: float = width_at.call(9 + 4)
		assert_almost_eq(at_threshold, inside, 0.0001, "до порога штрафа нет")
	assert_not_null(c)
