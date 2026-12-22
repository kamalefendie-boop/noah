extends GutTest
## Гоблины мужчин убивают, а женщин утаскивают живыми (концепт, «Гоблины»). Щит из мяса:
## наёмник хватает Ноя, когда решит, что сейчас умрёт (концепт, «Щит из мяса»).

const FIGHT: String = "test_fight"


func before_each() -> void:
	TestKit.reset()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.items["knives"] = 4
	WorldState.sneak = true
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}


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


func _woman(id: String, cell: Array, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = _human(id, cell, 0, {"ai": "civilian", "power": 0, "woman": true})
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int, zone: String = "camp") -> Dictionary:
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir  # в бой Ной входит с взглядом по последнему шагу
	Combat.combats[FIGHT] = {"label": "Тест", "zone": zone, "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func _u(id: String) -> Dictionary:
	return WorldState.combat["units"][id]


func test_goblin_goes_for_the_woman_not_the_man() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4), _human("man", [8, 17], 0), _woman("w", [8, 19])],
			Vector2i(20, 30), 4)
	_u("g")["seen"] = {"man": [8, 17], "w": [8, 19]}
	Combat.begin_turn(c)
	assert_eq(Combat.intent("g"), "abduct:w", "женщину — утащить")
	assert_eq(CombatAI._weak_target(c, "g", ["w"] as Array[String]), "", "женщин гоблины не бьют")


func test_goblin_grabs_and_drags_her_out_and_she_is_gone_from_the_world() -> void:
	WorldState.npcs["agnes"]["out"] = ""
	var c: Dictionary = _fight([_goblin("g", [8, 36], 0), _woman("w", [9, 36], {"npc": "agnes"})],
			Vector2i(20, 30), 4, "ravine_mouth")
	_u("g")["plan"] = {"way": "abduct", "target": "w", "cell": [0, 0]}
	CombatAI.act(c, "g")
	assert_eq(str(_u("w")["out"]), "carried", "схватил")
	assert_eq(str(_u("g")["carry"]), "w")
	for i: int in range(4):
		if str(_u("g")["out"]) != "":
			break
		CombatAI.act(c, "g")
	assert_eq(str(_u("g")["out"]), "fled", "утащил из места боя")
	assert_eq(str(_u("w")["out"]), "abducted")
	assert_eq(str(WorldState.npcs["agnes"]["out"]), "abducted", "в мире её больше нет")


func test_killing_the_carrier_frees_her() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4), _woman("w", [9, 18]), _human("m", [11, 18], 4)],
			Vector2i(20, 30), 4)
	_u("g")["plan"] = {"way": "abduct", "target": "w", "cell": [0, 0]}
	CombatAI.act(c, "g")
	assert_eq(str(_u("g")["carry"]), "w")
	assert_false(CombatStrikes.can_react(c, "g"), "руки заняты — вне очереди не бьёт")
	CombatStrikes.strike(c, "m", "g")
	CombatStrikes.strike(c, "m", "g")
	assert_eq(str(_u("g")["out"]), "dead")
	assert_eq(str(_u("w")["out"]), "", "вырвалась")
	assert_eq(Rules.dist(Vector2i(int(_u("w")["x"]), int(_u("w")["y"])), Vector2i(10, 18)) <= 1, true)


func test_merc_grabs_noah_when_he_thinks_he_is_about_to_die() -> void:
	# Не ранен, но на него идут двое: два удара — и конец.
	var c: Dictionary = _fight([_human("m", [10, 18], 0, {"traits": ["meat_shield"], "wounds": 1}),
			_goblin("x", [11, 18], 4), _goblin("y", [11, 19], 3)], Vector2i(9, 18), 0)
	_u("m")["seen"] = {"x": [11, 18], "y": [11, 19]}
	_u("x")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	_u("y")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	assert_true(CombatHolds._about_to_die(c, "m"))
	assert_true(CombatHolds.wants_grab(c, "m"), "решил, что сейчас умрёт, — хватает мальчишку")
	_u("y")["plan"] = {"way": "strike", "target": "noah", "cell": [0, 0]}
	assert_false(CombatHolds._about_to_die(c, "m"), "один удар его не добьёт")
	assert_false(CombatHolds.wants_grab(c, "m"))


