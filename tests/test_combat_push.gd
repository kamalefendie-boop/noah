extends GutTest
## Толчок (#642): строка таблицы — тест; крупный; прогноз и толчок — одна функция; толкнул — добил.
const FIGHT: String = "test_fight_push"
const EAST: int = 0
const WEST: int = 4
const HERE: Vector2i = Vector2i(9, 18)
const FOE: Vector2i = Vector2i(10, 18)
const BEHIND: Vector2i = Vector2i(11, 18)
var c: Dictionary


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Combat.no_quiet = false
	TestKit.reset()


func _unit(id: String, cell: Vector2i, extra: Dictionary = {}) -> Dictionary:
	var out: Dictionary = {"id": id, "name": id, "kind": "goblin", "wounds_max": 3, "armor": "none", "ai": "melee",
			"cause": "goblin_arrow", "side": "enemy", "cell": [cell.x, cell.y], "dir": WEST}
	out.merge(extra, true)
	return out


func _fight(extra: Dictionary = {}, more: Array = []) -> void:
	WorldState.noah_x = HERE.x
	WorldState.noah_y = HERE.y
	WorldState.noah_dir = EAST
	WorldState.noah_heading = EAST
	Combat.no_quiet = true
	Combat.combats[FIGHT] = {"label": "Тест", "zone": "camp", "round_steps": 16, "attacker": "noah", "subdivision": 1,
			"units": [_unit("g", FOE, extra)] + more, "ours": [] as Array[String],
			"on_win": [] as Array[Dictionary], "on_flee": [] as Array[Dictionary]}
	Combat.start(FIGHT)
	c = WorldState.combat
	c["noah_force"] = CombatForce.FULL
	assert_true(Combat.is_noah_turn())
	assert_true(CombatGrid.walkable(BEHIND, c), "за спиной свободно")


func _do(cmd: String) -> void:
	World.submit(cmd)
	World.step()


## Прогноз до щелчка и то, что вышло, — одно и то же.
func _push(uid: String = "g") -> Dictionary:
	var plan: Dictionary = CombatPush.outcome(c, uid)
	_do("cpush:" + uid)
	assert_eq(bool(c["acted"]), not bool(plan["free"]), "в преграду — действие остаётся")
	assert_eq(CombatForce.left(c), CombatForce.FULL, "сил не тратит")
	assert_eq(Combat.pos(c, uid), plan["to"], "встал, где обещали")
	assert_eq(CombatOpen.state(c, uid) != "", bool(plan["open"]), "открыт, если обещали")
	return plan


func test_nothing_behind_moves_him_one_cell() -> void:
	_fight()
	var plan: Dictionary = _push()
	assert_eq(plan["kind"], CombatPush.MOVED)
	assert_eq(Combat.pos(c, "g"), BEHIND)
	assert_eq(CombatOpen.state(c, "g"), "", "не открыт")
	assert_eq(int(c["units"]["g"]["wounds"]), 0)
	assert_eq(CombatGrid.noah(c), HERE, "Ной с места не сходит")


func test_a_wall_behind_opens_him() -> void:
	_fight()
	CombatGrid.graph(c).set_point_solid(BEHIND, true)
	var plan: Dictionary = _push()
	CombatGrid.graph(c).set_point_solid(BEHIND, false)
	assert_eq(plan["kind"], CombatPush.WALL)
	assert_eq(Combat.pos(c, "g"), FOE)
	assert_eq(CombatOpen.state(c, "g"), CombatPush.REASON)


func test_another_fighter_behind_opens_both() -> void:
	_fight({}, [_unit("h", BEHIND)])
	var plan: Dictionary = _push()
	assert_eq(plan["other"], "h")
	assert_eq(CombatOpen.state(c, "h"), CombatPush.REASON)


func test_fire_behind_wounds_and_opens() -> void:
	_fight()
	c["embers"] = [[BEHIND.x, BEHIND.y, 9]]
	var plan: Dictionary = _push()
	assert_eq(plan["kind"], CombatPush.FIRE)
	assert_eq(Combat.pos(c, "g"), BEHIND, "угли — не стена")
	assert_eq(int(c["units"]["g"]["wounds"]), 1)
	assert_eq(CombatOpen.state(c, "g"), CombatPush.REASON)


