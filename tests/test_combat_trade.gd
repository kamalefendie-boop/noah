extends GutTest
## Обмен шагов и действия в обе стороны (#575, #585): раз за ход, усталость вдвое, второй удар — не в первый ход.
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


func test_second_strike_not_on_the_first_turn_nor_spent() -> void:
	_turn(1)
	_throw()
	assert_false(Combat.can_trade(c), "в первый ход нельзя")
	for turn: int in [2, 3]:
		_turn(turn)
		_throw()
		assert_true(Combat.can_trade(c), "ход %d: перерыва нет, платит усталостью" % turn)
	c["noah_tired"] = int(ArcData.fatigue_data()["spent"])
	_turn(4)
	c["acted"] = true
	assert_false(Combat.can_trade(c), "выдохся — не меняется")


func test_swap_tires_twice() -> void:
	var gain: int = int(ArcData.fatigue_data()["gain"]["weak"])
	_turn(2)
	_throw()
	CombatFatigue.tire(c)
	assert_eq(int(c["noah_tired"]), gain)
	_turn(3)
	_throw()
	_throw()
	assert_true(Combat.swapped(c))
	CombatFatigue.tire(c)
	assert_eq(int(c["noah_tired"]), gain * 3, "обычный ход и двойной")


## Рывок: целое действие — ещё столько же шагов, можно и на первом ходу.
func test_dash_gives_steps_for_the_action() -> void:
	_turn(1)
	var me: Vector2i = CombatGrid.noah(c)
	var far: Vector2i = Vector2i(-1, -1)
	var path: Array[Vector2i] = []
	for y: int in range(-8, 9):
		for x: int in range(-8, 9):
			var cell: Vector2i = me + Vector2i(x, y)
			if far.x < 0 and not CombatCells.leaves_field(cell):
				path = BattleReach.Forecast.dash_path(cell)
				if path.size() == 6:
					far = cell
	assert_ne(far, Vector2i(-1, -1))
	assert_true(bool(BattleReach.Forecast.movement(BattleReach.Forecast.dash_path(far))["dash"]))
	World.submit("cmove:%d,%d" % [far.x, far.y])
	World.step()
	assert_eq(CombatGrid.noah(c), me, "без рывка не дойти")
	World.submit("cdash")
	World.step()
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) * 2)
	assert_true(bool(c["acted"]))
	assert_false(Combat.can_throw("a_duel"), "ударить уже нечем")
	World.submit("cdash")
	World.step()
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) * 2, "второй раз за ход — нет")
	World.submit("cmove:%d,%d" % [far.x, far.y])
	World.step()
	assert_ne(CombatGrid.noah(c), me)


func test_no_dash_after_a_strike_or_a_fright() -> void:
	_turn(2)
	_throw()
	assert_false(Combat.can_dash(c), "действие потрачено")
	_turn(3)
	c["acted"] = true
	c["act_lost"] = true
	assert_false(Combat.can_dash(c))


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


## Нож с земли — 2 шага, действие цело: поднял и бросил. Но с места уже сошёл — второго удара нет.
func test_knife_from_ground_costs_steps_and_reload() -> void:
	_turn(2)
	var me: Vector2i = CombatGrid.noah(c)
	c["knives"] = [[me.x, me.y]]
	World.submit("cpick:%d,%d" % [me.x, me.y])
	World.step()
	assert_eq(int(WorldState.items["knives"]), 5)
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) - Combat.pick_steps(c))
	_throw()
	assert_eq(int(WorldState.items["knives"]), 4, "поднял и бросил")
	assert_false(Combat.can_trade(c))
	_turn(3)
	_throw()
	_throw()
	var back: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(int(back["traded"]), 3)
	assert_false(CombatSchema.combat({"id": "x"}).has("traded"), "прежние снимки те же")
