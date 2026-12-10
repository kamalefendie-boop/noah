extends GutTest
## Ход Ноя из трёх действий (концепт, «Ход Ноя», «Бросок ножа», «Скрытность в бою»): точный
## бросок, бросок вещей (камень, дым, масло), затаиться и засада; щит из мяса и выход из
## захвата; яд лучника; укрытие держит издалека.

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Head.life = 3
	Head.unlock_verbs()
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
	var u: Dictionary = {"id": id, "name": id, "side": "camp", "kind": "human", "cell": cell, "dir": dir,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "units": units,
			"camp": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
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

func test_precise_throw_narrows_the_zone_and_can_miss_even_the_unarmored() -> void:
	_fight([_goblin("g", [12, 18], 4), _goblin("far", [12, 22], 0)], Vector2i(9, 18), 0)
	assert_lt(Combat.throw_zone("g"), 0.0, "обычный бросок по бездоспешному — без мини-игры")
	assert_gt(Combat.throw_zone("g", "precise"), 0.0, "точный — мини-игра есть всегда")
	_do("cthrow:g,precise,miss")
	assert_eq(int(_u("g")["wounds"]), 0, "точный бросок можно промахнуть совсем")
	assert_eq(int(WorldState.items["knives"]), 3, "нож брошен")


func test_precise_hit_on_light_armor_wounds_and_costs_an_action() -> void:
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	var body: float = Combat.throw_zone("g")
	assert_gt(body, 0.0)
	assert_lt(Combat.throw_zone("g", "precise"), body, "вся зона сужается")
	_do("cthrow:g,precise,hit")
	assert_eq(int(_u("g")["wounds"]), 1)
	assert_eq(int(_u("g")["lost"]), 1, "цель вдобавок теряет действие")


func test_first_throw_from_hiding_hits_for_sure() -> void:
	_fight([_goblin("g", [12, 18], 4, {"armor": "light"})], Vector2i(9, 18), 0)
	WorldState.hidden = true
	assert_true(Combat.sure_hit())
	_do("cthrow:g,body,miss")
	assert_gt(int(_u("g")["wounds"]), 0, "из укрытия — наверняка, даже мимо полосы")
	assert_false(WorldState.hidden, "и выдаёт Ноя")


func test_stone_stuns_without_a_wound() -> void:
	_fight([_goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	WorldState.give_item("stone")
	assert_true(Combat.throwables().has("stone"))
	_do("cthrow:g,body,auto,stone")
	assert_eq(int(_u("g")["wounds"]), 0)
	assert_eq(int(_u("g")["lost"]), 1, "камень: цель теряет действие")
	assert_false(WorldState.has_item("stone"), "камень брошен")
	assert_eq(int(WorldState.items["knives"]), 4, "ножи целы")


func test_smoke_blocks_sight_for_two_turns() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4), _merc("m", [15, 18], 4)], Vector2i(9, 18), 0)
	WorldState.give_item("smoke_pot")
	assert_true(Combat._sees(c, "m", "g"), "до дыма наёмник видит гоблина")
	_do("cthrow:g,body,auto,smoke_pot")
	assert_false(Combat._sees(c, "m", "g"), "сквозь дым не видно")
	assert_false(Combat._sees(c, "g", "noah"), "изнутри дыма не видно")
	assert_false(Combat.can_throw("g"), "и бросить в дым нельзя")
	c["turn"] = 2
	Combat._begin_turn(c)
	assert_false(Combat._sees(c, "m", "g"), "второй ход — дым ещё стоит")
	c["turn"] = 3
	Combat._begin_turn(c)
	assert_true((c["smoke"] as Array).is_empty(), "дым рассеялся")


func test_oil_drops_those_in_it_and_those_who_step_in() -> void:
	var c: Dictionary = _fight([_goblin("g", [12, 18], 4, {"armor": "light"}), _merc("m", [10, 20], 0)],
			Vector2i(8, 18), 0)
	WorldState.give_item("oil")
	_do("cthrow:g,body,auto,oil")
	assert_eq(int(_u("g")["down"]), 1, "гоблин в луже упал")
	Combat._strike(c, "m", "g")
	assert_eq(int(_u("g")["wounds"]), 2, "лежащего лёгкое оружие ранит даже сквозь лёгкую броню")
	Combat._walk(c, "m", [Vector2i(11, 19)] as Array[Vector2i], 1)
	assert_eq(int(_u("m")["down"]), 1, "вошёл в масло — упал")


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
	Combat._walk(c, "g", [Vector2i(3, 36)] as Array[Vector2i], 1)
	assert_eq(int(_u("g")["wounds"]), 2, "вышел на линию — нож сам, наверняка и в того, кто не ждёт")
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_false(bool(c["ambush"]), "засада — один бросок")


