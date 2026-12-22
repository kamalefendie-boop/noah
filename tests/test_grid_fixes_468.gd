extends GutTest
## NO-468: поправки после боевой сетки 0,5 м (NO-460).


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")


## Четверть клетки павшего переживает сохранение целым числом: отпечаток мира тот же.
func test_fallen_subcell_survives_save_and_load() -> void:
	FallenState.of().bodies.append({"x": 3, "y": 36, "dir": 4, "subcell": 3, "knives": []})
	var before: String = WorldState.fingerprint()
	var saved: Variant = JSON.parse_string(JSON.stringify(WorldState.snapshot()))
	WorldState.restore(saved as Dictionary)
	var body: Dictionary = FallenState.of().bodies.back()
	assert_eq(typeof(body.subcell), TYPE_INT)
	assert_eq(WorldState.fingerprint(), before)


## Досягаемость — из данных арки, а не из кода: постановка на клетку её не меняет.
func test_reach_comes_from_arc_data() -> void:
	var c: Dictionary = WorldState.combat
	var data: Dictionary = {}
	for u: Dictionary in Combat.combats["goblin_ravine"]["units"]:
		data[str(u.id)] = int(u.get("reach", 1))
	for uid: String in Combat.unit_ids(c):
		assert_eq(CombatStrikes.reach(c, uid), data[uid], uid)
	var at := CombatGrid.noah(c)
	c.units["long"] = CombatSchema.unit({"name": "long", "reach": 2, "x": 0, "y": 0})
	c.units["short"] = CombatSchema.unit({"name": "short", "reach": 1, "x": 0, "y": 0})
	Combat.place_unit(c, "long", at + Vector2i.LEFT * 2)
	Combat.place_unit(c, "short", at + Vector2i.RIGHT * 2)
	assert_eq(CombatStrikes.reach(c, "long"), 2)
	assert_true(Combat.in_reach(c, "long", Combat.pos(c, "long"), Combat.NOAH))
	assert_false(Combat.in_reach(c, "short", Combat.pos(c, "short"), Combat.NOAH))


## Общие настройки боя не знают людей арки.
func test_shared_combat_tuning_has_no_person_codes() -> void:
	assert_false(ArcData.combat_tuning().has("arms"))


## Житель не в бою стоит в центре метровой клетки: заняты все четыре четверти.
func test_bystander_blocks_all_four_quarters() -> void:
	var c: Dictionary = WorldState.combat
	var resident: Dictionary = WorldState.npcs.patrol_1
	resident.out = ""
	resident.x = WorldState.noah_x + 2
	resident.y = WorldState.noah_y
	var base := WorldState.person_cell("patrol_1") * CombatGrid.DIVISIONS
	var occ: Array[Vector2i] = Combat.occupied(c, Combat.NOAH)
	for dy: int in CombatGrid.DIVISIONS:
		for dx: int in CombatGrid.DIVISIONS:
			assert_true(occ.has(base + Vector2i(dx, dy)), str(Vector2i(dx, dy)))


## Счёт убитых бойцом в этом бою переживает сохранение: от него зависит строка-цепочка «рубил всех».
func test_kill_count_survives_save_and_load() -> void:
	var c: Dictionary = WorldState.combat
	var uid: String = str(Combat.unit_ids(c)[0])
	(c["units"][uid] as Dictionary)["killed"] = 2
	var fp: String = WorldState.fingerprint()
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())) as Dictionary)
	var u: Dictionary = WorldState.combat["units"][uid]
	assert_eq(typeof(u.get("killed")), TYPE_INT)
	assert_eq(int(u.get("killed", 0)), 2)
	assert_eq(WorldState.fingerprint(), fp)


## Ненайденное убийство сохраняется без времени находки: отпечаток мира после загрузки тот же.
func test_unfound_murder_keeps_fingerprint() -> void:
	WorldState.murders.append({"who": "x", "x": 1, "y": 2, "step": WorldState.step, "killed": true,
			"witnesses": [], "found": false, "report_at": 0})
	var fp: String = WorldState.fingerprint()
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())) as Dictionary)
	assert_false((WorldState.murders[-1] as Dictionary).has("found_at"))
	assert_eq(WorldState.fingerprint(), fp)
