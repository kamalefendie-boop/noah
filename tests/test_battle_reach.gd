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