# --- лучник и укрытие ---------------------------------------------------------

func test_cover_holds_from_afar_so_the_archer_runs_up() -> void:
	var c: Dictionary = _fight([_goblin("a", [3, 36], 0, {"ai": "ranged", "range": 6, "moves": 3})],
			Vector2i(7, 36), 4)
	assert_true(Combat._covered(c, "noah"), "Ной в устье оврага")
	assert_false(Combat._can_shoot_from(c, "a", Vector2i(3, 36), "noah"), "издалека по укрытию не стрелять")
	Combat._act(c, "a")
	assert_lte(Rules.dist(_cell("a"), WorldState.noah_cell()), Combat.COVER_CLOSE, "перебежал ближе")
	assert_eq(WorldState.noah_wounds, Combat.WOUND_HALVES, "и выстрелил")


func test_archer_poisons_and_the_wound_kills_unless_treated() -> void:
	var c: Dictionary = _fight([_goblin("a", [12, 18], 4, {"ai": "ranged", "range": 6, "poison_hours": 4})],
			Vector2i(9, 18), 0)
	Combat._strike(c, "a", "noah")
	assert_gt(WorldState.noah_poison, WorldState.step, "рана отравлена")
	assert_true(Rules.check(Rules.compile_conditions(["poisoned"], "тест", [] as Array[String])))
	Rules.apply(Rules.compile_effects(["cure:poison"], "тест", [] as Array[String]))
	assert_eq(WorldState.noah_poison, 0, "вылечили")
	WorldState.noah_wounds = 0
	Combat._strike(c, "a", "noah")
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
	assert_gt(Combat.grab_zone(), 0.0)
	_do("cgrab:band")
	assert_eq(Combat.holder(), "m")
	assert_eq(Combat.grip(), "weak", "попал в полосу — схватили слабо")
	var before: int = WorldState.noah_wounds
	Combat._strike(c, "x", "m")
	assert_gt(WorldState.noah_wounds, before, "удар по держащему приходится в Ноя")


func test_center_of_the_band_means_not_grabbed() -> void:
	_grab_fight()
	_do("cgrab:center")
	assert_eq(Combat.holder(), "")


func test_break_free_weak_is_one_action_firm_is_the_whole_turn() -> void:
	var c: Dictionary = _grab_fight()
	_do("cgrab:band")
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = Combat.NOAH_MOVES
	assert_false(Combat.can_throw("x"), "схваченный не бросает")
	_do("cfree")
	assert_eq(Combat.holder(), "")
	assert_eq(int(c["moves"]), Combat.NOAH_MOVES, "из слабого — только действие")
	after_each()
	before_each()
	c = _grab_fight()
	_do("cgrab:miss")
	assert_eq(Combat.grip(), "firm")
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = Combat.NOAH_MOVES
	_do("cfree")
	assert_eq(Combat.holder(), "")
	assert_eq(int(c["moves"]), 0, "из крепкого — весь ход")


func test_break_free_rank_lifts_the_grab_result() -> void:
	Head.skills["knife_close"] = 3
	_grab_fight()
	_do("cgrab:band")
	assert_eq(Combat.holder(), "", "«вырваться из захвата»: слабо — свободен")


func test_goblins_do_not_grab() -> void:
	var c: Dictionary = _fight([_goblin("x", [10, 18], 4, {"traits": ["meat_shield"], "wounds": 1}),
			_merc("m", [11, 18], 4)], Vector2i(9, 18), 0)
	_u("m")["plan"] = {"way": "strike", "target": "x", "cell": [0, 0]}
	assert_false(Combat._wants_grab(c, "x"))


# --- показ хода остальных -----------------------------------------------------

func test_others_turn_is_recorded_for_display_slow_when_aimed_at_noah() -> void:
	var c: Dictionary = _fight([_goblin("a", [14, 18], 4), _goblin("b", [14, 22], 4), _merc("m", [10, 22], 0)],
			Vector2i(9, 18), 0)
	_u("a")["plan"] = {"way": "strike", "target": "noah", "cell": [0, 0]}
	_u("b")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	_u("m")["plan"] = {"way": "wait", "target": "", "cell": [0, 0]}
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
			assert_true(bool(e["slow"]), "целится в Ноя — показ замедляется")
		if str(e["k"]) == "step" and str(e["who"]) == "b":
			b_steps += 1
			assert_false(bool(e["slow"]), "остальное — на x5")
	assert_gt(a_steps, 0)
	assert_gt(b_steps, 0)
	assert_eq(WorldState.fingerprint(), WorldState.fingerprint(), "показ в мир не входит")
