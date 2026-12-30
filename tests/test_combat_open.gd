extends GutTest
## «Открыт» и таблица ран (#639): оружие × броня × готов или открыт, и каждая причина открыться.

const FIGHT: String = "test_fight_open"
const EAST: int = 0
const WEST: int = 4


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: String in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _unit(id: String, x: int, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": [x, 18], "dir": dir, "armor": "none",
			"wounds_max": 9, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


## Ной на (9,18) смотрит на восток, рядом на (10,18) — «g», за ним на (11,18) — «m» из своих.
func _fight(g_dir: int, armor: String = "none", weapon: String = "light") -> Dictionary:
	WorldState.noah_x = 9
	WorldState.noah_y = 18
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.combats[FIGHT] = {"label": "", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": [_unit("g", 10, g_dir, {"armor": armor}), _unit("m", 11, WEST, {"side": "ours", "kind": "human", "weapon": weapon})],
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return WorldState.combat


func _again() -> void:
	after_each()
	before_each()


func test_every_cell_of_the_table_is_what_the_strike_does() -> void:
	for weapon: String in CombatOpen.WEAPONS:
		for armor: String in CombatOpen.ARMORS:
			for open: bool in [false, true]:
				# «m» бьёт с востока: гоблин лицом к нему — готов, спиной — открыт.
				var c: Dictionary = _fight(WEST if open else EAST, armor, weapon)
				var told: int = CombatStrikes.would_wound(c, "m", "g")
				CombatStrikes.strike(c, "m", "g")
				var what: String = "%s по %s, %s" % [weapon, armor, "открыт" if open else "готов"]
				assert_eq(told, CombatOpen.wounds(weapon, armor, open), what)
				assert_eq(int(c["units"]["g"]["wounds"]), told, "прогноз и удар: " + what)
				_again()


## Очень сильный (damage; #732): ран вдвое больше, чем в таблице. Драка до первой раны не калечит.
func test_a_very_strong_one_wounds_twice() -> void:
	for armor: String in CombatOpen.ARMORS:
		for open: bool in [false, true]:
			var c: Dictionary = _fight(WEST if open else EAST, armor, "heavy")
			c["units"]["m"]["damage"] = 2
			assert_eq(CombatStrikes.would_wound(c, "m", "g"), 2 * CombatOpen.wounds("heavy", armor, open), "%s %s" % [armor, open])
			CombatStrikes.strike(c, "m", "g")
			assert_eq(int(c["units"]["g"]["wounds"]), 2 * CombatOpen.wounds("heavy", armor, open))
			c["until_wound"] = true
			assert_eq(CombatStrikes.would_wound(c, "m", "g"), CombatOpen.wounds("heavy", armor, open), "драка в лагере")
			assert_eq(int(CombatSchema.unit(c["units"]["m"])["damage"]), 2, "переживает сохранение")
			assert_false(CombatSchema.unit(c["units"]["g"]).has("damage"), "у обычного ключа нет: отпечатки прежние")
			_again()
	var errors: Array[String] = []
	for bad: Variant in [0, 4, 1.5, "2"]:
		CombatStrikes.check_damage({"damage": bad}, "x", errors)
	CombatStrikes.check_damage({}, "x", errors)
	CombatStrikes.check_damage({"damage": 2.0}, "x", errors)
	assert_eq(errors.size(), 4)


func test_noah_knife_uses_the_same_table() -> void:
	for armor: String in CombatOpen.ARMORS:
		for open: bool in [false, true]:
			var c: Dictionary = _fight(EAST if open else WEST, armor)
			assert_eq(CombatStrikes.noah_blow(c, "g"), CombatOpen.wounds("light", armor, open), "%s %s" % [armor, open])
			_again()


func test_side_is_ready_when_he_knows_and_open_when_he_does_not() -> void:
	var c: Dictionary = _fight(2)  # лицом на юг: Ной сбоку
	c["units"]["g"]["seen"] = {}
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "unseen", "не знал, что Ной здесь")
	c["units"]["g"]["seen"][Combat.NOAH] = [9, 18]
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "", "знает — сбоку закрылся")


func test_every_reason() -> void:
	var c: Dictionary = _fight(EAST)
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "back")
	assert_eq(CombatOpen.why(c, "g", "m"), "", "тому, кто перед ним, — готов")
	_again()
	c = _fight(WEST)
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "")
	c["units"]["g"]["down"] = 1
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "down")
	c["units"]["g"]["down"] = 0
	c["units"]["g"]["tired"] = int(ArcData.fatigue_data()["winded"])
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "", "запыхался — ещё закрывается")
	c["units"]["g"]["tired"] = int(ArcData.fatigue_data()["spent"])
	assert_eq(CombatOpen.why(c, "g", Combat.NOAH), "spent")


func test_exposed_until_his_next_turn_does_not_react_and_survives_saving() -> void:
	var c: Dictionary = _fight(WEST)
	assert_true(CombatStrikes.can_react(c, "g"))
	CombatOpen.expose(c, "g", "pushed")
	assert_eq(CombatOpen.state(c, "g"), "pushed")
	assert_false(CombatStrikes.can_react(c, "g"), "открытый вслед не бьёт")
	assert_eq(str(CombatSchema.unit(c["units"]["g"])["open"]), "pushed")
	Combat._act_shown(c, "g")
	assert_eq(CombatOpen.state(c, "g"), "", "свой ход — снова в стойке")
	assert_false(CombatSchema.unit(c["units"]["g"]).has("open"))


func test_noah_is_open_from_behind_and_when_spent_only() -> void:
	var c: Dictionary = _fight(WEST)
	assert_eq(CombatOpen.why(c, Combat.NOAH, "g"), "", "лицом")
	WorldState.noah_heading = 6
	assert_eq(CombatOpen.why(c, Combat.NOAH, "g"), "", "сбоку")
	WorldState.noah_heading = WEST
	assert_eq(CombatOpen.why(c, Combat.NOAH, "g"), "back")
	assert_eq(CombatStrikes.would_wound(c, "g", Combat.NOAH), Combat.NOAH_WOUNDS_MAX / Combat.WOUND_HALVES, "по открытому — насмерть")
	WorldState.noah_heading = EAST
	c["noah_force"] = 0
	assert_eq(CombatOpen.why(c, Combat.NOAH, "g"), "spent")


func test_bad_table_is_a_data_error() -> void:
	var errors: Array[String] = []
	var good: Dictionary = ArcData.combat_tuning()
	CombatOpen.load_table({"wounds": {"light": {"none": [2, 1]}}}, errors)
	assert_eq(errors.size(), CombatOpen.ROWS.size() * CombatOpen.ARMORS.size())
	errors.clear()
	CombatOpen.load_table(good, errors)
	assert_eq(errors, [] as Array[String])
