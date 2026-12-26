extends GutTest
## Кто достанет Ноя на клетке и как подойти для удара (#511): только видимое, мир не меняется.
const FIGHT: String = "test_reach"
var reach: BattleReach


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	reach = BattleReach.new()


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	TestKit.reset()


func _unit(id: String, over: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": [8, 18], "dir": 0, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1, "moves": 3}
	u.merge(over, true)
	return u


func _fight(units: Array) -> Dictionary:
	WorldState.step = Clock.time_to_step(2, 12, 0)
	for code: String in WorldState.npcs:
		WorldState.npcs[code]["out"] = "gone"
	WorldState.noah_x = 10
	WorldState.noah_y = 18
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return WorldState.combat


func _who(cell: Vector2i, key: String) -> Array:
	return reach.threats(cell, key).map(func(t: Dictionary) -> String: return t["uid"])


func test_melee_reaches_moves_plus_weapon() -> void:
	var c: Dictionary = _fight([_unit("g")])
	var me: Vector2i = CombatGrid.noah()
	var far: int = CombatFatigue.moves(c, "g") + CombatStrikes.reach(c, "g")
	Combat.place_unit(c, "g", me + Vector2i.LEFT * far)
	assert_true(Combat.noah_sees("g"))
	var fp: String = WorldState.fingerprint()
	assert_eq(_who(me, "a"), ["g"])
	assert_eq(_who(me + Vector2i.RIGHT, "a"), [], "на клетку дальше — уже не достать")
	assert_true(reach.sees_enemies())
	assert_eq(WorldState.fingerprint(), fp)


func test_unseen_and_stunned_do_not_count() -> void:
	var c: Dictionary = _fight([_unit("g"), _unit("b")])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "g", me + Vector2i.LEFT * 2)
	Combat.place_unit(c, "b", me + Vector2i.RIGHT * 3)
	assert_false(Combat.noah_sees("b"), "за спиной")
	assert_eq(_who(me, "a"), ["g"], "о том, кого не видно, подсказка молчит")
	c.units.g["lost"] = 1
	assert_eq(_who(me, "b"), [], "пропускает ход")


