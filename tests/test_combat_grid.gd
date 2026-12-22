extends GutTest

const Forecast = preload("res://scenes/battle_forecast.gd")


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


func test_walk_and_save_on_a_finer_grid() -> void:
	var c: Dictionary = WorldState.combat
	assert_eq(CombatGrid.kind(c), 4)
	assert_eq(CombatGrid.size(c), 0.75)
	assert_eq(Combat.noah_cells_left(), 4)
	var before := CombatGrid.noah()
	var to := before + Vector2i.DOWN
	assert_eq(CombatGrid.center(before).distance_to(CombatGrid.center(to)), 0.75)
	assert_eq(CombatGrid.pick(CombatGrid.center(to)), to)
	assert_eq(Forecast.routes()[to].size(), 1)
	World.submit("cmove:%d,%d" % [to.x, to.y])
	World.step()
	assert_eq(CombatGrid.noah(), to)
	assert_eq(Combat.noah_cells_left(), 3)
	assert_true(c.noah_worked)
	assert_eq(WorldState.noah_cell(), CombatGrid.world(to))
	var restored := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(CombatGrid.noah(restored), to)


func test_exclusive_occupancy_and_diagonal() -> void:
	var c: Dictionary = WorldState.combat
	var at := CombatGrid.noah()
	var uid := "g_cutter"
	for d: Vector2i in WorldState.DIRS:
		Combat.place_unit(c, uid, at + d)
		assert_true(Combat.can_stab(uid))
		assert_true(Combat.in_reach(c, uid, at + d, Combat.NOAH))
		assert_true(Combat.unit_path(c, Combat.NOAH, at + d).is_empty())
		assert_true(Combat.unit_path(c, uid, at).is_empty())
		Combat.place_unit(c, uid, at + d * 2)
		assert_false(Combat.can_stab(uid))
		assert_false(Combat.in_reach(c, uid, at + d * 2, Combat.NOAH))


func test_only_long_melee_weapons_can_reach_two_tiles() -> void:
	var c: Dictionary = WorldState.combat
	var at := CombatGrid.noah()
	for id: String in ["patrol_1", "sivy", "horst", "patrol_2"]:
		var reach: int = int((ArcData.npcs()[id] as Dictionary).get("reach", 1))
		c.units[id] = CombatSchema.unit({"npc": id, "weapon": "heavy", "reach": reach, "x": 0, "y": 0})
		Combat.place_unit(c, id, at + Vector2i.LEFT * 2)
		assert_eq(Combat.in_reach(c, id, Combat.pos(c, id), Combat.NOAH), id in ["sivy","patrol_1"], id)
		assert_true(Combat.in_reach(c, id, at + Vector2i.LEFT, Combat.NOAH))
		assert_false(Combat.in_reach(c, id, at + Vector2i.LEFT * 3, Combat.NOAH))


func test_ranged_distances_and_moves() -> void:
	var c: Dictionary = WorldState.combat
	assert_eq(CombatGrid.steps(3, c), 3)
	assert_eq(CombatGrid.steps(3, {"subdivision": 2}), 5)
	c.units.g_archer.moves = 3
	assert_eq(CombatFatigue.moves(c, "g_archer"), 3)
	var at := CombatGrid.from_world(Vector2i(4, 18))
	var limit: int = CombatGrid.cells(CombatStrikes.THROW_RANGE)
	assert_true(CombatStrikes.can_hit_from(c, at, at + Vector2i.RIGHT * limit))
	assert_false(CombatStrikes.can_hit_from(c, at, at + Vector2i.RIGHT * (limit + 1)))
	c.units.g_archer.range = 3
	var hero := CombatGrid.noah()
	assert_true(CombatAI._can_shoot_from(c, "g_archer", hero + Vector2i.LEFT * 4, Combat.NOAH))
	assert_false(CombatAI._can_shoot_from(c, "g_archer", hero + Vector2i.LEFT * 5, Combat.NOAH))


