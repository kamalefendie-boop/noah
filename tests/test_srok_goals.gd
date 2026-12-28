extends GutTest
## Цели в боях «Срока» (#719): в засаде — продержаться, пока добегут свои; на стоянке — освободить пленницу.

const ARC: Dictionary = {"id": "srok", "dir": "res://data/srok/", "title": "Срок (проба)"}
const HER: String = "veronika"
const OLD: String = "l_old"
const ROPES: Vector2i = Vector2i(18, 34)


func before_each() -> void:
	TestKit.reset()
	ArcData.arcs_override = [ARC.duplicate()]
	ArcData.clear_cache()
	ArcData.use_arc("srok")
	Snapshots.clear()
	World.reset()
	Recorder.reset()
	LoopManager.reset(TestKit.SAVE_PATH)
	Head.new_game(12345, ArcData.first_point_id())
	WorldState.restore(Snapshots.for_point("rp1"))
	Recorder.start_life()


func after_each() -> void:
	Combat.no_quiet = false


func after_all() -> void:
	ArcData.arcs_override = []
	ArcData.clear_cache()
	TestKit.reset()


func _stand(cell: Vector2i, dir: int = 0) -> void:
	WorldState.noah_x = cell.x
	WorldState.noah_y = cell.y
	WorldState.noah_dir = dir
	WorldState.noah_heading = dir


func _round() -> void:
	var c: Dictionary = WorldState.combat
	var was: int = int(c["turn"])
	var n: int = 0
	while Combat.is_active() and int(WorldState.combat["turn"]) == was and not DeathMark.pending() and n < 400:
		if str(WorldState.combat["phase"]) == "blow":
			World.submit("cdodge:no")
		elif Combat.is_noah_turn():
			World.submit("cend")
		World.step()
		n += 1


func _say(texts: Array) -> void:
	for e: Dictionary in Combat.show_events:
		if str(e["k"]) == "say":
			texts.append(str(e["text"]))


## Пятница, полдень: Веронику держат на стоянке, Ной пришёл один и его уже увидели.
func _lair(captive: bool = true, noah: Vector2i = Vector2i(24, 32)) -> Dictionary:
	WorldState.step = Clock.time_to_step(5, 12, 0)
	if captive:
		World.apply("set:taken_veronika")
		World.apply("set:captive_held")
		World.apply("out:veronika=captive")
		World.apply("event:captive_wakes")
	_stand(noah)
	Combat.no_quiet = true
	World.apply("start_combat:lair_alone")
	World.step()
	assert_true(Combat.is_active())
	return WorldState.combat


# --- засада -------------------------------------------------------------------------

func test_the_ambush_is_won_by_holding_out() -> void:
	_stand(Vector2i(52, 53))
	Combat.no_quiet = true
	World.apply("start_combat:trail_ambush")
	World.step()
	var c: Dictionary = WorldState.combat
	for uid: String in Combat.unit_ids(c):
		c["units"][uid]["x"] = 2 * int(c["units"][uid]["x"])  # далеко: проверяем счёт ходов, а не удары
		c["units"][uid]["seen"][Combat.NOAH] = [1, 1]
	assert_eq(Combat.goal_status("hold_on"), "")
	var held: int = 0
	while Combat.is_active() and Combat.goal_status("hold_on") == "" and held < 12:
		_round()
		held += 1
	assert_eq(held, 4, "четыре хода, пока о нём знают")
	assert_true(not Combat.is_active() or not (WorldState.combat["routed"] as Array).is_empty(), "засада отходит")


## Засада видит того, кто идёт по тропе: кидаются все трое, а не один.
func test_all_three_strike_the_one_who_walks_first() -> void:
	for cell: Vector2i in [Vector2i(52, 53), Vector2i(53, 54), Vector2i(49, 53)]:
		WorldState.restore(Snapshots.for_point("rp1"))
		_stand(cell)
		World.apply("start_combat:trail_ambush")
		assert_true(Combat.is_active(), str(cell))
		for uid: String in Combat.unit_ids(WorldState.combat):
			assert_true((WorldState.combat["units"][uid]["seen"] as Dictionary).has(Combat.NOAH), "%s видит Ноя с %s" % [uid, cell])


# --- стоянка ------------------------------------------------------------------------

func test_she_lies_bound_and_nobody_hunts_her() -> void:
	var c: Dictionary = _lair()
	assert_eq(CombatCaptive.who(c), HER)
	assert_true(CombatCaptive.bound(c, HER))
	var at: Vector2i = Combat.pos(c, HER)
	_round()
	assert_eq(Combat.pos(c, HER), at, "связана — не бежит")
	for uid: String in Combat.unit_ids(c):
		assert_ne(str((c["units"][uid]["plan"] as Dictionary).get("target", "")), HER, "она и так у них")
	assert_eq(str(Combat.normalize(c)["captive"]), HER, "сохранение помнит")


