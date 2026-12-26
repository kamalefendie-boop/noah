extends GutTest
## Силы Ноя (#640): рывок, второе действие, вырваться, отдышаться; ни одного пути потратить больше, чем есть.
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


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _throw() -> void:
	_do("cthrow:a_duel,body,hit")


## Чистый ход с номером turn: действие и шаги целы, силы — force.
func _turn(turn: int, force: int = CombatForce.FULL) -> void:
	c["turn"] = turn
	c["phase"] = "noah"
	c["acted"] = false
	c["moves"] = CombatFatigue.noah_moves(c)
	c["noah_force"] = force
	c.erase("act_lost")


func _held(force: int) -> void:
	_turn(2, force)
	c["held"] = {"by": "a_duel"}


# --- запас ------------------------------------------------------------------

func test_fight_starts_full_and_a_weak_noah_with_less() -> void:
	assert_eq(CombatForce.left(c), CombatForce.FULL)
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps() - 1
	assert_true(Body.hungry())
	CombatForce.begin(c)
	assert_eq(CombatForce.left(c), CombatForce.N["hungry"], "голодный")
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step - int(Growth.stage()["collapse_hours"]) * Clock.STEPS_PER_HOUR
	CombatForce.begin(c)
	assert_eq(CombatForce.left(c), CombatForce.N["hungry"], "невыспавшийся")


func test_a_plain_turn_costs_nothing_and_returns_nothing() -> void:
	_turn(2, 3)
	_throw()
	var me: Vector2i = CombatGrid.noah(c)
	_do("cmove:%d,%d" % [me.x - 1, me.y])
	assert_eq(CombatForce.left(c), 3, "шаг и первое действие — даром, удар сил не возвращает")


func test_an_old_save_in_the_middle_of_a_fight_gets_full_force() -> void:
	var old: Dictionary = JSON.parse_string(JSON.stringify(c))
	old.erase("noah_force")
	old.merge({"noah_tired": 30, "noah_worked": true, "traded": 2, "held": {"by": "a_duel", "grip": "firm"}}, true)
	var back: Dictionary = CombatSchema.combat(old)
	assert_eq(CombatForce.left(back), CombatForce.FULL)
	assert_eq(back["held"], {"by": "a_duel"})
	assert_false(back.has("traded") or back.has("noah_tired") or back.has("noah_worked"))


# --- второе действие ------------------------------------------------------------

func test_second_action_costs_force_and_comes_once() -> void:
	_turn(2)
	(c["units"]["a_duel"] as Dictionary)["dir"] = 0  # спиной: открыт
	assert_eq(FightPanel.second_state(), 1, "виден заранее")
	_throw()
	assert_eq(FightPanel.second_state(), 2)
	var me: Vector2i = CombatGrid.noah(c)
	_do("cmove:%d,%d" % [me.x + 1, me.y])
	_throw()
	assert_eq(int(WorldState.items["knives"]), 2, "второй бросок в тот же ход, и шаг не мешает")
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["second"])
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) - 1, "шаги целы")
	_throw()
	assert_eq(int(WorldState.items["knives"]), 2, "третьего нет")
	var back: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(int(back["second"]), 2, "загрузка третьего не даёт")
	assert_false(CombatSchema.combat({"id": "x"}).has("second"))


func test_second_blow_only_at_an_open_one() -> void:
	_turn(2)
	_throw()
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_false(CombatStrikes.can_throw("a_duel"), "готов — вторым не взять")
	_throw()
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_eq(CombatForce.left(c), CombatForce.FULL, "и сил не ушло")
	assert_eq(Hud.attack_plan("a_duel", "body", "knife", false)["text"], "Второй удар — только по открытому")
	CombatOpen.expose(c, "a_duel", "missed")
	assert_true(CombatStrikes.can_throw("a_duel"))
	_throw()
	assert_eq(int(WorldState.items["knives"]), 2)


func test_no_second_action_without_force_or_after_a_fright() -> void:
	_turn(2, CombatForce.N["second"] - 1)
	assert_eq(FightPanel.second_state(), 0)
	_throw()
	_throw()
	assert_eq(int(WorldState.items["knives"]), 3)
	assert_eq(CombatForce.left(c), CombatForce.N["second"] - 1)
	_turn(3)
	c["acted"] = true
	c["act_lost"] = true
	assert_false(CombatForce.can_second(c), "потерянное от испуга не вернуть")


# --- рывок -------------------------------------------------------------------------

func test_dash_pays_for_the_missing_steps_only() -> void:
	_turn(1)
	var me: Vector2i = CombatGrid.noah(c)
	var far: Dictionary[int, Vector2i] = {}
	for y: int in range(-8, 9):
		for x: int in range(-8, 9):
			var cell: Vector2i = me + Vector2i(x, y)
			if not CombatCells.leaves_field(cell):
				far[BattleReach.Forecast.dash_path(cell).size()] = cell
	assert_true(far.has(5) and far.has(6) and far.has(7))
	for length: int in [5, 6, 7]:
		var move: Dictionary = BattleReach.Forecast.movement(BattleReach.Forecast.dash_path(far[length]))
		assert_eq(int(move["dashes"]), ceili((length - 4) / 2.0), "%d клеток" % length)
		assert_eq(int(move["force"]), int(move["dashes"]) * CombatForce.N["dash"])
	var to: Vector2i = far[6]
	_do("cmove:%d,%d" % [to.x, to.y])
	assert_eq(CombatGrid.noah(c), me, "без рывка не дойти")
	_do("cdash")
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) + CombatForce.dash_steps(c))
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["dash"])
	assert_false(bool(c["acted"]), "действие цело")
	_do("cmove:%d,%d" % [to.x, to.y])
	assert_ne(CombatGrid.noah(c), me)