func test_wall_stops_a_diagonal_push_before_the_fire() -> void:
	_fight({"cell": [10, 17]})
	var corner := Vector2i(11, 17)
	var graph := CombatGrid.graph(c)
	var solid := graph.is_point_solid(corner)
	graph.set_point_solid(corner, true)
	c.embers = [[11, 16, 9]]
	var plan := _push()
	graph.set_point_solid(corner, solid)
	assert_eq(plan.kind, CombatPush.WALL)
	assert_false(plan.burns)
	assert_eq(Combat.pos(c, "g"), Vector2i(10, 17))
	assert_eq(c.units.g.wounds, 0)


func test_bystander_still_occupies_the_cell_with_embers() -> void:
	_fight()
	WorldState.npcs.horst.x = BEHIND.x
	WorldState.npcs.horst.y = BEHIND.y
	WorldState.npcs.horst.out = ""
	WorldState.npcs.horst.states.awake = 0
	c.embers = [[BEHIND.x, BEHIND.y, 9]]
	assert_has(Combat.occupied(c, Combat.NOAH), BEHIND)
	var plan := _push()
	assert_eq(plan.kind, CombatPush.WALL)
	assert_false(plan.burns)
	assert_eq(Combat.pos(c, "g"), FOE)
	assert_eq(c.units.g.wounds, 0)


func test_lethal_push_remembers_only_the_death_seen_beyond_the_smoke() -> void:
	for named: bool in [false, true]:
		for hidden: bool in [false, true]:
			TestKit.reset()
			_fight({"wounds_max": 1})
			if named:
				Head.faces["horst"] = {}
				c.units.g.npc = "horst"
			c.embers = [[BEHIND.x, BEHIND.y, 9]]
			if hidden:
				c.smoke = [[BEHIND.x, BEHIND.y, 9]]
			CombatPush.noah_push("g")
			assert_eq(c.units.g.out, "dead")
			assert_eq(InkRecord.in_this_life("", "killed"), not named and not hidden)
			assert_eq(InkRecord.in_this_life("horst", "killed"), named and not hidden)


func test_oil_behind_makes_him_fall() -> void:
	_fight()
	c["oil"] = [[BEHIND.x, BEHIND.y]]
	_push()
	assert_eq(CombatOpen.state(c, "g"), "down")


func test_a_corner_stops_a_diagonal_push() -> void:
	_fight({"cell": [10, 17]})
	CombatGrid.graph(c).set_point_solid(Vector2i(11, 17), true)
	var plan: Dictionary = CombatPush.outcome(c, "g")
	CombatGrid.graph(c).set_point_solid(Vector2i(11, 17), false)
	assert_eq(plan["kind"], CombatPush.WALL)


func test_a_big_one_moves_only_when_open_or_from_behind() -> void:
	for extra: Dictionary in [{"armor": "plate"}, {"traits": ["leader"]}]:
		TestKit.reset()
		_fight(extra)
		assert_true(CombatPush.big(c, "g"))
		assert_eq(CombatPush.outcome(c, "g")["kind"], CombatPush.STUCK)
		_do("cpush:g")
		assert_false(bool(c["acted"]), "зря действие не уходит")
		assert_eq(Combat.pos(c, "g"), FOE)
		CombatOpen.expose(c, "g", "missed")
		assert_eq(CombatPush.outcome(c, "g")["kind"], CombatPush.MOVED, "открытого — можно")
		CombatOpen.clear(c, "g")
		c["units"]["g"]["dir"] = EAST
		assert_eq(CombatPush.outcome(c, "g")["kind"], CombatPush.MOVED, "сзади — можно")


func test_push_into_an_obstacle_then_a_free_stab_finishes_him() -> void:
	_fight({"wounds_max": 2, "armor": "light"}, [_unit("h", BEHIND)])
	assert_eq(CombatStrikes.noah_blow(c, "g"), 0, "готового в лёгкой броне нож не берёт")
	_push()
	_do("cstab:g")
	assert_eq(str(c["units"]["g"]["out"]), "dead")
	assert_eq(CombatForce.left(c), CombatForce.FULL, "толчок в преграду действия не отнял (#706)")
	assert_true(bool(c["acted"]))


