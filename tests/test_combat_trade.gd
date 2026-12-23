extends GutTest
## Обмен всех шагов на второе действие (#575): с места, не чаще чем раз в два хода, не в первый ход.
var c: Dictionary


func before_each() -> void:
	TestKit.reset(12345, true)
	assert_eq(ArenaSession.set_up("duel"), [] as Array[String])
	ArenaSession.begin("duel")
	c = WorldState.combat
	var me: Vector2i = CombatGrid.noah(c)
	var u: Dictionary = c["units"]["a_duel"]
	u["x"] = me.x + 3
	u["y"] = me.y
	u["wounds_max"] = 9
	WorldState.noah_dir = 0
	WorldState.noah_heading = 0


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func _throw() -> void:
	World.submit("cthrow:a_duel,body,hit")
	World.step()


## Чистый ход с номером turn: действие и шаги целы.
func _turn(turn: int) -> void:
	c["turn"] = turn
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = CombatFatigue.noah_moves(c)


func test_second_strike_costs_all_steps() -> void:
	_turn(2)
	assert_eq(FightPanel.trade_state(), 1, "виден заранее")
	_throw()
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_eq(FightPanel.trade_state(), 2)
	assert_true(Combat.can_throw("a_duel"))
	_throw()
	assert_eq(int(WorldState.items["knives"]), 2, "второй бросок в тот же ход")
	assert_eq(int(c["moves"]), 0, "за все шаги")
	_throw()
	assert_eq(int(WorldState.items["knives"]), 2, "третьего нет")
	assert_true(Combat.noah_turn_spent())


func test_once_in_two_turns_and_not_on_the_first() -> void:
	_turn(1)
	_throw()
	assert_false(Combat.can_trade(c), "в первый ход нельзя")
	for pair: Array in [[2, true], [3, false], [4, true]]:
		_turn(pair[0])
		_throw()
		assert_eq(Combat.can_trade(c), pair[1], "ход %d" % pair[0])
		if pair[1]:
			WorldState.items["knives"] = 4
			_throw()


func test_a_step_or_a_fright_closes_it() -> void:
	_turn(2)
	_throw()
	var me: Vector2i = CombatGrid.noah(c)
	World.submit("cmove:%d,%d" % [me.x - 1, me.y])
	World.step()
	assert_ne(CombatGrid.noah(c), me)
	assert_false(Combat.can_trade(c), "сошёл с места")
	_turn(4)
	c["acted"] = true
	c["act_lost"] = true
	assert_false(Combat.can_trade(c), "потерянное от испуга не вернуть")


func test_knife_from_ground_then_throw_and_reload() -> void:
	_turn(2)
	var me: Vector2i = CombatGrid.noah(c)
	c["knives"] = [[me.x, me.y]]
	World.submit("cpick:%d,%d" % [me.x, me.y])
	World.step()
	assert_eq(int(WorldState.items["knives"]), 5)
	_throw()
	assert_eq(int(WorldState.items["knives"]), 4, "поднял и бросил")
	var back: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(int(back["traded"]), 2)
	assert_false(CombatSchema.combat({"id": "x"}).has("traded"), "прежние снимки те же")
