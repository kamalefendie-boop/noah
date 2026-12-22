extends GutTest
## Аудит 14.12, боевая часть (#182): В3 — ширина полосы хватки не лежит в мире и в отпечатке;
## В4 — бой берёт скрытность и шум шага из senses.json, как мир.

const FIGHT: String = "audit_fight"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	TestKit.reset()


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 3, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _merc(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "side": "ours", "kind": "human", "cell": cell, "dir": dir,
			"armor": "none", "wounds_max": 3, "ai": "melee", "reach": 1, "power": 2}
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	assert_true(Combat.is_noah_turn())
	return WorldState.combat


func _grab() -> Dictionary:
	# Наёмник с одной раной лицом к гоблину, Ной за спиной: наёмник хватает Ноя.
	var m: Dictionary = _merc("m", [10, 18], 0, {"traits": ["meat_shield"], "wounds": 2})
	var c: Dictionary = _fight([_goblin("x", [11, 18], 4), m], Vector2i(9, 18), 0)
	(c["units"]["x"] as Dictionary)["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	c["phase"] = "others"
	Combat._run_others(c)
	assert_eq(str(c["phase"]), "grab", "хватка началась")
	return c


func test_v3_grab_band_is_not_stored_in_the_world() -> void:
	var c: Dictionary = _grab()
	assert_eq((c["grab"] as Dictionary).keys(), ["by"], "в мире — только кто держит")
	assert_almost_eq(Combat.grab_zone(), CombatHolds._grab_zone(c, "m"), 0.0001)
	var fp: String = WorldState.fingerprint()
	var zone: float = Combat.grab_zone()
	Head.stress = 30  # голова Ноя изменилась: стадия выше — полоса уже
	assert_lt(Combat.grab_zone(), zone, "ширина считается при показе из головы")
	assert_eq(WorldState.fingerprint(), fp, "отпечаток мира от головы не зависит")


func test_v3_old_save_with_band_width_loads_without_it() -> void:
	var c: Dictionary = _grab()
	var old: Dictionary = c.duplicate(true)
	(old["grab"] as Dictionary)["zone"] = 0.35  # сохранение до правки
	var restored: Dictionary = CombatSchema.combat(JSON.parse_string(JSON.stringify(old)))
	assert_eq((restored["grab"] as Dictionary).keys(), ["by"])


func test_v4_hidden_noah_in_combat_follows_senses() -> void:
	var c: Dictionary = _fight([_goblin("g", [11, 18], 4)], Vector2i(9, 18), 0)
	WorldState.hidden = true
	Senses.view["hidden"] = 1
	assert_false(Combat.sees(c, "g", Combat.NOAH), "спрятавшегося на двух клетках не видно")
	Senses.view["hidden"] = 2
	assert_true(Combat.sees(c, "g", Combat.NOAH), "senses.json → view.hidden — и в бою")


func test_v4_step_noise_in_combat_follows_senses() -> void:
	for loud: bool in [false, true]:
		WorldState.combat = {}
		var c: Dictionary = _fight([_goblin("g", [15, 18], 0)], Vector2i(9, 18), 0)
		WorldState.sneak = false
		var g: Dictionary = c["units"]["g"]
		g["plan"] = {}  # без цели — оборачивается на шум
		g["seen"] = {}
		Senses.noise["walk"] = 9 if loud else 0
		Senses.noise["floor"] = {}
		World.submit("cmove:10,18")
		World.step()
		assert_eq((g["seen"] as Dictionary).has(Combat.NOAH), loud,
				"шаг Ноя в бою шумит по senses.json (громко: %s)" % loud)
