extends GutTest
const Forecast = preload("res://scenes/battle_forecast.gd")
const Impact = preload("res://scenes/battle_impact.gd")
const FIGHT: String = "test_forecast"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	var units: Array = [
		{"id":"near", "name":"А", "kind":"goblin", "cell":[5,36], "dir":0, "armor":"light",
			"wounds_max":3, "ai":"melee", "reach":1, "cause":"goblin_blade", "power":1},
		{"id":"far", "name":"Б", "kind":"goblin", "cell":[2,37], "dir":0, "armor":"light",
			"wounds_max":2, "ai":"ranged", "range":6, "cause":"goblin_arrow", "power":1}]
	Combat.combats[FIGHT] = {"label":"Тест", "zone":"ravine", "attacker":"noah", "units":units,
			"round_steps":16, "ours":[] as Array[String], "on_win":[] as Array[Dictionary],
			"on_flee":[] as Array[Dictionary]}
	Combat.start(FIGHT)
	WorldState.combat.units.near.x = 7


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	TestKit.reset()


func test_move_matches_real_command_and_never_writes_world() -> void:
	var cell: Vector2i = Vector2i(8, 51)
	var fp: String = WorldState.fingerprint()
	var p: Array[Vector2i] = Forecast.routes()[cell]
	assert_eq(p, CombatNoah.path_for_noah(cell))
	var f: Dictionary = Forecast.movement(p)
	assert_eq(f["cost"], 3)
	assert_eq(f["left"], Combat.noah_cells_left() - 3)
	assert_eq(f["heading"], 2)
	assert_eq(f["blocked"], [Vector2i(3,49)])
	assert_true(f["cover"])
	assert_eq(fp, WorldState.fingerprint())
	# Ближний бьёт вслед, и ход стоит, пока Ной не ответит; дальше — тот же путь.
	for command: String in ["cmove:8,51", "cdodge:no", "cmove:8,51"]:
		World.submit(command)
		World.step()
	assert_eq(WorldState.noah_heading, f["heading"])
	assert_eq(Combat.noah_cells_left(), f["left"])
	assert_eq(CombatGrid.noah(), cell)


func test_only_known_visible_reactions_and_only_once() -> void:
	var cell: Vector2i = Vector2i(8, 51)
	var p: Array[Vector2i] = Forecast.routes()[cell]
	assert_eq(Forecast.movement(p)["risks"], {})
	assert_true(Forecast.turn_risks(cell).is_empty())
	Head.reactions_seen["light"] = 1
	assert_eq(Forecast.movement(p)["risks"], {Vector2i(7,48):Vector2i(8,48)})
	assert_eq(Forecast.turn_risks(cell), [Vector2i(7,48)])
	assert_true(Forecast.turn_risks(Vector2i(6,48)).is_empty())
	WorldState.noah_dir = 0
	assert_true(Forecast.turn_risks(cell).is_empty())
	assert_eq(Forecast.movement(p)["risks"], {})
	assert_true(Forecast.protected_from(cell).is_empty())
	WorldState.noah_dir = 4
	WorldState.combat["units"]["near"]["reacted"] = true
	assert_eq(Forecast.movement(p)["risks"], {})
	assert_true(Forecast.turn_risks(cell).is_empty())


func test_unseen_unit_does_not_give_away_its_cell() -> void:
	var at: Vector2i = Vector2i(5, 49)
	var u: Dictionary = WorldState.combat["units"]["far"]
	u["x"] = at.x
	assert_false(Forecast.routes().has(at))
	u["hidden"] = true
	WorldState.noah_dir = 0
	assert_true(Forecast.routes().has(at))
	assert_eq(Forecast.knife("far", "precise"), {})