func test_dash_until_force_is_over_and_not_a_step_more() -> void:
	_turn(1)
	for _i: int in CombatForce.FULL + 3:
		_do("cdash")
	assert_eq(CombatForce.left(c), 0)
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) + CombatForce.FULL * CombatForce.dash_steps(c))
	assert_eq(CombatForce.dashes_for(c, int(c["moves"]) + 1), -1)
	assert_eq(BattleReach.Forecast.dash_path(CombatGrid.noah(c) + Vector2i(30, 0)).size(), 0)


func test_held_noah_does_not_dash() -> void:
	_held(CombatForce.FULL)
	_do("cdash")
	assert_eq(CombatForce.left(c), CombatForce.FULL)


# --- отдышаться -----------------------------------------------------------------------

func test_rest_is_an_action_and_gives_more_out_of_sight() -> void:
	_turn(2, 1)
	assert_true(Combat.enemy_sees_noah(c))
	_do("crest")
	assert_eq(CombatForce.left(c), 1 + CombatForce.N["rest"])
	assert_true(bool(c["acted"]))
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c), "шаги остались")
	_do("crest")
	assert_eq(CombatForce.left(c), 1 + CombatForce.N["rest"], "второй раз за ход — нет, даже за силы")
	_turn(3, 1)
	(c["units"]["a_duel"] as Dictionary)["dir"] = 0
	assert_false(Combat.enemy_sees_noah(c))
	_do("crest")
	assert_eq(CombatForce.left(c), 1 + CombatForce.N["rest_unseen"])


func test_rest_never_goes_over_the_top() -> void:
	_turn(2, CombatForce.FULL - 1)
	assert_eq(CombatForce.rest_gain(c), 1)
	_do("crest")
	assert_eq(CombatForce.left(c), CombatForce.FULL)
	_turn(3)
	_do("crest")
	assert_false(bool(c["acted"]), "полный — действие не тратится зря")


# --- хватка ------------------------------------------------------------------------------

func test_breaking_free_costs_force_not_the_action() -> void:
	_held(CombatForce.FULL)
	assert_eq(CombatOpen.state(c, Combat.NOAH), "held", "пока держат — открыт")
	assert_true(Combat.can_free())
	_do("cfree")
	assert_eq(Combat.holder(), "")
	assert_eq(CombatForce.left(c), CombatForce.FULL - CombatForce.N["free"])
	assert_false(bool(c["acted"]))
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c))


func test_without_force_he_rests_first_and_breaks_free_the_same_turn() -> void:
	_held(0)
	assert_false(Combat.can_free())
	_do("cfree")
	assert_eq(Combat.holder(), "a_duel")
	_do("crest")
	_do("cfree")
	assert_eq(Combat.holder(), "", "выход есть всегда — ценой действия")
	assert_eq(CombatForce.left(c), CombatForce.N["rest"] - CombatForce.N["free"])


func test_scar_and_skill_make_breaking_free_cheaper() -> void:
	assert_eq(CombatForce.free_cost(), CombatForce.N["free"])
	Head.scars.append("jumpy")
	assert_eq(CombatForce.free_cost(), CombatForce.N["free_easy"])
	Head.scars.erase("jumpy")
	Head.skills["knife_close"] = 3
	assert_eq(CombatForce.free_cost(), CombatForce.N["free_easy"])


# --- ноль ----------------------------------------------------------------------------------

func test_zero_force_leaves_noah_open_and_keeps_his_steps() -> void:
	_turn(2, 1)
	assert_eq(CombatOpen.state(c, Combat.NOAH), "")
	assert_eq(Combat.tier(Combat.NOAH), Combat.WINDED)
	_do("cdash")
	assert_eq(CombatOpen.state(c, Combat.NOAH), "spent")
	assert_eq(Combat.tier(Combat.NOAH), Combat.SPENT)
	assert_eq(CombatFatigue.noah_moves(c), CombatGrid.steps(Combat.NOAH_MOVES, c))
	CombatFatigue.knock(c, Combat.NOAH)
	assert_false(Combat.down(c, Combat.NOAH), "без сил не падает: и так открыт")


func test_turn_is_not_over_while_there_is_something_to_pay_with() -> void:
	_turn(2, 0)
	c["acted"] = true
	c["moves"] = 0
	assert_true(Combat.noah_turn_spent())
	c["noah_force"] = 1
	assert_eq(Combat.noah_turn_spent(), not CombatNoah.in_danger(c), "рывок нужен, только если кто-то достанет (#678)")


func test_bad_numbers_are_a_data_error() -> void:
	var errors: Array[String] = []
	var d: Dictionary = ArcData.combat_tuning().duplicate(true)
	(d["force"] as Dictionary)["hungry"] = 9
	(d["force"] as Dictionary).erase("dash")
	CombatForce.load_numbers(d, errors)
	assert_eq(errors.size(), 2, str(errors))
	errors.clear()
	CombatForce.load_numbers(ArcData.combat_tuning(), errors)
	assert_eq(errors, [] as Array[String])


## Нож с земли — 2 шага, действие цело: поднял и бросил.
func test_knife_from_ground_costs_steps() -> void:
	_turn(2)
	var me: Vector2i = CombatGrid.noah(c)
	c["knives"] = [[me.x, me.y]]
	_do("cpick:%d,%d" % [me.x, me.y])
	assert_eq(int(WorldState.items["knives"]), 5)
	assert_eq(int(c["moves"]), CombatFatigue.noah_moves(c) - Combat.pick_steps(c))
	_throw()
	assert_eq(int(WorldState.items["knives"]), 4, "поднял и бросил")
	assert_eq(CombatForce.left(c), CombatForce.FULL)