func test_archer_and_cover() -> void:
	var c: Dictionary = _fight([_unit("a", {"ai": "ranged", "range": 5, "moves": 1})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "a", me + Vector2i.LEFT * 6)
	assert_eq(_who(me, "a"), ["a"])
	assert_true(bool(reach.threats(me, "a")[0]["shot"]))
	c.smoke.append([me.x - 1, me.y, 2])
	for y: int in [-1, 1]:
		c.smoke.append([me.x - 1, me.y + y, 2])
	assert_eq(_who(me, "b"), [], "сквозь дым не выстрелить")


func test_approach_prefers_the_back_and_needs_the_action() -> void:
	var c: Dictionary = _fight([_unit("g", {"dir": 4})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "g", me + Vector2i.LEFT * 3)
	var routes: Dictionary = BattleReach.Forecast.routes()
	var plan: Dictionary = BattleReach.approach("g", routes)
	assert_eq(plan["side"], "back", "враг смотрит от Ноя")
	assert_eq(plan["wounds"], 2)
	assert_true(routes.has(plan["cell"]))
	assert_string_contains(BattleReach.approach_words(plan), "сзади")
	assert_true(BattleReach.approach("g", routes, me + Vector2i.RIGHT).is_empty(), "не рядом с врагом")
	c["acted"] = true
	assert_eq(BattleReach.approach("g", routes)["side"], "back", "второй удар — по открытому, за силы")
	c["noah_force"] = 0
	assert_true(BattleReach.approach("g", routes).is_empty())


func test_refusals_are_plain_and_do_not_betray_the_hidden() -> void:
	var c: Dictionary = _fight([_unit("g"), _unit("h", {"hidden": true})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "g", me + Vector2i.LEFT * 2)
	Combat.place_unit(c, "h", me + Vector2i(-3, 2))
	assert_false(Combat.noah_sees("h"))
	var routes: Dictionary = BattleReach.Forecast.routes()
	assert_eq(BattleReach.refusal(me + Vector2i.UP, routes), "")
	assert_eq(BattleReach.refusal(me + Vector2i.LEFT * 2, routes), "Занято")
	assert_eq(BattleReach.refusal(me + Vector2i(-3, 2), routes), "", "о затаившемся ни слова")
	assert_string_contains(BattleReach.refusal(me + Vector2i.LEFT * 7, routes), "Далеко")
	c["moves"] = 0
	assert_eq(BattleReach.refusal(me + Vector2i.UP, {}), "Шагов не осталось")


func test_spear_does_not_reach_point_blank() -> void:
	var c: Dictionary = _fight([_unit("s", {"reach": 2, "style": "keep_distance", "moves": 0})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "s", me + Vector2i.LEFT)
	assert_eq(_who(me, "a"), [], "вплотную копью не размахнуться, отойти ему нечем")
	Combat.place_unit(c, "s", me + Vector2i.LEFT * 2)
	assert_eq(_who(me, "b"), ["s"])


func _answers(cell: Vector2i, key: String, spend: int = 0) -> Array:
	return reach.threats(cell, key, spend).map(func(t: Dictionary) -> String: return "%s:%s" % [t["uid"], t["answer"]])


func test_forces_run_out_in_turn_order() -> void:
	Head.combat_memory = {}
	var c: Dictionary = _fight([_unit("a"), _unit("b"), _unit("h", {"weapon": "heavy"})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "a", me + Vector2i(-2, 0))
	Combat.place_unit(c, "b", me + Vector2i(-2, 1))
	Combat.place_unit(c, "h", me + Vector2i(-2, -1))
	c["queue"] = [Combat.NOAH, "b", "a", "h"]
	c["qi"] = 0
	c["noah_force"] = CombatForce.N["dodge_new"] + CombatForce.N["dodge_known"]
	assert_eq(_answers(me, "a"), ["b:dodge", "a:none", "h:none"], "увидел, но цел — второй такой же удар стоит столько же (#676)")
	assert_eq(_answers(me + Vector2i.UP, "b", 1), ["b:dodge", "a:none", "h:none"], "силы на рывок — уже не на уворот")
	c["noah_force"] = CombatForce.N["dodge_known"]
	assert_eq(_answers(me, "c"), ["b:none", "a:none", "h:none"], "ранит ли первый и узнает ли Ной удар — не обещаем")
	c["noah_force"] = 0
	assert_eq(_answers(me, "d"), ["b:none", "a:none", "h:none"], "сил нет — открыт")
	CombatDodge.learn(c, "a")
	Head.total_lives += 1
	c["noah_force"] = CombatForce.N["dodge_known"] * 2
	assert_eq(_answers(me, "e"), ["b:dodge", "a:dodge", "h:none"], "видел в прошлой жизни — дешевле с первого раза")


func test_an_arrow_and_the_back_cannot_be_dodged() -> void:
	var c: Dictionary = _fight([_unit("a", {"ai": "ranged", "range": 6, "moves": 0}), _unit("f", {"moves": 0})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "a", me + Vector2i(-4, 0))
	Combat.place_unit(c, "f", me + Vector2i(-1, 1))
	var got: Array = _answers(me, "a")
	got.sort()
	assert_eq(got, ["a:shot", "f:dodge"])
	# В конце хода Ной сам повернётся к ним (#678), но не с «near» перед лицом: тот ударит за поворот.
	got = reach.threats(me, "b", 0, 0).map(func(t: Dictionary) -> String: return "%s:%s" % [t["uid"], t["answer"]])
	got.sort()
	assert_eq(got, ["a:shot", "f:dodge"], "обернётся")
	WorldState.combat = {}
	c = _fight([_unit("f", {"moves": 0}), _unit("near", {"moves": 0, "dir": 4})])
	Combat.place_unit(c, "f", me + Vector2i(-1, 0))
	Combat.place_unit(c, "near", me + Vector2i(1, 0))
	got = reach.threats(me, "c", 0, 0).map(func(t: Dictionary) -> String: return "%s:%s" % [t["uid"], t["answer"]])
	assert_has(got, "f:none", "спиной к нему — не увернуться")


## Второй стоит за первым: тот шагнёт к Ною и освободит дорогу (#678).
func test_the_one_behind_comes_when_the_first_moves_off() -> void:
	var c: Dictionary = _fight([_unit("a", {"moves": 1}), _unit("b", {"moves": 2})])
	var me: Vector2i = CombatGrid.noah()
	var graph: AStarGrid2D = CombatGrid.graph(c)
	var shut: Array[Vector2i] = []
	for x: int in range(-4, -1):  # коридор в одну клетку
		for y: int in [-1, 1]:
			if not graph.is_point_solid(me + Vector2i(x, y)):
				shut.append(me + Vector2i(x, y))
	for cell: Vector2i in shut:
		graph.set_point_solid(cell, true)
	Combat.place_unit(c, "a", me + Vector2i.LEFT * 2)
	Combat.place_unit(c, "b", me + Vector2i.LEFT * 3)
	c["queue"] = [Combat.NOAH, "a", "b"]
	c["qi"] = 0
	assert_eq(_who(me, "a"), ["a", "b"])
	c["queue"] = [Combat.NOAH, "b", "a"]
	assert_eq(_who(me, "b"), ["a"], "ходит раньше — дорога ещё занята")
	for cell: Vector2i in shut:
		graph.set_point_solid(cell, false)


## Топор накрывает три клетки: если остальные заняты, уворот не обещаем.
func test_nowhere_to_step_from_under_the_axe() -> void:
	var c: Dictionary = _fight([_unit("h", {"weapon": "heavy", "moves": 0})])
	var me: Vector2i = CombatGrid.noah()
	Combat.place_unit(c, "h", me + Vector2i.LEFT)
	assert_eq(_answers(me, "a"), ["h:dodge"])
	for d: Vector2i in WorldState.DIRS:
		if d.x >= 0:
			c["oil"].append([me.x + d.x, me.y + d.y])
	assert_eq(_answers(me, "b"), ["h:none"])
	assert_false(CombatDodge.asks(c, "h"), "и бой не спросит")


## Подсказка не врёт: тем же боем проверяем — на кого обещан уворот, тот и спросит.
func test_promise_matches_the_fight() -> void:
	Head.combat_memory = {}
	for force: int in [0, CombatForce.N["dodge_new"], CombatForce.FULL]:
		var c: Dictionary = _fight([_unit("a", {"moves": 0})])
		Combat.place_unit(c, "a", CombatGrid.noah() + Vector2i.LEFT)
		c["noah_force"] = force
		var said: Array = _answers(CombatGrid.noah(), "f%d" % force)
		assert_eq(said, ["a:dodge" if CombatDodge.asks(c, "a") else "a:none"], "сил %d" % force)