func test_sneak_and_slip_limit_preview() -> void:
	WorldState.sneak = true
	var c: Dictionary = WorldState.combat
	c["oil"] = [[8,49,2]]
	var f: Dictionary = Forecast.movement(Forecast.routes()[Vector2i(8,50)])
	assert_eq(f["cost"], CombatNoah.noah_step_cost())
	assert_eq(f["left"], 0)
	assert_true(f["oil"])
	assert_eq(f["steps"], [Vector2i(8,49)])


func test_knife_forecast_matches_the_throw() -> void:
	var unit: Dictionary = WorldState.combat["units"]["far"]
	assert_eq(Forecast.knife("far","body"), {"wounds": 0, "killed": false, "lost": true, "open": false}, "лёгкая броня, готов — только собьёт удар")
	assert_eq(Forecast.knife("far","precise"), {"wounds": 0, "killed": false, "lost": false, "open": true})
	unit["armor"] = "none"
	var forecast: Dictionary = Forecast.knife("far","body")
	assert_eq(forecast, {"wounds": 1, "killed": false, "lost": true, "open": false})
	WorldState.combat["units"]["near"]["reacted"] = true
	World.submit("cthrow:far,body,auto")
	World.step()
	assert_eq([unit["wounds"], unit["lost"]], [forecast["wounds"], 1])
	unit["open"] = "pushed"
	WorldState.combat["acted"] = false
	assert_true(Forecast.knife("far","body")["killed"])


func test_outcomes() -> void:
	assert_eq(Impact.outcome("мимо"), "miss")
	assert_eq(Impact.outcome("броня"), "armor")
	assert_eq(Impact.outcome("отскочил"), "armor")
	assert_eq(Impact.outcome("убит"), "death")
	assert_eq(Impact.outcome(""), "")


func test_turn_warning_precedes_real_reaction() -> void:
	Head.reactions_seen["light"] = 1
	var before: int = WorldState.noah_wounds
	assert_false(Forecast.turn_risks(Vector2i(8,51)).is_empty())
	World.submit("cface:2")
	World.step()
	if CombatDodge.is_asking():  # сбоку: можно и увернуться (#679)
		World.submit("cdodge:no")
		World.step()
	assert_gt(WorldState.noah_wounds, before)
	assert_true(WorldState.combat["units"]["near"]["reacted"])


func test_zone_entry_is_different_from_leaving_a_threatened_cell() -> void:
	var near: Dictionary = WorldState.combat["units"]["near"]
	near["x"] = 5
	near["reach"] = 2
	Head.reactions_seen["reach"] = 1
	var entry: Vector2i = Vector2i(7,48)
	var path: Array[Vector2i] = [entry, Vector2i(6,48)]
	assert_eq(Forecast.movement(path)["risks"], {Vector2i(5,48):entry})
	near["lost"] = 1
	assert_eq(Forecast.movement(path)["risks"], {})


func test_cover_never_promises_protection_from_close_archer() -> void:
	var cover: Vector2i = Vector2i(8,51)
	var archer: Dictionary = WorldState.combat["units"]["far"]
	archer["x"] = 5
	archer["y"] = 49
	WorldState.combat["units"]["near"]["x"] = 3  # не на пути стрелы: тело — тоже укрытие (#707)
	assert_true(Combat.noah_sees("far"))
	assert_true(Forecast.protected_from(cover).is_empty())
	assert_true(Forecast.protected_from(CombatGrid.noah()).is_empty())


func test_stab_distinguishes_armor_wound_and_final_blow() -> void:
	var unit: Dictionary = WorldState.combat.units.near
	unit.armor_front = false
	unit.armor = "plate"
	assert_true(Hud.attack_plan("near", "body", "knife", false).text.contains("не пробьёт"))
	unit.armor = "none"
	assert_true(Hud.attack_plan("near", "body", "knife", false).text.contains("рана"))
	unit.wounds = int(unit.wounds_max) - 1
	assert_true(Hud.attack_plan("near", "body", "knife", false).text.contains("смертельно"))
	World.submit("cstab:near")
	World.step()
	assert_eq(unit.out, "dead")
