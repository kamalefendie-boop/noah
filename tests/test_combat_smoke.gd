extends GutTest
## Дым как обман (#644): удар из дыма, ложный след, кашель и незнакомые замахи.
const FIGHT: String = "test_fight_smoke"
const EAST: int = 0
const WEST: int = 4
const HERE: Vector2i = Vector2i(8, 18)
const FOE: Vector2i = Vector2i(12, 18)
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


## Ной на западе, враг g в четырёх клетках к востоку, смотрят друг на друга.
func _fight(extra: Dictionary = {}, more: Array = []) -> void:
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": [_foe("g", FOE, extra)] + more, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	for uid: String in c["units"]:  # прохожие из лагеря здесь ни к чему
		if Combat.unit_side(c, uid) == Combat.OURS:
			c["units"][uid]["out"] = "fled"
	assert_true(Combat.is_noah_turn())
	assert_true((c["units"]["g"]["seen"] as Dictionary).has(Combat.NOAH), "видел Ноя")


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


func _g() -> Dictionary:
	return c["units"]["g"]


# --- удар из дыма -------------------------------------------------------------------

func test_a_blow_out_of_the_smoke_finds_him_open() -> void:
	_fight({"armor": "light"})
	assert_eq(CombatStrikes.noah_blow(c, "g", FOE + Vector2i.LEFT), 0, "без дыма: готов, броня держит")
	Combat.area(c, "smoke", FOE, "g")
	assert_eq(CombatStrikes.noah_blow(c, "g", FOE + Vector2i.LEFT), 2, "прогноз знает о дыме")
	_do("cmove:%d,%d" % [FOE.x - 1, FOE.y])
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "unseen")
	_do("cstab:g")
	assert_eq(int(_g()["wounds"]), 2, "не видел, как подошёл")
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "", "удар выдал")


func test_his_own_turn_is_enough_to_look_round() -> void:
	_fight()
	Combat.area(c, "smoke", FOE, "g")
	_do("cmove:%d,%d" % [FOE.x - 1, FOE.y])
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "unseen")
	CombatAI.act(c, "g")
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "", "осмотрелся")
	assert_true(CombatDodge.is_asking(), "и бьёт того, кто рядом")


func test_leaving_the_smoke_in_plain_sight_gives_him_away() -> void:
	_fight()
	c["smoke"] = [[9, 18, 9]]
	CombatSmoke.watch(c)
	assert_true(_g().has("blinded"))
	_do("cmove:10,18")
	assert_false(_g().has("blinded"), "вышел из дыма за две клетки — увидели")
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "")


# --- ложный след --------------------------------------------------------------------

func test_he_goes_where_he_last_saw_noah_and_forgets() -> void:
	_fight()
	for y: int in range(14, 23):
		for x: int in [9, 10, 11]:
			c["smoke"].append([x, y, 9])
	CombatSmoke.watch(c)
	_do("cmove:%d,%d" % [HERE.x, HERE.y + 4])
	_g()["plan"] = {"way": "strike", "target": Combat.NOAH, "cell": [0, 0]}
	CombatAI.act(c, "g")
	assert_lte(Rules.dist(Combat.pos(c, "g"), HERE), 1, "пришёл на старое место")
	assert_false((_g()["seen"] as Dictionary).has(Combat.NOAH), "никого — потерял")


func test_an_archer_waits_for_the_smoke_to_clear() -> void:
	_fight({"ai": "ranged", "range": 8})
	Combat.area(c, "smoke", HERE + Vector2i(1, 0), "Ной")
	_g()["plan"] = {"way": "shoot", "target": Combat.NOAH, "cell": [0, 0]}
	CombatAI.act(c, "g")
	assert_eq(Combat.pos(c, "g"), FOE, "в дым не лезет")
	assert_eq(WorldState.noah_wounds, 0)
	assert_true((_g()["seen"] as Dictionary).has(Combat.NOAH), "но помнит, где видел")


func test_the_fight_does_not_go_quiet_while_smoke_hangs() -> void:
	_fight()
	Combat.no_quiet = false
	_g()["seen"] = {}
	c["smoke"] = [[20, 20, 9]]
	assert_false(CombatFatigue.maybe_quiet(c))
	c["smoke"] = []
	assert_true(CombatFatigue.maybe_quiet(c))


# --- слепит обоих -------------------------------------------------------------------

func test_no_rest_inside_but_a_better_one_behind() -> void:
	_fight()
	c["noah_force"] = 1
	c["smoke"] = [[HERE.x, HERE.y, 9]]
	assert_false(CombatForce.can_rest())
	assert_true(CombatForce.coughs())
	_do("crest")
	assert_eq(CombatForce.left(c), 1)
	c["smoke"] = [[HERE.x + 1, HERE.y, 9]]
	assert_true(CombatForce.can_rest())
	assert_eq(CombatForce.rest_gain(c), CombatForce.N["rest_unseen"], "за дымом не видят")


func test_in_smoke_every_swing_is_a_stranger() -> void:
	_fight()
	Head.combat_memory = {FIGHT: {CombatDodge.BLOWS: {CombatMemory.weapon_kind(c, "g"): 1}}}
	assert_eq(CombatDodge.cost(c, "g"), CombatForce.N["dodge_known"])
	c["smoke"] = [[HERE.x, HERE.y, 9]]
	assert_eq(CombatDodge.cost(c, "g"), CombatForce.N["dodge_new"])
	assert_false(CombatDodge.known(c, "g"), "и врага не откроет")


func test_save_remembers_who_lost_him() -> void:
	_fight()
	Combat.area(c, "smoke", FOE, "g")
	var back: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_true(back["units"]["g"]["blinded"])
	assert_eq(JSON.stringify(back["units"]["g"]), JSON.stringify(CombatSchema.unit(_g())))
