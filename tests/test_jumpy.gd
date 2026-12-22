extends GutTest
## Шрам «Пуганый» (стадия «дрожь»): легче увернуться от хватки, затаившихся видно дальше;
## громкий шум рядом — в бою Ной теряет действие, в мире роняет то, что держит.

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	return WorldState.combat


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 2, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _human(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "side": "ours", "kind": "human", "cell": cell, "dir": dir,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	u.merge(extra, true)
	return u


func test_scar_comes_with_tremor() -> void:
	Head.stress = int((Development.stages[1] as Dictionary)["from"])
	Development._grant_scars()
	assert_true(Growth.has_scar("jumpy"))
	assert_eq(str(Growth.scar_list()[0]["name"]), "Пуганый")


func test_easier_to_slip_a_grab() -> void:
	var c: Dictionary = _fight([_human("m", [10, 18], 0), _goblin("x", [11, 18], 4)], Vector2i(9, 18), 0)
	var plain: float = CombatHolds._grab_zone(c, "m")
	Head.scars.append("jumpy")
	assert_almost_eq(CombatHolds._grab_zone(c, "m"), plain + Combat.GRAB_JUMPY, 0.001, "полоса хватки шире")


func test_spots_hidden_enemies_farther() -> void:
	_fight([_goblin("h", [12, 18], 4, {"hidden": true})], Vector2i(9, 18), 0)
	assert_false(Combat.noah_sees("h"), "затаившегося в трёх клетках не видно")
	assert_false(Combat.can_throw("h"), "и бросить не во что")
	Head.scars.append("jumpy")
	assert_true(Combat.noah_sees("h"), "Пуганый замечает")
	assert_true(Combat.can_throw("h"))


func test_hidden_enemy_shows_itself_when_it_moves() -> void:
	var c: Dictionary = _fight([_goblin("h", [14, 18], 4, {"hidden": true})], Vector2i(9, 18), 0)
	Combat.walk(c, "h", [Combat.pos(c, "h") + Vector2i.LEFT] as Array[Vector2i], 1)
	assert_true(Combat.noah_sees("h"), "сдвинулся — видно")


func test_heavy_blow_nearby_costs_noah_his_action() -> void:
	Head.scars.append("jumpy")
	var c: Dictionary = _fight([_human("axe", [10, 18], 0, {"weapon": "heavy"}), _goblin("g", [11, 18], 4, {"wounds_max": 5})],
			Vector2i(9, 18), 0)
	CombatStrikes.strike(c, "axe", "g")
	assert_true(bool(c["startled"]), "топор рядом — вздрогнул")
	Combat.begin_turn(c)
	assert_true(bool(c["acted"]), "действие этого хода потеряно")
	assert_eq(int(c["moves"]), CombatGrid.steps(Combat.NOAH_MOVES, c), "шаги остались")


func test_no_scar_no_startle() -> void:
	var c: Dictionary = _fight([_human("axe", [10, 18], 0, {"weapon": "heavy"}), _goblin("g", [11, 18], 4, {"wounds_max": 5})],
			Vector2i(9, 18), 0)
	CombatStrikes.strike(c, "axe", "g")
	assert_false(bool(c["startled"]))


func test_loud_noise_in_the_world_makes_him_drop_what_he_holds() -> void:
	Head.scars.append("jumpy")
	WorldState.npcs["yon"]["out"] = ""
	var yon: Vector2i = WorldState.person_cell("yon")
	WorldState.noah_x = yon.x + 1
	WorldState.noah_y = yon.y
	WorldState.items["hands"] = "bucket"
	Perception.make_noise(WorldState.noah_cell(), int(Senses.noise["run"]), false, true)
	assert_eq(str(WorldState.items["hands"]), "bucket", "свой шум не пугает")
	Rules.apply(Rules.compile_effects(["noise:yon,6"], "тест", [] as Array[String]))
	assert_eq(str(WorldState.items["hands"]), "", "уронил")
	assert_true(WorldState.ground.has([WorldState.noah_x, WorldState.noah_y, "bucket"]), "ведро на земле")
