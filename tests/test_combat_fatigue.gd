extends GutTest
## Бой: усталость, бой затихает, Ной нападает первым (решено автором 13 декабря 2026; «Летопись»,
## раздел 15 — «Усталость», «Стык с миром»). Числа — fatigue.json.

const FIGHT: String = "test_fight_fatigue"
const RAVINE: String = "goblin_ravine"


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true  # синтетические бои с незамеченным Ноем проверяют усталость, не затишье
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_fed_at = WorldState.step
	WorldState.noah_woke_at = WorldState.step
	WorldState.items["knives"] = 4


func after_each() -> void:
	Combat.combats.erase(FIGHT)
	WorldState.combat = {}
	WorldState.quiet_combat = {}


func _goblin(id: String, cell: Array, dir: int, extra: Dictionary = {}) -> Dictionary:
	var u: Dictionary = {"id": id, "name": id, "kind": "goblin", "cell": cell, "dir": dir, "armor": "none",
			"wounds_max": 6, "ai": "melee", "reach": 1, "cause": "goblin_blade", "power": 1}
	u.merge(extra, true)
	return u


func _fight(units: Array, noah: Vector2i, noah_dir: int) -> Dictionary:
	for n: Variant in WorldState.npcs:
		WorldState.npcs[n]["out"] = "gone"
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = noah_dir
	WorldState.noah_heading = noah_dir
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "units": units,
			"ours": [] as Array[String], "on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.combats[FIGHT]["subdivision"] = 1  # Сценарий задан в метровых клетках старого боя.
	Combat.start(FIGHT)
	return WorldState.combat


func _free_next(at: Vector2i) -> Vector2i:
	for d: Vector2i in WorldState.DIRS:
		if Grid.is_walkable(at + d):
			return at + d
	return at


## С какого хода боец на ступени: в начале хода k за плечами k-1 раундов работы.
func _turn_of(gain: int, threshold: int) -> int:
	var k: int = 1
	while (k - 1) * gain < threshold:
		k += 1
	return k


func _check_tuning() -> void:
	var f: Dictionary = ArcData.fatigue_data()
	assert_false(f.is_empty(), "fatigue.json есть")
	var g: Dictionary = f["gain"]
	var w: int = int(f["winded"])
	var sp: int = int(f["spent"])
	assert_eq([_turn_of(int(g["normal"]), w), _turn_of(int(g["normal"]), sp)], [3, 5], "обычный — к 3-му и 5-му")
	assert_eq([_turn_of(int(g["tough"]), w), _turn_of(int(g["tough"]), sp)], [5, 8], "двужильный — к 5-му и 8-му")
	var noah: int = int(g[str(f["noah_stamina"])])
	assert_eq([_turn_of(noah, w), _turn_of(noah, sp)], [2, 4], "Ной — ко 2-му и 4-му")


func test_tuning_in_both_arcs() -> void:
	_check_tuning()
	TestKit.reset(12345, true)
	_check_tuning()


func test_rest_does_not_tire_and_work_does() -> void:
	# Гоблин смотрит в сторону и Ноя не видит: стоит весь ход — не устаёт. Ной стоит — тоже.
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4)], Vector2i(14, 18), 4)
	assert_true(Combat.is_noah_turn())
	var to: Vector2i = _free_next(Vector2i(14, 18))
	World.submit("cend")
	TestKit.steps(20)
	assert_eq(int(c["units"]["g"]["tired"]), 0, "стоял — не устал")
	assert_eq(int(c["noah_tired"]), 0, "Ной стоял — не устал")
	# Ной шагнул — устал на прибавку своей выносливости.
	assert_true(Combat.is_noah_turn())
	World.submit("cmove:%d,%d" % [to.x, to.y])
	World.submit("cend")
	TestKit.steps(20)
	var f: Dictionary = ArcData.fatigue_data()
	var gain: int = int((f["gain"] as Dictionary)[str(f["noah_stamina"])])
	assert_eq(int(c["noah_tired"]), gain, "шагнул — устал")


func test_hungry_noah_tires_faster() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 4)], Vector2i(14, 18), 4)
	WorldState.noah_fed_at = WorldState.step - Body.hunger_steps() - 1
	var to: Vector2i = _free_next(Vector2i(14, 18))
	World.submit("cmove:%d,%d" % [to.x, to.y])
	World.submit("cend")
	TestKit.steps(20)
	var f: Dictionary = ArcData.fatigue_data()
	var gain: int = int((f["gain"] as Dictionary)[str(f["noah_stamina"])]) + int(f["noah_body_extra"])
	assert_eq(int(c["noah_tired"]), gain, "голоден — прибавка больше")


