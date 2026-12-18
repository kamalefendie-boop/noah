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