func test_world_walls_block_every_spot_inside() -> void:
	for y: int in Grid.astar.region.size.y:
		for x: int in Grid.astar.region.size.x:
			if Grid.astar.is_point_solid(Vector2i(x, y)):
				for at: Vector2i in CombatGrid.spots(Vector2i(x, y)):
					assert_false(CombatGrid.walkable(at))
				return
	fail_test("Нет препятствий для проверки")


func test_live_fight_blocks_a_stale_route_and_diagonal_cut() -> void:
	var c: Dictionary = WorldState.combat
	var here := CombatGrid.noah()
	var id := "g_cutter"
	Combat.place_unit(c, id, here + Vector2i.RIGHT * 2)
	var route := Combat.unit_path(c, id, here + Vector2i.RIGHT)
	assert_eq(route.size(), 1)
	CombatGrid.move_noah(c, here + Vector2i.RIGHT)
	Combat.walk(c, id, route, 1)
	assert_eq(Combat.pos(c, id), here + Vector2i.RIGHT * 2)
	assert_false(Combat.can_step(c, id, here + Vector2i.ONE))
	assert_false(Combat.can_step(c, Combat.NOAH, here + Vector2i(2, 1)))


func test_move_budget_and_ai_stop_at_knife_range() -> void:
	var c: Dictionary = WorldState.combat
	var here := CombatGrid.noah()
	var id := "g_cutter"
	var enemy: Dictionary = c.units[id]
	enemy.moves = 3
	enemy.style = ""
	enemy.dir = 0
	Combat.place_unit(c, id, here + Vector2i.LEFT * 4)
	var before: int = WorldState.noah_wounds
	CombatAI._engage(c, id, Combat.NOAH)
	assert_eq(Rules.dist(Combat.pos(c, id), here), 1)
	assert_gt(WorldState.noah_wounds, before)
	assert_eq(CombatGrid.noah(), here)


func test_exactly_four_steps_allowed_five_rejected() -> void:
	CombatGrid.move_noah(WorldState.combat, CombatGrid.noah() + Vector2i.UP * 2)
	var here := CombatGrid.noah()
	var far := here + Vector2i.DOWN * 5
	assert_eq(CombatNoah.path_for_noah(far).size(), 5)
	World.submit("cmove:%d,%d" % [far.x, far.y])
	World.step()
	assert_eq(CombatGrid.noah(), here)
	World.submit("cmove:%d,%d" % [far.x, far.y - 1])
	World.step()
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN * 4)
	assert_eq(Combat.noah_cells_left(), 0)


func test_shared_spawn_and_resident_keep_separate_tiles() -> void:
	var c: Dictionary = WorldState.combat
	var resident: Dictionary = WorldState.npcs.patrol_1
	resident.out = ""
	resident.x = WorldState.noah_x + 1
	resident.y = WorldState.noah_y
	var at := CombatGrid.from_world(WorldState.person_cell("patrol_1"))
	assert_true(Combat.unit_path(c, Combat.NOAH, at).is_empty())
	Combat.join(c, "patrol_1")
	assert_eq(Combat.pos(c, "patrol_1"), at)
	assert_eq(CombatStrikes.reach(c, "patrol_1"), 2)
	assert_true(Combat.unit_path(c, Combat.NOAH, at).is_empty())
	var units: Dictionary = c.units
	for uid: String in Combat.unit_ids(c):
		units[uid].x = WorldState.noah_x
		units[uid].y = WorldState.noah_y
	Combat._space_arrivals(c)
	var taken: Array[Vector2i] = []
	for uid: String in Combat.all(c):
		var spot := Combat.pos(c, uid)
		assert_false(taken.has(spot), uid)
		taken.append(spot)