## Раз за ход: второй толчок в преграду — уже действие, а после действия — второе, за силы.
func test_only_one_push_a_turn_is_free() -> void:
	_fight({}, [_unit("h", BEHIND)])
	assert_true(CombatPush.outcome(c, "g")["free"])
	_push()
	assert_false(CombatPush.outcome(c, "g")["free"])
	_push()
	assert_true(bool(c["acted"]))
	assert_eq(Combat.normalize(c)["shoved"], c["shoved"], "сохранение помнит")
	c["turn"] = int(c["turn"]) + 1
	assert_false(CombatPush.outcome(c, "g")["free"], "действие уже потрачено")
	c["acted"] = false
	assert_true(CombatPush.outcome(c, "g")["free"], "новый ход")


func test_a_push_into_the_open_still_costs_the_action() -> void:
	_fight()
	assert_false(CombatPush.outcome(c, "g")["free"])
	_push()
	assert_true(bool(c["acted"]))


func test_refusals_cost_nothing() -> void:
	_fight({}, [_unit("far", Vector2i(12, 18))])
	assert_eq(CombatPush.refusal("far"), "Подойди вплотную")
	_do("cpush:far")
	_do("cpush:nobody")
	assert_false(bool(c["acted"]))
	c["held"] = {"by": "g"}
	assert_eq(CombatPush.refusal("g"), "Ноя держат")
	c["held"] = {}
	c["acted"] = true
	c["noah_force"] = 0
	assert_eq(CombatPush.refusal("g"), "Действие потрачено")
	for why: String in ["Подойди вплотную", "Действие потрачено", "Ноя держат", "Крупный: спереди не сдвинуть"]:
		assert_true(UiSigns.WHY.has(why), why)


func test_the_pushed_one_lets_go_and_acts_from_the_new_place() -> void:
	_fight()
	_push()
	_do("cend")
	if CombatDodge.is_asking():
		_do("cdodge:no")
	assert_eq(CombatOpen.state(c, "g"), "", "в свой ход пришёл в себя")


func test_a_burning_brazier_is_fire_and_a_tipped_one_is_not() -> void:
	TestKit.reset(12345, true)
	assert_eq(ArenaSession.set_up("chief"), [] as Array[String])
	ArenaSession.begin("chief")
	c = WorldState.combat
	var cell: Vector2i = CombatGrid.from_world(Actions.object_cells["arena_brazier"], c)
	assert_true(CombatPush.fire_at(c, cell))
	WorldState.objects["arena_brazier"] = "tipped"
	assert_false(CombatPush.fire_at(c, cell))


func test_bad_data_is_an_error() -> void:
	var errors: Array[String] = []
	CombatPush.load_numbers({}, errors)
	assert_eq(errors.size(), 1)
	errors.clear()
	CombatPush.load_numbers({"push": {"big_armor": ["paper"]}}, errors)
	assert_eq(errors.size(), 1)
	errors.clear()
	CombatPush.load_numbers(ArcData.combat_tuning(), errors)
	assert_eq(errors, [] as Array[String])


## Записи движений толчку не положены, пока автор их не подобрал (#669): толкнутый просто оказывается на новой клетке.
func test_on_screen_he_is_moved_without_a_clip() -> void:
	_fight()
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	view._drawing.clear()
	view.refresh()
	for i: int in 3:
		view._process(0.05)
	_push()
	view.refresh()
	assert_true(view.is_playing())
	var foe: PersonFigure = view._units["g"]["figure"]
	var clips: Array[String] = []
	for i: int in 60:
		view._process(0.05)
		for mixer: AnimationPlayer in [view.figure._noah_anim, foe._anim]:
			if WorldView.Motion.acting(mixer):
				clips.append(mixer.current_animation)
	assert_eq(clips, [] as Array[String])
	assert_false(view.is_playing(), "показ кончился")
	var at: Vector3 = (view._units["g"]["node"] as Node3D).position
	assert_almost_eq(Vector2(at.x, at.z).distance_to(Vector2(CombatGrid.center(BEHIND).x, CombatGrid.center(BEHIND).z)), 0.0, 0.3)
