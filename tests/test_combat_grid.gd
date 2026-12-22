extends GutTest

const Forecast = preload("res://scenes/battle_forecast.gd")


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 12
	WorldState.noah_y = 72
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")


func test_walk_and_save_inside_one_world_tile() -> void:
	var c: Dictionary = WorldState.combat
	assert_eq(CombatGrid.factor(c), 2)
	assert_eq(Combat.noah_cells_left(), 6)
	var before := CombatGrid.noah()
	var to := before + Vector2i.RIGHT
	assert_eq(CombatGrid.center(before).distance_to(CombatGrid.center(to)), 0.5)
	assert_eq(CombatGrid.pick(CombatGrid.center(to)), to)
	assert_eq(Forecast.routes()[to].size(), 1)
	World.submit("cmove:%d,%d" % [to.x, to.y])
	World.step()
	assert_eq(CombatGrid.noah(), to)
	assert_eq(Combat.noah_cells_left(), 5)
	assert_true(c.noah_worked)
	assert_eq(WorldState.noah_cell(), Vector2i(12, 72))
	var restored := CombatSchema.combat(JSON.parse_string(JSON.stringify(c)))
	assert_eq(CombatGrid.noah(restored), to)
	assert_eq(CombatGrid.factor(CombatSchema.combat({"id":"legacy"})), 1)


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


func test_ranged_distances_and_movement_rounding() -> void:
	var c: Dictionary = WorldState.combat
	assert_eq(CombatGrid.steps(3, c), 5)
	assert_eq(CombatGrid.steps(5, c), 8)
	c.units.g_archer.moves = 3
	assert_eq(CombatFatigue.moves(c, "g_archer"), 5)
	var at := Vector2i(16, 72)
	var limit: int = 2 * CombatStrikes.THROW_RANGE
	assert_true(CombatStrikes.can_hit_from(c, at, at + Vector2i.RIGHT * limit))
	assert_false(CombatStrikes.can_hit_from(c, at, at + Vector2i.RIGHT * (limit + 1)))
	c.units.g_archer.range = 3
	var hero := CombatGrid.noah()
	assert_true(CombatAI._can_shoot_from(c, "g_archer", hero + Vector2i.LEFT * 6, Combat.NOAH))
	assert_false(CombatAI._can_shoot_from(c, "g_archer", hero + Vector2i.LEFT * 7, Combat.NOAH))


func test_world_walls_block_all_four_tiles() -> void:
	for y: int in Grid.astar.region.size.y:
		for x: int in Grid.astar.region.size.x:
			if Grid.astar.is_point_solid(Vector2i(x, y)):
				for d: Vector2i in [Vector2i.ZERO, Vector2i.ONE, Vector2i.RIGHT, Vector2i.DOWN]:
					assert_false(CombatGrid.walkable(Vector2i(x, y) * 2 + d))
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
	assert_false(Combat.can_step(c, Combat.NOAH, here + Vector2i(4, 2)))


func test_move_budget_and_ai_stop_at_knife_range() -> void:
	var c: Dictionary = WorldState.combat
	var here := CombatGrid.noah()
	var id := "g_cutter"
	var enemy: Dictionary = c.units[id]
	enemy.moves = 3
	enemy.style = ""
	enemy.dir = 0
	Combat.place_unit(c, id, here + Vector2i.LEFT * 6)
	var before: int = WorldState.noah_wounds
	CombatAI._engage(c, id, Combat.NOAH)
	assert_eq(Rules.dist(Combat.pos(c, id), here), 1)
	assert_gt(WorldState.noah_wounds, before)
	assert_eq(CombatGrid.noah(), here)


func test_exactly_six_steps_allowed_seven_rejected() -> void:
	var here := CombatGrid.noah()
	var path := CombatNoah.path_for_noah(here + Vector2i.DOWN * 7)
	assert_eq(path.size(), 7)
	World.submit("cmove:12,79")
	World.step()
	assert_eq(CombatGrid.noah(), here)
	World.submit("cmove:12,78")
	World.step()
	assert_eq(CombatGrid.noah(), here + Vector2i.DOWN * 6)
	assert_eq(Combat.noah_cells_left(), 0)


func test_shared_spawn_and_resident_keep_separate_tiles() -> void:
	var c: Dictionary = WorldState.combat
	var resident: Dictionary = WorldState.npcs.patrol_1
	resident.out = ""
	resident.x = WorldState.noah_x + 2
	resident.y = WorldState.noah_y
	var at := WorldState.person_cell("patrol_1") * 2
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
	var a := Vector2i(22, 146)
	var b := Vector2i(26, 142)
	var wall := Vector2i(12, 72)
	CombatGrid.move_noah(c, b)
	c.units.sivy = CombatSchema.unit({"npc":"sivy","reach":2,"x":11,"y":73})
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
	var tile := world * 2 + Vector2i.RIGHT
	var counts := {}
	view._show_piece(counts, world, WorldView.COLOR_FIELD, "", 0.03)
	view._show_piece(counts, tile, WorldView.COLOR_OIL, "", 0.02, true)
	var marker := view._loose.get_child(-2) as MeshInstance3D
	var oil := view._loose.get_child(-1) as MeshInstance3D
	assert_eq(marker.position, WorldView.cell_center(world) + Vector3.UP * 0.015)
	assert_eq((marker.mesh as PlaneMesh).size, Vector2.ONE)
	assert_eq(oil.position, CombatGrid.center(tile) + Vector3.UP * 0.01)
	assert_eq((oil.mesh as PlaneMesh).size, Vector2.ONE * 0.5)