func test_winded_still_closes_from_the_front() -> void:
	# Гоблин в лёгкой броне лицом к Ною и видит его: свежий — нож не берёт.
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"armor": "light"})], Vector2i(11, 18), 4)
	World.submit("cstab:g")
	World.step()
	assert_eq(int(c["units"]["g"]["wounds"]), 0, "свежий спереди закрылся")
	WorldState.combat = {}
	c = _fight([_goblin("g", [10, 18], 0, {"armor": "light", "tired": int(ArcData.fatigue_data()["winded"])})],
			Vector2i(11, 18), 4)
	assert_eq(Combat.tier_word("g"), "запыхался")
	World.submit("cstab:g")
	World.step()
	assert_eq(int(c["units"]["g"]["wounds"]), 0, "запыхался — ещё закрывается, открыт только выдохшийся (#639)")


func test_winded_plate_still_holds() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"armor": "plate", "tired": int(ArcData.fatigue_data()["winded"])})],
			Vector2i(11, 18), 4)
	World.submit("cstab:g")
	World.step()
	assert_eq(int(c["units"]["g"]["wounds"]), 0, "латы держат, как прежде")
	assert_eq(int(c["units"]["g"]["down"]), 0, "запыхался — не падает")


func test_spent_is_open_and_falls_from_any_blow() -> void:
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"armor": "plate", "tired": int(ArcData.fatigue_data()["spent"])})],
			Vector2i(11, 18), 4)
	assert_eq(Combat.tier_word("g"), "выдохся")
	World.submit("cstab:g")
	World.step()
	assert_eq(int(c["units"]["g"]["wounds"]), 1, "выдохся — открыт, и в латах рана")
	assert_eq(int(c["units"]["g"]["down"]), 1, "и упал")


func test_spent_moves_less_and_does_not_strike_out_of_turn() -> void:
	var spent: int = int(ArcData.fatigue_data()["spent"])
	var c: Dictionary = _fight([_goblin("g", [10, 18], 0, {"reach": 2, "tired": spent})], Vector2i(14, 18), 4)
	assert_eq(CombatFatigue.moves(c, "g"), maxi(1, Combat.UNIT_MOVES - int(ArcData.fatigue_data()["spent_moves"])))
	assert_false(CombatStrikes.can_react(c, "g"), "вне очереди не бьёт")
	assert_false(CombatStrikes._has_zone(c, "g"), "зону удара не держит")


func test_two_light_armored_fighters_end_with_a_wound() -> void:
	# Двое в лёгкой броне с лёгким оружием лицом к лицу: свежие закрываются, но устают — бой кончается раной.
	var c: Dictionary = _fight([
		_goblin("a", [10, 18], 0, {"armor": "light", "side": "enemy"}),
		_goblin("b", [11, 18], 4, {"armor": "light", "side": "ours", "kind": "human"}),
	], Vector2i(30, 30), 0)
	var ok: bool = false
	for _t: int in range(12):
		if not Combat.is_active():
			break
		if Combat.is_noah_turn():
			World.submit("cend")
		TestKit.steps(20)
		if int(c["units"]["a"]["wounds"]) > 0 or int(c["units"]["b"]["wounds"]) > 0:
			ok = true
			break
	assert_true(ok, "рана за конечное число ходов")


# --- бой затихает; «Напасть» ------------------------------------------------------

func _ravine(noah: Vector2i, dir: int) -> void:
	Combat.no_quiet = false
	WorldState.noah_x = noah.x
	WorldState.noah_y = noah.y
	WorldState.noah_dir = dir
	WorldState.noah_heading = dir


func test_quiet_fighter_hears_running_in_bush_beyond_walk_range() -> void:
	_ravine(Vector2i(6,36), 4)
	Combat.start(RAVINE)
	var cell := WorldState.noah_cell()
	Grid._bushes[cell] = true
	var watcher: Dictionary = WorldState.quiet_combat.units.g_cutter
	Combat.place_unit(WorldState.quiet_combat, "g_cutter", CombatGrid.from_world(Vector2i(1, 36), WorldState.quiet_combat))
	CombatFatigue.hear_bush(cell, Senses.step_noise("walk",cell))
	assert_false(watcher.seen.has(Combat.NOAH))
	CombatFatigue.hear_bush(cell, Senses.step_noise("run",cell))
	assert_eq(watcher.seen.get(Combat.NOAH), [8,48])
	assert_false(Combat.sees(WorldState.quiet_combat,"g_cutter",Combat.NOAH))
	Grid._bushes.erase(cell)