func test_unseen_threat_does_not_scare() -> void:
	var c: Dictionary = _fight([_human("m", [10, 18], 0, {"traits": ["meat_shield"], "wounds": 2}),
			_goblin("x", [9, 19], 0)], Vector2i(9, 17), 0)
	_u("m")["seen"] = {}
	_u("x")["plan"] = {"way": "strike", "target": "m", "cell": [0, 0]}
	assert_false(CombatHolds._about_to_die(c, "m"), "о гоблине за спиной он не знает")


func test_being_dragged_off_is_not_dying() -> void:
	var c: Dictionary = _fight([_woman("w", [10, 18], {"traits": ["meat_shield"], "wounds": 2}),
			_goblin("x", [11, 18], 4)], Vector2i(9, 18), 0)
	_u("w")["seen"] = {"x": [11, 18]}
	_u("x")["plan"] = {"way": "abduct", "target": "w", "cell": [0, 0]}
	assert_false(CombatHolds._about_to_die(c, "w"), "гоблин её тащит, а не убивает")


func test_who_hides_behind_noah_in_camp_data() -> void:
	var npcs: Dictionary = ArcData.npcs()
	for code: String in ["sivy", "laska", "yon"]:
		assert_true((npcs[code].get("traits", []) as Array).has("meat_shield"), code)
	for code: String in ["horst", "shchuka", "hilda", "agnes"]:
		assert_false((npcs[code].get("traits", []) as Array).has("meat_shield"), code)
	assert_true(bool(npcs["yon"]["fighter"]), "Йон дерётся")
	assert_false(bool(npcs["laska"]["fighter"]), "Ласка не боец")


func test_nameless_humans_always_hide_behind_noah() -> void:
	_fight([_human("merc", [10, 18], 0), _goblin("g", [12, 18], 4)], Vector2i(9, 18), 0)
	assert_true((_u("merc")["traits"] as Array).has("meat_shield"), "безымянный наёмник — всегда")
	assert_false((_u("g")["traits"] as Array).has("meat_shield"), "гоблины — нет")


# --- значки союзников и хватка планом -----------------------------------------

func test_grab_is_planned_when_noah_is_already_next_to_him() -> void:
	var c: Dictionary = _fight([_human("m", [10, 18], 0, {"wounds": 2}), _goblin("x", [11, 18], 4)],
			Vector2i(9, 18), 0)
	_u("m")["seen"] = {"x": [11, 18]}
	_u("x")["seen"] = {"m": [10, 18]}
	Combat.begin_turn(c)
	assert_eq(Combat.intent("x"), "strike:m")
	assert_eq(Combat.intent("m"), "grab:noah", "Ной рядом уже в начале хода — план «схватит Ноя»")


func test_planned_grab_falls_back_when_noah_steps_away() -> void:
	var c: Dictionary = _fight([_human("m", [10, 18], 0, {"wounds": 2}), _goblin("x", [11, 18], 4)],
			Vector2i(9, 18), 0)
	_u("m")["seen"] = {"x": [11, 18]}
	_u("x")["seen"] = {"m": [10, 18]}
	Combat.begin_turn(c)
	WorldState.noah_x = 7
	CombatAI.act(c, "m")
	assert_eq(str(c["phase"]), "noah", "хватать некого — показ не встаёт")
	assert_gt(int(_u("x")["wounds"]), 0, "бьёт того, кто метит в него")


func test_ally_icons_show_only_plans_with_noah_unless_hovered() -> void:
	var c: Dictionary = _fight([_human("a", [10, 18], 0), _human("b", [10, 20], 0), _goblin("g", [14, 18], 4)],
			Vector2i(9, 18), 0)
	Combat.shown_for = CombatMemory._shown_key(c)
	Combat.shown = {"a": {"value": "strike:g", "seen": 1}, "b": {"value": "guard:g", "seen": 1},
			"g": {"value": "strike:noah", "seen": 1}, "e": {"value": "move", "seen": 1}}
	assert_eq(Combat.icon("a", false), "", "обычный план союзника — только при наведении")
	assert_ne(Combat.icon("a", true), "")
	assert_string_contains(Combat.icon("b", false), "прикроет Ноя")
	assert_ne(Combat.icon("g", false), "", "угроза Ною — всегда")
	assert_eq(Combat.icon("e", false), "", "план врага без Ноя — тоже только при наведении")
	assert_ne(Combat.icon("e", true), "")
	Combat.shown["a"] = {"value": "grab:noah", "seen": 1}
	assert_string_contains(Combat.icon("a", false), "схватит Ноя")