func test_without_a_captive_there_is_no_goal_and_no_ropes() -> void:
	var c: Dictionary = _lair(false)
	assert_eq(CombatCaptive.who(c), "")
	assert_false(Combat.field_actions().any(func(f: Dictionary) -> bool: return f["object"] == "lair_ropes"))
	_round()
	assert_eq(Combat.goal_status("free_her"), "")


func test_noah_cuts_the_ropes_and_she_runs() -> void:
	var c: Dictionary = _lair(true, ROPES)
	var near: Array = Combat.field_actions().filter(func(f: Dictionary) -> bool: return f["object"] == "lair_ropes" and f["near"])
	assert_eq(near.size(), 1, "верёвки под рукой")
	if near.is_empty():
		return
	Combat.noah_use("lair_ropes", "cut")
	assert_false(CombatCaptive.bound(c, HER))
	_round()
	assert_eq(str(c["goals"]["free_her"]), "done")
	assert_true(World.check("flag:captive_free") and not World.check("flag:captive_held") and World.check("flag:lair_done"))
	for i: int in 4:
		if Combat.is_active() and Combat.active(c, HER):
			WorldState.noah_wounds = 0
			_round()
	assert_eq(str(c["units"][HER]["out"]), "fled", "убежала сама")
	assert_eq(str(WorldState.npcs[HER]["out"]), "")


func test_the_old_one_drags_her_away_if_noah_waits() -> void:
	var c: Dictionary = _lair(true, Vector2i(35, 35))
	var said: Array = []
	for i: int in 12:
		if not Combat.is_active() or str(c["goals"]["free_her"]) != "":
			break
		WorldState.noah_wounds = 0
		c["engaged_turns"] = maxi(int(c["engaged_turns"]), i)
		_round()
		_say(said)
	assert_eq(str(c["goals"]["free_her"]), "failed")
	assert_eq(str(c["units"][HER]["out"]), "abducted")
	assert_true(World.check("flag:captive_lost") and not World.check("flag:captive_held"))
	assert_true(Combat.is_active() or Head.deaths.is_empty(), "провал цели — не конец")


func test_killing_the_one_who_drags_sets_her_free() -> void:
	var c: Dictionary = _lair(true, Vector2i(35, 35))
	Combat.place_unit(c, OLD, Combat.pos(c, HER) + Vector2i(1, 0))
	CombatHolds.abduct(c, OLD, HER)
	assert_eq(str(c["units"][HER]["out"]), "carried")
	assert_eq(CombatCaptive.goal(c), "")
	CombatStrikes._wound(c, OLD, 2, "")
	assert_eq(str(c["units"][HER]["out"]), "")
	assert_eq(CombatCaptive.goal(c), "done")


## Стрела попала в неё: пленницы больше нет, и «увели дальше» её не воскрешает.
func test_a_dead_captive_stays_dead() -> void:
	var c: Dictionary = _lair(true, Vector2i(35, 35))
	CombatStrikes._wound(c, HER, 9, "")
	assert_eq(CombatCaptive.goal(c), "failed")
	_round()
	assert_true(World.check("flag:captive_lost") and not World.check("flag:captive_held"))
	assert_eq(str(WorldState.npcs[HER]["out"]), "dead")


## Освободил, а она погибла по дороге: при всех говорить некому.
func test_the_dead_do_not_speak_in_the_yard() -> void:
	for alive: bool in [true, false]:
		WorldState.restore(Snapshots.for_point("rp1"))
		WorldState.step = Clock.time_to_step(5, 17, 9)
		for flag: String in ["party_on", "taken_veronika", "captive_free", "lair_known", "lair_done"]:
			World.apply("set:" + flag)
		if not alive:
			World.apply("out:veronika=dead")
		World.advance(16)
		assert_true(World.check("flag:party_back"))
		assert_eq(World.check("flag:living_word"), alive)


func test_beating_them_all_frees_her_the_old_way() -> void:
	var c: Dictionary = _lair()
	for uid: String in ["l_spear", "l_cutter", "l_archer", OLD]:
		CombatStrikes._wound(c, uid, 9, "")
	Combat.check_end(c)
	assert_false(Combat.is_active())
	assert_true(World.check("flag:lair_beaten") and World.check("flag:captive_home"))
	assert_false(World.check("flag:captive_lost"))