func test_unnoticed_fight_goes_quiet_and_wakes_when_seen() -> void:
	_ravine(Vector2i(6, 36), 4)  # разведка сидит лицом вглубь оврага — вошедшего тихо не видит
	Combat.start(RAVINE)
	assert_false(Combat.is_active(), "никто не заметил — пошагового режима нет")
	assert_false(WorldState.quiet_combat.is_empty(), "бой ждёт в мире")
	assert_eq(str(WorldState.quiet_combat["phase"]), "quiet")
	var fp: String = WorldState.fingerprint()
	assert_true(WorldState.snapshot().has("quiet_combat"), "затихший бой — часть мира")
	WorldState.restore(WorldState.snapshot())
	assert_eq(WorldState.fingerprint(), fp, "переживает снимок")
	# Резчик обернулся и увидел Ноя издали: бой снова, первыми ходят враги.
	WorldState.quiet_combat["units"]["g_cutter"]["x"] = 4
	WorldState.quiet_combat["units"]["g_cutter"]["y"] = 48
	WorldState.quiet_combat["units"]["g_cutter"]["dir"] = 0
	WorldState.noah_x = 10
	WorldState.noah_y = 36
	World.step()
	assert_true(Combat.is_active(), "увидел — бой снова")
	assert_true(WorldState.quiet_combat.is_empty())
	assert_eq(str(WorldState.combat["attacker"]), "enemy")


func test_attack_starts_the_fight_with_noah_first() -> void:
	_ravine(Vector2i(3, 34), 4)  # вплотную за спиной у резчика
	Combat.start(RAVINE)
	assert_false(Combat.is_active())
	var ids: Array = []
	for b: Dictionary in Actions.available_all():
		ids.append(b["id"])
	assert_has(ids, "b:attack:g_cutter", "«Напасть» на того, кого видит и достанет")
	WorldState.sneak = true
	World.submit("action:b:attack:g_cutter")
	World.step()
	assert_true(Combat.is_noah_turn(), "Ной ходит первым")
	assert_eq(str(WorldState.combat["attacker"]), "noah")
	World.submit("cstab:g_cutter")
	World.step()
	assert_eq(str(WorldState.combat["units"]["g_cutter"]["out"]), "dead", "со спины — две раны")


func test_no_attack_on_whom_noah_cannot_reach() -> void:
	_ravine(Vector2i(14, 36), 4)
	WorldState.items["knives"] = 0
	Combat.start(RAVINE)
	assert_false(WorldState.quiet_combat.is_empty())
	assert_eq(Combat.attack_targets(), [] as Array[String], "без ножа и издали не напасть")


## Шорох куста идёт из списка систем, а не из world.gd: шаг Ноя в куст не крадучись слышат
## враги затихшего боя; крадучись — нет.
func test_step_into_bush_through_systems_is_heard_by_quiet_fight() -> void:
	_ravine(Vector2i(6, 36), 4)
	Combat.start(RAVINE)
	var bush := Vector2i(7, 36)
	Grid._bushes[bush] = true
	var watcher: Dictionary = WorldState.quiet_combat.units.g_cutter
	watcher.x = 3
	watcher.y = 48
	watcher.dir = 0
	watcher.seen.erase(Combat.NOAH)
	var from := WorldState.noah_cell()
	WorldState.sneak = true
	WorldState.noah_x = bush.x
	CombatFatigue.bush_rustle(from)
	assert_false(watcher.seen.has(Combat.NOAH), "крадучись — тихо")
	WorldState.sneak = false
	WorldState.gait = "run"
	CombatFatigue.bush_rustle(from)
	var at := CombatGrid.from_world(bush, WorldState.quiet_combat)
	assert_eq(watcher.seen.get(Combat.NOAH), [at.x, at.y], "бег в кусте слышен")
	assert_false(FileAccess.get_file_as_string("res://core/world.gd").contains("hear_bush"),
			"world.gd не зовёт систему боя напрямую")
	Grid._bushes.erase(bush)


## Убитый в затихшем бою — павший с ножами в ранах, как и в обычном бою.
func test_kill_in_quiet_fight_leaves_a_fallen_with_knives() -> void:
	_ravine(Vector2i(6, 36), 4)
	Combat.start(RAVINE)
	var c: Dictionary = WorldState.quiet_combat
	assert_false(c.is_empty())
	var u: Dictionary = c.units.g_cutter
	u["embedded_knives"] = [{"part": "body", "side": 0}]
	CombatStrikes._wound_unit(c, "g_cutter", int(u.wounds_max), Combat.NOAH, true)
	assert_eq(str(u.out), "dead")
	assert_eq(FallenState.of().bodies.size(), 1, "павший записан")
	assert_eq(FallenState.of().bodies[0].knives.size(), 1, "нож остался в нём")
	assert_false(u.has("embedded_knives"))
	var ground_knives: int = 0
	for g: Array in WorldState.ground:
		if str(g[2]) == Combat.KNIFE_ITEM:
			ground_knives += 1
	assert_eq(ground_knives, 0, "на землю не упал")
