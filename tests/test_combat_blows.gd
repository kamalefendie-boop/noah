extends GutTest
## Привычки врагов (#645): копьё вплотную не бьёт, у сильных свои удары, тяжёлый замах видно всегда.
const FIGHT: String = "test_fight_blows"
const EAST: int = 0
const WEST: int = 4
const HERE: Vector2i = Vector2i(9, 18)
var c: Dictionary


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func _foe(id: String, cell: Vector2i, extra: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"id": id, "name": id, "kind": "goblin", "wounds_max": 4, "armor": "none", "ai": "melee",
			"cause": "goblin_arrow", "side": "enemy", "cell": [cell.x, cell.y], "dir": WEST}
	out.merge(extra, true)
	return out


## Ной лицом на восток, перед ним враги; прохожих из лагеря нет.
func _fight(units: Array) -> void:
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": units, "ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	for uid: String in c["units"]:
		if Combat.unit_side(c, uid) == Combat.OURS:
			c["units"][uid]["out"] = "fled"
	assert_true(Combat.is_noah_turn())


# --- копьё --------------------------------------------------------------------------

func test_a_spear_has_no_room_up_close() -> void:
	_fight([_foe("s", Vector2i(10, 18), {"reach": 2, "style": "keep_distance"})])
	assert_false(Combat.in_reach(c, "s", Vector2i(10, 18), Combat.NOAH), "вплотную — нет")
	assert_true(Combat.in_reach(c, "s", Vector2i(11, 18), Combat.NOAH), "за две клетки — да")
	assert_false(CombatStrikes.threatens(c, "s", Combat.NOAH), "и отойти от него можно даром")
	CombatAI.act(c, "s")
	assert_eq(Rules.dist(Combat.pos(c, "s"), HERE), 2, "пятится, чтобы ударить")


func test_a_cornered_spear_only_stands_there() -> void:
	_fight([_foe("s", Vector2i(10, 18), {"reach": 2, "style": "keep_distance", "moves": 0})])
	CombatAI.act(c, "s")
	assert_eq(WorldState.noah_wounds, 0)
	assert_false(CombatDodge.is_asking(), "отступить некуда — не бьёт")


# --- свои удары -----------------------------------------------------------------------

func test_a_sweep_takes_the_neighbours_and_a_lunge_the_one_behind() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy", "blows": ["sweep"]})])
	assert_eq(CombatBlows.swing(c, "a", HERE).size(), 3)
	c["units"]["a"]["blows"] = ["lunge"]
	assert_eq(CombatBlows.swing(c, "a", HERE), [HERE, HERE + Vector2i.LEFT] as Array[Vector2i])


func test_the_sweep_does_not_spare_his_own() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy", "blows": ["sweep"]}), _foe("g", Vector2i(9, 17))])
	c["noah_force"] = 0
	CombatStrikes.strike(c, "a", Combat.NOAH)
	assert_gt(int(c["units"]["g"]["wounds"]), 0, "сосед Ноя под тем же замахом")
	assert_eq(str(c["units"]["g"]["grudge"]), "", "но на своего не злится")


func test_an_ordinary_heavy_blow_takes_one() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy"}), _foe("g", Vector2i(9, 17))])
	c["noah_force"] = 0
	CombatStrikes.strike(c, "a", Combat.NOAH)
	assert_eq(int(c["units"]["g"]["wounds"]), 0)


func test_each_blow_is_learned_on_its_own() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy", "blows": ["sweep"]})])
	CombatDodge.learn(c, "a", true)
	assert_eq(CombatDodge.cost(c, "a"), CombatForce.N["dodge_known"], "этот знает")
	c["units"]["a"]["blows"] = ["lunge"]
	assert_eq(CombatDodge.cost(c, "a"), CombatForce.N["dodge_new"], "а этот — новый")


func test_the_blow_is_the_same_all_turn_and_after_load() -> void:
	_fight([_foe("a", Vector2i(10, 18), {"weapon": "heavy", "blows": ["sweep", "lunge"]})])
	var blow: String = CombatBlows.own(c, "a")
	assert_eq(CombatBlows.own(CombatSchema.combat(JSON.parse_string(JSON.stringify(c))), "a"), blow)
	var met: Dictionary = {}
	for i: int in 20:
		c["start_fp"] = "fp%d" % i
		met[CombatBlows.own(c, "a")] = true
	assert_eq(met.size(), 2, "со временем — оба")


# --- видно до удара -----------------------------------------------------------------------

func test_a_heavy_swing_shows_without_memory() -> void:
	_fight([_foe("a", Vector2i(12, 18), {"weapon": "heavy"}), _foe("g", Vector2i(12, 20))])
	for uid: String in ["a", "g"]:
		c["units"][uid]["plan"] = {"way": "strike", "target": Combat.NOAH, "cell": [0, 0]}
	CombatMemory.compute_shown(c)
	assert_eq(Combat.icon("a", false), CombatMemory.intent_label("swing"), "тяжёлый — всегда")
	assert_eq(Combat.icon("g", false), "", "быстрый — только знакомый")


func test_unknown_blow_is_a_data_error() -> void:
	var errors: Array[String] = []
	CombatBlows.check(["sweep", "kick"], "кто-то", errors)
	assert_eq(errors.size(), 1)