func test_long_weapon_cannot_reach_through_wall() -> void:
	var c: Dictionary = WorldState.combat
	var wall := Vector2i(6, 36)
	var mid := CombatGrid.from_world(wall)
	var a := mid + Vector2i(-1, 1)
	var b := mid + Vector2i(1, -1)
	CombatGrid.move_noah(c, b)
	c.units.sivy = CombatSchema.unit({"npc":"sivy","reach":2,"x":a.x,"y":a.y})
	Combat.place_unit(c, "sivy", a)
	assert_true(Combat.in_reach(c, "sivy", a, Combat.NOAH))
	var previous := Grid.astar.is_point_solid(wall)
	Grid.astar.set_point_solid(wall, true)
	var passes := Combat.in_reach(c, "sivy", a, Combat.NOAH)
	Grid.astar.set_point_solid(wall, previous)
	assert_false(passes)


func test_field_marker_stays_on_world_object_when_battle_grid_is_finer() -> void:
	var view := WorldView.new()
	add_child_autofree(view)
	var world := WorldState.noah_cell()
	var tile := CombatGrid.noah() + Vector2i.RIGHT
	var counts := {}
	view._show_piece(counts, world, WorldView.COLOR_FIELD, "", 0.03)
	view._show_piece(counts, tile, WorldView.COLOR_OIL, "", 0.02, true)
	var marker := view._loose.get_child(-2) as MeshInstance3D
	var oil := view._loose.get_child(-1) as MeshInstance3D
	assert_eq(marker.position, WorldView.cell_center(world) + Vector3.UP * 0.015)
	assert_eq((marker.mesh as PlaneMesh).size, Vector2.ONE)
	assert_eq(oil.position, CombatGrid.center(tile) + Vector3.UP * 0.01)
	assert_eq((oil.mesh as PlaneMesh).size, Vector2.ONE * 0.75)


## Каждая клетка боя лежит ровно в одной клетке мира, и пара «клетка мира + номер» возвращает её же.
func test_every_battle_cell_has_one_world_tile_and_survives_the_round_trip() -> void:
	for kind: int in [2, 4]:
		var c := {"subdivision": kind}
		var seen := {}
		for y: int in 12:
			for x: int in 12:
				var spots := CombatGrid.spots(Vector2i(x, y), c)
				assert_false(spots.is_empty(), "в клетке мира есть где стоять")
				assert_eq(spots[0], CombatGrid.from_world(Vector2i(x, y), c))
				for at: Vector2i in spots:
					assert_false(seen.has(at), str(at))
					seen[at] = true
					assert_eq(CombatGrid.from_subcell(CombatGrid.world(at, c), CombatGrid.subcell(at, c), c), at)
					assert_eq(CombatGrid.pick(CombatGrid.center(at, c), c), at)
		assert_eq(seen.size(), 576 if kind == 2 else 256, "на сетке %d" % kind)


func test_ranges_in_metres_round_to_the_nearest_cell() -> void:
	var c := {"subdivision": 4}
	assert_eq([1, 2, 3, 4, 6, 8].map(func(m: int) -> int: return CombatGrid.cells(m, c)), [1, 3, 4, 5, 8, 11])
	assert_eq(CombatGrid.area(Vector2i.ZERO, c).size(), 9)
	assert_eq(CombatGrid.area(Vector2i.ZERO, {"subdivision": 2}).size(), 36)


## Бой, сохранённый до #488, доигрывается на своей сетке.
func test_old_half_metre_fight_keeps_its_grid() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(WorldState.combat))
	saved.subdivision = 2
	saved.subcell = 3
	var old := CombatSchema.combat(saved)
	assert_eq(CombatGrid.kind(old), 2)
	assert_eq(CombatGrid.size(old), 0.5)
	assert_eq(CombatGrid.noah(old), Vector2i(13, 73))
	assert_eq(CombatGrid.steps(4, old), 6)
	assert_eq(CombatGrid.kind(CombatSchema.combat({"id": "legacy"})), 1)
