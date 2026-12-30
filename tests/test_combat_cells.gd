extends GutTest
## Клетки боя под курсором (CombatCells, вынесено из world_view.gd — NO-274): только показ.
var cells: CombatCells


func before_each() -> void:
	TestKit.reset()
	Combat.no_quiet = true
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	cells = CombatCells.new()
	add_child_autofree(cells)


func _enemy_cell() -> Vector2i:
	for uid: String in Combat.unit_ids(WorldState.combat):
		var u: Dictionary = WorldState.combat["units"][uid]
		var cell: Vector2i = Vector2i(int(u["x"]), int(u["y"]))
		if uid != Combat.NOAH and Combat.target_at(cell) == uid:
			return cell
	return Vector2i(-1, -1)


func test_noah_turn_draws_reach_and_sectors() -> void:
	assert_true(Combat.is_noah_turn(), "бой начался с хода Ноя")
	var cell: Vector2i = _enemy_cell()
	assert_ne(cell, Vector2i(-1, -1), "видимый враг есть")
	var uid: String = cells.update(cell, false)
	assert_eq(uid, Combat.target_at(cell), "сектора вокруг врага под курсором")
	assert_gt(cells._turn_root.get_child_count(), 0, "куда дойдёт Ной")
	assert_gt(cells._sector_root.get_child_count(), 0, "сектора удара")


func test_nothing_while_others_play() -> void:
	var uid: String = cells.update(_enemy_cell(), true)
	assert_eq(uid, "", "показ хода остальных — секторов нет")
	assert_eq(cells._turn_root.get_child_count(), 0)
	assert_eq(cells._sector_root.get_child_count(), 0)


func test_stationary_cursor_follows_the_new_side_of_the_brazier() -> void:
	TestKit.reset(12345, true)
	assert_eq(ArenaSession.set_up("chief"), [] as Array[String])
	ArenaSession.begin("chief")
	var fight := WorldState.combat
	fight["phase"] = "noah"
	fight["acted"] = false
	fight["moves"] = Combat.NOAH_MOVES
	var brazier: Vector2i = Actions.object_cells["arena_brazier"]
	var hover := CombatGrid.from_world(brazier, fight)
	var previous: Array[Vector2i] = []
	for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT]:
		var stand := CombatGrid.from_world(brazier + side, fight)
		CombatGrid.move_noah(fight, stand)
		var expected := Combat.field_cells("arena_brazier", "kick", stand)
		assert_false(expected.is_empty())
		assert_ne(expected, previous, "при смене стороны меняется направление углей")
		cells.update(hover, false)
		assert_eq(cells.field_stand, stand)
		assert_eq(cells.field_cells, expected, "направление должно обновиться без движения мыши")
		previous = expected
	cells.update(hover, true)
	assert_true(cells.field_hover.is_empty())
	assert_true(cells.field_cells.is_empty())
	assert_eq(cells.field_stand, Vector2i(-1, -1))
	ArenaSession.leave()


func _tiles() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for layer: Node3D in [cells._turn_root, cells._sector_root]:
		for tile: Node3D in layer.get_children():
			out.append(CombatGrid.pick(tile.position))
	return out


func test_only_local_tiles_while_hovering() -> void:
	var none: Vector2i = Vector2i(-1, -1)
	cells.update(none, false)
	assert_true(_tiles().is_empty())
	var center: Vector2i = Vector2i(5, 45)
	cells.update(center, false)
	var shown: Array[Vector2i] = _tiles()
	assert_eq(shown.size(), 9)
	assert_has(shown, center)
	for offset: Vector2i in WorldState.DIRS:
		assert_has(shown, center + offset)
	for cover: Vector2i in cells.covers:
		assert_has(shown, cover)
	cells.update(_enemy_cell(), false)
	var around: Array[Vector2i] = _tiles()
	assert_has(around, _enemy_cell())
	assert_lte(around.size(), 9)
	for cell: Vector2i in around:
		assert_lte(Rules.dist(cell, _enemy_cell()), 1)
		assert_true(CombatGrid.walkable(cell))
	cells.update(none, false)
	assert_true(_tiles().is_empty())
	assert_true(cells.turn_risks.is_empty())
	assert_true(cells.covers.is_empty())


func test_route_survives_local_clipping_and_clears_on_playback() -> void:
	var dest: Vector2i = Vector2i(8, 51)
	cells.update(dest, false)
	assert_eq(cells.forecast.get("steps"), CombatNoah.path_for_noah(dest))
	assert_false(_tiles().has(CombatGrid.noah()))
	cells.update(dest, true)
	assert_true(_tiles().is_empty())
	assert_true(cells.forecast.is_empty())
	assert_false(cells.hovering_move)


func test_grid_switches_on_combat_and_waits_for_pointer() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	view.hover_cell = Vector2i(5, 45)
	view._process(0.0)
	assert_false(view._ground_grid.visible)
	assert_eq(view.cells._turn_root.get_child_count(), 0)
	view._input(InputEventMouseMotion.new())
	view._process(0.0)
	assert_eq(view.cells._turn_root.get_child_count(), 9)
	view._notification(Node.NOTIFICATION_WM_MOUSE_EXIT)
	view._process(0.0)
	assert_eq(view.cells._turn_root.get_child_count(), 0)
	WorldState.combat = {}
	view._process(0.0)
	assert_true(view._ground_grid.visible)


func test_overview_and_crossfade_are_presentation_only() -> void:
	var fp: String = WorldState.fingerprint()
	var center: Vector2i = Vector2i(5, 45)
	cells.update(center, false)
	cells._process(0.04)
	var alpha: float = cells._opacity[center]
	assert_gt(alpha, 0.0)
	assert_lt(alpha, 1.0)
	cells.update(Vector2i(-1, -1), false, true)
	var shown: Array[Vector2i] = _tiles()
	assert_gt(shown.size(), 9)
	for cell: Vector2i in cells.routes:
		assert_has(shown, cell)
	for cell: Vector2i in Combat.known_threat_cells():
		assert_has(shown, cell)
	cells._process(0.2)
	cells.update(center, false)
	assert_eq(_tiles().size(), 9)
	assert_gt(cells._outgoing.get_child_count(), 0)
	cells._process(0.2)
	assert_eq(cells._outgoing.get_child_count(), 0)
	assert_eq(cells._opacity[center], 1.0)
	assert_eq(WorldState.fingerprint(), fp)


func test_walk_only_plays_the_completed_prefix() -> void:
	var view: WorldView = WorldView.new()
	add_child_autofree(view)
	var start: Vector3 = view.noah.position
	var path: Array[Vector2i] = [Vector2i(8, 49), Vector2i(8, 50), Vector2i(8, 51), Vector2i(7, 51)]
	WorldState.noah_y = 38
	var fp: String = WorldState.fingerprint()
	view.play_walk(path)
	view._process(0.1)
	assert_true(view.walking_in_combat())
	assert_gt(view.noah.position.z, start.z)
	assert_lt(view.noah.position.z, start.z + 1.0)
	assert_true(view.cells.forecast.is_empty())
	view._process(1.0)
	assert_false(view.walking_in_combat())
	assert_eq(view.noah.position, CombatGrid.center(Vector2i(8, 51)))
	assert_eq(WorldState.fingerprint(), fp)
