extends GutTest
## Усталость от ударов, а не от беготни; кого не догнали, того бросают; стрела — в первого на пути (#707).

const BattleForecast = preload("res://scenes/battle_forecast.gd")
const FIGHT: String = "test_fight_arrows"
const EAST: int = 0
const WEST: int = 4
const HERE: Vector2i = Vector2i(9, 18)
const ARCHER: Vector2i = Vector2i(14, 18)
const MIDDLE: Vector2i = Vector2i(11, 18)
var c: Dictionary


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Combat.no_quiet = false
	Combat.combats.erase(FIGHT)
	TestKit.reset()


func _unit(id: String, cell: Vector2i, extra: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"id": id, "name": id, "kind": "goblin", "wounds_max": 3, "armor": "none", "ai": "melee",
			"cause": "goblin_blade", "side": "enemy", "cell": [cell.x, cell.y], "dir": WEST}
	out.merge(extra, true)
	return out


func _bow(cell: Vector2i = ARCHER) -> Dictionary:
	return _unit("bow", cell, {"ai": "ranged", "range": 6, "cause": "goblin_arrow"})


func _fight(units: Array) -> void:
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": units, "ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	for uid: String in Combat.unit_ids(c):
		(c["units"][uid]["seen"] as Dictionary)[Combat.NOAH] = [HERE.x, HERE.y]


## Начало хода заново: планы — по нынешней расстановке.
func _plan() -> void:
	Combat.begin_turn(c)


func _act(uid: String) -> void:
	Combat.actor = uid
	CombatAI.act(c, uid)
	Combat.actor = ""


# --- усталость --------------------------------------------------------------------

func test_running_around_does_not_tire_him_but_blows_and_wounds_do() -> void:
	_fight([_unit("far", Vector2i(20, 18)), _unit("near", Vector2i(11, 21), {"dir": EAST}), _unit("hurt", Vector2i(16, 20)),
			_unit("ally", Vector2i(12, 21), {"side": "ours", "wounds_max": 6})])
	_plan()
	assert_eq(c["units"]["near"]["plan"]["target"], "ally", "бьёт того, кто рядом")
	_act("far")
	assert_ne(Combat.pos(c, "far"), Vector2i(20, 18), "подошёл")
	_act("near")
	CombatStrikes._wound(c, "hurt", 1, "")
	CombatFatigue.tire(c)
	var gain: int = int(ArcData.fatigue_data()["gain"]["normal"])
	assert_eq([int(c["units"]["far"]["tired"]), int(c["units"]["near"]["tired"]), int(c["units"]["hurt"]["tired"])], [0, gain, gain])


# --- не достал ----------------------------------------------------------------------

func test_he_gives_up_on_noah_only_for_someone_else() -> void:
	_fight([_unit("g", Vector2i(16, 18)), _unit("ally", Vector2i(17, 20), {"side": "ours", "dir": EAST})])
	var u: Dictionary = c["units"]["g"]
	(u["seen"] as Dictionary)["ally"] = [17, 20]
	c["avengers"] = ["g"]
	_plan()
	assert_eq(u["plan"]["target"], Combat.NOAH, "видел, как Ной режет своих, — бьёт его первым")
	u["away"] = CombatAI.GIVE_UP
	_plan()
	assert_eq(u["plan"]["target"], "ally", "не догнал — берётся за другого")
	assert_eq(int(Combat.normalize(c)["units"]["g"]["away"]), CombatAI.GIVE_UP, "сохранение помнит")
	c["units"]["ally"]["out"] = "dead"
	_plan()
	assert_eq(u["plan"]["target"], Combat.NOAH, "кроме Ноя никого — гонится дальше")


func test_empty_turns_are_counted_and_a_blow_clears_them() -> void:
	_fight([_unit("g", Vector2i(17, 18))])
	var u: Dictionary = c["units"]["g"]
	_plan()
	_act("g")
	assert_eq(int(u.get("away", 0)), 1)
	u["x"] = 10
	_plan()
	_act("g")
	assert_false(u.has("away"), "ударил — счёт заново")


# --- стрела -------------------------------------------------------------------------

func test_the_arrow_takes_the_first_on_its_way() -> void:
	_fight([_bow(), _unit("g", Vector2i(12, 21))])
	_plan()
	assert_true(bool(c["units"]["bow"]["plan"].get("aimed", false)), "Ной на мушке, путь чист")
	c["units"]["g"]["x"] = MIDDLE.x  # после того как лучник прицелился
	c["units"]["g"]["y"] = MIDDLE.y
	assert_eq(BattleForecast.shot_taker("bow", HERE), "g", "прогноз говорит то же")
	assert_eq(BattleForecast.protected_from(HERE), [ARCHER] as Array[Vector2i])
	_act("bow")
	assert_eq([WorldState.noah_wounds, int(c["units"]["g"]["wounds"]) > 0], [0, true], "стрела — в своего")
	assert_eq([str(c["units"]["g"]["hurt_by"]), str(c["units"]["g"]["grudge"])], ["", ""], "за это не мстят")


func test_over_a_fallen_one_the_arrow_flies_on() -> void:
	_fight([_bow(), _unit("g", MIDDLE)])
	c["units"]["g"]["down"] = 1
	assert_eq(CombatStrikes.in_the_way(c, "bow", Combat.NOAH, ARCHER, HERE), "")
	c["units"]["g"]["down"] = 0
	assert_eq(CombatStrikes.in_the_way(c, "bow", Combat.NOAH, ARCHER, HERE), "g")


## Свой на пути с самого начала — стрелок это видит: ищет чистое место, а сквозь своего не стреляет.
func test_an_archer_does_not_aim_through_his_own() -> void:
	_fight([_bow(), _unit("g", MIDDLE)])
	_plan()
	assert_false(bool(c["units"]["bow"]["plan"].get("aimed", false)))
	_act("bow")
	assert_eq(int(c["units"]["g"]["wounds"]), 0)
	assert_ne(Combat.pos(c, "bow"), ARCHER, "перебежал")
	assert_eq(WorldState.noah_wounds, 0, "перебежал — в этот ход только целится")
	_plan()
	_act("bow")
	assert_gt(WorldState.noah_wounds, 0, "Ной не ушёл с линии — получил")


func test_noah_can_take_an_arrow_meant_for_another() -> void:
	_fight([_bow(), _unit("ally", Vector2i(8, 18), {"side": "ours", "dir": EAST})])
	assert_eq(CombatStrikes.in_the_way(c, "bow", "ally", ARCHER, Vector2i(8, 18)), Combat.NOAH)
	Combat.actor = "bow"
	CombatStrikes.strike(c, "bow", "ally")
	assert_gt(WorldState.noah_wounds, 0)
	assert_eq(int(c["units"]["ally"]["wounds"]), 0)
