extends GutTest
## Одна клетка — один человек (#400): никто не встаёт на занятую клетку; цель занята — рядом;
## кто оказался на чужой клетке — на ближайшую свободную, Ной остаётся; после возврата и в снимках
## обеих арок двоих на клетке нет.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Grid.build()
	TestKit.reset()


func _code() -> String:
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	return str(codes[0])


func _put(code: String, cell: Vector2i) -> void:
	var npc: Dictionary = WorldState.npcs[code]
	npc["x"] = cell.x
	npc["y"] = cell.y
	npc["out"] = ""


## Свободный проход: клетка и две соседние справа проходимы и пусты.
func _free_row() -> Vector2i:
	for y: int in range(2, 60):
		for x: int in range(2, 60):
			var ok: bool = true
			for dx: int in range(-1, 4):
				for dy: int in range(-1, 2):
					var c: Vector2i = Vector2i(x + dx, y + dy)
					if not Grid.is_walkable(c) or Occupancy.holder(c) != "":
						ok = false
			if ok:
				return Vector2i(x, y)
	return Vector2i(-1, -1)


func _cells_unique() -> bool:
	var seen: Dictionary = {WorldState.noah_cell(): true}
	for code: Variant in WorldState.npcs:
		var npc: Dictionary = WorldState.npcs[code]
		if str(npc["out"]) != "":
			continue
		var c: Vector2i = Vector2i(int(npc["x"]), int(npc["y"]))
		if seen.has(c):
			return false
		seen[c] = true
	return true


func test_holder_counts_the_living_who_are_here() -> void:
	var code: String = _code()
	var c: Vector2i = _free_row()
	_put(code, c)
	assert_eq(Occupancy.holder(c), code)
	assert_eq(Occupancy.holder(c, code), "", "себя не считает")
	assert_eq(Occupancy.holder(WorldState.noah_cell()), Occupancy.NOAH)
	WorldState.npcs[code]["out"] = "dead"
	assert_eq(Occupancy.holder(c), "", "мёртвый клетку не занимает")


func test_noah_waits_before_a_person_and_goes_when_free() -> void:
	var row: Vector2i = _free_row()
	WorldState.noah_x = row.x
	WorldState.noah_y = row.y
	var code: String = _code()
	_put(code, row + Vector2i(1, 0))
	WorldState.npcs[code]["path"] = []
	WorldState.path = [row + Vector2i(1, 0), row + Vector2i(2, 0)] as Array[Vector2i]
	WorldState.next_cell_step = WorldState.step
	if Occupancy.noah_may_step(WorldState.step):
		World.move_noah_step(WorldState.step)
	assert_eq(WorldState.noah_cell(), row, "занято — стоит")
	assert_eq(WorldState.path.size(), 2, "путь цел")
	_put(code, row + Vector2i(0, 1))
	WorldState.next_cell_step = WorldState.step
	if Occupancy.noah_may_step(WorldState.step):
		World.move_noah_step(WorldState.step)
	assert_eq(WorldState.noah_cell(), row + Vector2i(1, 0), "освободилось — шагнул")


func test_noah_stops_next_to_a_person_standing_on_his_target() -> void:
	var row: Vector2i = _free_row()
	WorldState.noah_x = row.x
	WorldState.noah_y = row.y
	var code: String = _code()
	_put(code, row + Vector2i(1, 0))
	WorldState.path = [row + Vector2i(1, 0)] as Array[Vector2i]
	WorldState.next_cell_step = WorldState.step
	if Occupancy.noah_may_step(WorldState.step):
		World.move_noah_step(WorldState.step)
	assert_eq(WorldState.noah_cell(), row, "на человека не встал")
	assert_true(WorldState.path.is_empty() or not WorldState.path.has(row + Vector2i(1, 0)), "к нему — не идёт")


func test_person_waits_for_noah_and_takes_a_free_place_when_his_is_taken() -> void:
	var row: Vector2i = _free_row()
	var code: String = _code()
	var npc: Dictionary = WorldState.npcs[code]
	_put(code, row)
	WorldState.noah_x = row.x + 1
	WorldState.noah_y = row.y
	npc["path"] = [[row.x + 1, row.y], [row.x + 2, row.y]]
	assert_eq(Occupancy.npc_step(code, npc, WorldState.step, 4), "hold", "Ной на пути — стоит")
	assert_eq(int(npc["move_started_step"]), WorldState.step + 1, "фигурка не едет на Ноя")
	npc["path"] = [[row.x + 1, row.y]]
	var verdict: String = Occupancy.npc_step(code, npc, WorldState.step, 4)
	assert_true(verdict == "arrive" or verdict == "hold")
	if verdict == "hold":
		var last: Array = (npc["path"] as Array).back()
		assert_ne(Vector2i(int(last[0]), int(last[1])), WorldState.noah_cell(), "место занято — встаёт рядом")


func test_two_on_one_cell_are_separated_and_noah_stays() -> void:
	var row: Vector2i = _free_row()
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	WorldState.noah_x = row.x
	WorldState.noah_y = row.y
	_put(str(codes[0]), row)
	_put(str(codes[1]), row)
	Occupancy.separate()
	assert_eq(WorldState.noah_cell(), row, "Ной остаётся")
	assert_true(_cells_unique())


func test_world_keeps_one_per_cell_through_a_day() -> void:
	SnapshotBuilder.begin_passive(Variants.defaults())
	var script: Dictionary = SnapshotBuilder.passive_by_step()
	var bad: int = 0
	for i: int in range(0, Clock.STEPS_PER_DAY / 4, Clock.STEPS_PER_MINUTE):
		SnapshotBuilder.run_passive(WorldState.step + Clock.STEPS_PER_MINUTE, script)
		if not _cells_unique():
			bad += 1
	assert_eq(bad, 0, "ни в одну минуту двое не стоят на клетке")


func test_return_points_of_both_arcs_have_one_per_cell() -> void:
	for demo: bool in [false, true]:
		TestKit.reset(12345, demo)
		for p: Dictionary in ArcData.return_points():
			WorldState.restore(Snapshots.for_point(str(p["id"])))
			assert_true(_cells_unique(), "%s: после возврата никто ни с кем, Ной — тоже" % p["id"])


## Снимки точек собраны шагами мира — в них уже разведено. Старое сохранение и начало арки из данных
## разводит первый же шаг.
func test_old_save_with_two_on_a_cell_is_separated_on_the_first_step() -> void:
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	_put(str(codes[0]), WorldState.noah_cell())
	var data: Dictionary = LoopManager.save_data()
	assert_true(LoopManager.load_save_data(JSON.parse_string(JSON.stringify(data))))
	World.step()
	assert_true(_cells_unique(), "первый шаг после загрузки развёл")
	assert_eq(Occupancy.holder(WorldState.noah_cell(), Occupancy.NOAH), "")


## Проверяем промежуточный кадр, а не только итоговую клетку.
func _walk_npc(code: String, from: Vector2i, to: Vector2i) -> void:
	_put(code, from)
	var npc: Dictionary = WorldState.npcs[code]
	npc.path = [[to.x, to.y]]
	npc.move_started_step = WorldState.step
	npc.next_cell_step = WorldState.step + 4


func _position(code: String) -> Vector3:
	var npc: Dictionary = WorldState.npcs[code]
	return WorldView._lerp_cell(WorldState.person_cell(code), npc.path, npc.move_started_step, npc.next_cell_step).pos


func test_two_people_never_cross_when_exchanging_cells() -> void:
	var a := _free_row()
	var b := a + Vector2i.RIGHT
	var codes: Array = WorldState.npcs.keys()
	_walk_npc(codes[0], a, b)
	_walk_npc(codes[1], b, a)
	Occupancy.separate(WorldState.step)
	WorldState.step += 2
	assert_eq(_position(codes[0]), WorldView.cell_center(a))
	assert_eq(_position(codes[1]), WorldView.cell_center(b))


func test_equal_arrival_and_crossing_diagonals_do_not_share_a_midstep() -> void:
	var a := _free_row()
	var codes: Array = WorldState.npcs.keys()
	codes.sort()
	for shared: bool in [true, false]:
		var b := a + Vector2i.RIGHT
		var goal := a + Vector2i.DOWN
		_walk_npc(codes[0], a, goal if shared else b + Vector2i.DOWN)
		_walk_npc(codes[1], b, goal)
		var start := WorldState.step
		Occupancy.separate(start)
		WorldState.step = start + (3 if shared else 2)
		assert_gte(_position(codes[0]).distance_to(_position(codes[1])), .70)
		assert_eq(int(WorldState.npcs[codes[0]].next_cell_step), start + 4)
		assert_eq(int(WorldState.npcs[codes[1]].move_started_step), start + 4)
		assert_eq(int(WorldState.npcs[codes[1]].next_cell_step), start + 8)


func test_noah_and_a_resident_do_not_cross_diagonally() -> void:
	var a := _free_row()
	var code := _code()
	WorldState.noah_x = a.x
	WorldState.noah_y = a.y
	WorldState.path = [a + Vector2i.ONE] as Array[Vector2i]
	WorldState.move_started_step = WorldState.step
	WorldState.next_cell_step = WorldState.step + 4
	_walk_npc(code, a + Vector2i.RIGHT, a + Vector2i.DOWN)
	Occupancy.separate(WorldState.step)
	WorldState.step += 2
	assert_eq(_position(code), WorldView.cell_center(a + Vector2i.RIGHT))


func test_live_enemy_blocks_walk_after_combat_falls_quiet() -> void:
	var a := _free_row()
	var b := a + Vector2i.RIGHT
	WorldState.noah_x = a.x
	WorldState.noah_y = a.y
	var foe := {"x":b.x, "y":b.y, "out":"", "npc":""}
	WorldState.quiet_combat = {"ended":false, "units":{"enemy":foe}}
	WorldState.path = [b, b + Vector2i.RIGHT] as Array[Vector2i]
	WorldState.next_cell_step = WorldState.step
	assert_false(Occupancy.noah_may_step(WorldState.step))
	assert_false(Occupancy.detour(a, b + Vector2i.RIGHT, Occupancy.NOAH).has(b))
	foe.out = "dead"
	assert_eq(Occupancy.holder(b), "")


func test_combat_paths_avoid_living_bystanders() -> void:
	var a := _free_row()
	var b := a + Vector2i.RIGHT
	WorldState.noah_x = a.x
	WorldState.noah_y = a.y
	var code := _code()
	_put(code, b)
	var fight := {"ended":false, "noah":true, "units":{}}
	assert_true(Combat.unit_path(fight, Combat.NOAH, b).is_empty())
	var route := Combat.unit_path(fight, Combat.NOAH, b + Vector2i.RIGHT)
	assert_false(route.is_empty())
	assert_false(route.has(b))
	WorldState.npcs[code].out = "dead"
	assert_eq(Combat.unit_path(fight, Combat.NOAH, b), [b] as Array[Vector2i])


func test_started_diagonal_keeps_priority_over_new_noah_step() -> void:
	var a := _free_row()
	var code := _code()
	WorldState.noah_x = a.x
	WorldState.noah_y = a.y
	var start := WorldState.step
	_walk_npc(code, a + Vector2i.RIGHT, a + Vector2i.DOWN)
	WorldState.step += 1
	WorldState.path = [a + Vector2i.ONE] as Array[Vector2i]
	WorldState.move_started_step = start + 1
	WorldState.next_cell_step = start + 3
	Occupancy.separate(start + 1)
	assert_eq(WorldState.move_started_step, start + 4)
	assert_eq(WorldState.next_cell_step, start + 6)
	assert_eq(int(WorldState.npcs[code].next_cell_step), start + 4)
	assert_eq(WorldView._walk_fraction(a + Vector2i.ONE, start + 4, start + 6), 0.)


func test_waiting_figure_stays_put_during_fractional_frame() -> void:
	var a := _free_row()
	var b := a + Vector2i.RIGHT
	var code := _code()
	_put(code, b)
	var original := Clock.fraction
	Clock.fraction = .95
	assert_eq(WorldView._walk_fraction(b, WorldState.step - 4, WorldState.step), 0.)
	WorldState.npcs[code].out = "dead"
	assert_gt(WorldView._walk_fraction(b, WorldState.step - 4, WorldState.step), .9)
	assert_eq(WorldView._walk_fraction(b, WorldState.step, WorldState.step), 0.)
	Clock.fraction = original


func test_parallel_steps_keep_their_timing() -> void:
	var a := _free_row()
	var codes: Array = WorldState.npcs.keys()
	var start := WorldState.step
	_walk_npc(codes[0], a, a + Vector2i.RIGHT)
	_walk_npc(codes[1], a + Vector2i.DOWN, a + Vector2i.ONE)
	Occupancy.separate(start)
	for code: String in [codes[0], codes[1]]:
		assert_eq(int(WorldState.npcs[code].move_started_step), start)
		assert_eq(int(WorldState.npcs[code].next_cell_step), start + 4)


func test_living_camp_blocks_noah_at_every_resident_from_eight_sides() -> void:
	var game := preload("res://scenes/levels/live_camp.tscn").instantiate()
	game.profile = TestKit.run_path("occupancy_camp/")
	add_child_autofree(game)
	Clock.running = false
	var view: WorldView = game.view()
	var here := _free_row()
	var start := WorldState.step
	var count := 0
	for code: String in WorldState.npcs:
		var npc: Dictionary = WorldState.npcs[code]
		var home := WorldState.person_cell(code)
		var prev_out: String = npc.out
		_put(code, here)
		for dir: Vector2i in WorldState.DIRS:
			var at := here + dir
			WorldState.noah_x = at.x
			WorldState.noah_y = at.y
			WorldState.path = [here] as Array[Vector2i]
			WorldState.move_started_step = start
			WorldState.next_cell_step = start + 4
			_walk_npc(code, here, at)
			for tick: int in range(1, 5):
				WorldState.step = start + tick
				view._update_noah()
				assert_eq(view.noah.position, WorldView.cell_center(at))
				assert_eq(_position(code), WorldView.cell_center(here))
			WorldState.step = start
		_put(code, home)
		npc.out = prev_out
		npc.path.clear()
		count += 1
	print("CAMP CONTACT residents=", count, " directions=8 frames=", count*32)
	assert_gt(count, 0)
	LoopManager.booted = false
	Thoughts.clear()


# --- Ной загородил проход (#495) ---------------------------------------------

## Глухой коридор из четырёх клеток: человек слева, Ной перед ним, цель человека — правый конец.
## niche — над третьей клеткой есть ниша. Возвращает левую клетку.
func _corridor(niche: bool) -> Vector2i:
	var left: Vector2i = _free_row()
	for dx: int in range(-1, 5):
		for dy: int in range(-1, 2):
			var c: Vector2i = left + Vector2i(dx, dy)
			var open: bool = (dy == 0 and dx >= 0 and dx <= 3) or (niche and dx == 2 and dy == -1)
			Grid.astar.set_point_solid(c, not open)
	var code: String = _code()
	for other: Variant in WorldState.npcs:
		WorldState.npcs[other]["out"] = "gone"
	_put(code, left)
	var npc: Dictionary = WorldState.npcs[code]
	npc["path"] = [[left.x + 1, left.y], [left.x + 2, left.y], [left.x + 3, left.y]]
	npc["next_cell_step"] = WorldState.step
	WorldState.noah_x = left.x + 1
	WorldState.noah_y = left.y
	return left


## Шаги прохода без остального мира: человек по пути, потом Ной.
func _walk(steps: int, each: Callable = Callable()) -> void:
	var code: String = _code()
	var npc: Dictionary = WorldState.npcs[code]
	for i: int in range(steps):
		var s: int = WorldState.step
		if not (npc["path"] as Array).is_empty() and s >= int(npc["next_cell_step"]) \
				and Occupancy.npc_step(code, npc, s, 4) == "go":
			var to: Array = (npc["path"] as Array).pop_front()
			npc["x"] = int(to[0])
			npc["y"] = int(to[1])
			npc["next_cell_step"] = s + 4
		if Occupancy.noah_may_step(s):
			World.move_noah_step(s)
		assert_ne(WorldState.person_cell(code), WorldState.noah_cell(), "вдвоём на клетке не стоят")
		if each.is_valid():
			each.call()
		WorldState.step += 1


func _patience() -> int:
	var d: Dictionary = ArcData.load_json(Occupancy.FILE)
	return (int(d["warn_minutes"]) + int(d["shove_minutes"])) * Clock.STEPS_PER_MINUTE


func test_person_asks_then_shoves_noah_into_a_niche() -> void:
	var left: Vector2i = _corridor(true)
	watch_signals(Perception)
	_walk(Clock.STEPS_PER_MINUTE * 2)
	assert_signal_emit_count(Perception, "overheard", 1, "сначала попросил")
	assert_eq(WorldState.noah_cell(), left + Vector2i(1, 0), "и пока не трогает")
	_walk(_patience())
	assert_signal_emit_count(Perception, "overheard", 2, "потом сказал и отодвинул")
	assert_eq(WorldState.noah_cell(), left + Vector2i(2, -1), "Ной — в нише, не на пути")
	assert_eq(WorldState.person_cell(_code()), left + Vector2i(3, 0), "человек прошёл")
	assert_false(OccupancyState.of().asked.has(_code()))


func test_no_room_to_step_aside_they_swap() -> void:
	var left: Vector2i = _corridor(false)
	_walk(_patience() + Clock.STEPS_PER_MINUTE * 3)
	assert_eq(WorldState.noah_cell(), left, "разошлись: Ной на месте человека")
	assert_eq(WorldState.person_cell(_code()), left + Vector2i(3, 0), "человек прошёл")


func test_noah_who_steps_aside_himself_is_not_shoved() -> void:
	var left: Vector2i = _corridor(true)
	watch_signals(Perception)
	_walk(Clock.STEPS_PER_MINUTE * 2)
	WorldState.path = [left + Vector2i(2, 0), left + Vector2i(2, -1)] as Array[Vector2i]
	WorldState.next_cell_step = WorldState.step
	_walk(_patience())
	assert_signal_emit_count(Perception, "overheard", 1, "отошёл сам — второй реплики нет")
	assert_eq(WorldState.person_cell(_code()), left + Vector2i(3, 0))


func test_shove_breaks_work_and_cover() -> void:
	var left: Vector2i = _corridor(true)
	WorldState.hidden = true
	WorldState.busy_action = "eat_bread"
	WorldState.busy_until = WorldState.step + 9999
	_walk(_patience() + Clock.STEPS_PER_MINUTE)
	assert_false(WorldState.hidden)
	assert_eq(WorldState.busy_action, "")
	assert_eq(WorldState.noah_cell(), left + Vector2i(2, -1))


func test_frozen_noah_is_left_alone() -> void:
	var left: Vector2i = _corridor(true)
	WorldState.noah_frozen_until = WorldState.step + 100000
	_walk(_patience() * 2)
	assert_eq(WorldState.noah_cell(), left + Vector2i(1, 0))


func test_request_survives_save_and_load() -> void:
	_corridor(true)
	_walk(Clock.STEPS_PER_MINUTE * 2)
	var asked: Dictionary = OccupancyState.of().asked.duplicate()
	assert_false(asked.is_empty())
	WorldState.restore(JSON.parse_string(JSON.stringify(WorldState.snapshot())))
	assert_eq(OccupancyState.of().asked, asked)


## Фигура идёт через клетки без остановки: раньше она доходила на шаг раньше мира, стояла и догоняла
## прыжком, а походка каждый метр сбивалась на стойку.
func test_figure_walks_through_cells_without_a_pause() -> void:
	var a := _free_row()
	var cells: Array[Vector2i] = [a]
	for i: int in range(1, 4):
		if Grid.is_walkable(a + Vector2i.RIGHT * i):
			cells.append(a + Vector2i.RIGHT * i)
	assert_gt(cells.size(), 2)
	for code: String in WorldState.npcs:
		WorldState.npcs[code].out = "gone"
	WorldState.noah_x = a.x
	WorldState.noah_y = a.y
	WorldState.path = cells.slice(1)
	WorldState.move_started_step = WorldState.step
	WorldState.next_cell_step = WorldState.step + World.noah_steps_per_cell()
	var original := Clock.fraction
	var last := -1.0
	var longest := 0.0
	var shortest := 1.0
	for i: int in 400:
		if i % 4 == 0:
			World.step()
		Clock.fraction = float(i % 4) / 4.0
		if WorldState.path.is_empty():
			break
		var t := WorldView._walk_fraction(WorldState.path[0], WorldState.move_started_step, WorldState.next_cell_step)
		var x := WorldView.cell_center(WorldState.noah_cell()).lerp(WorldView.cell_center(WorldState.path[0]), t).x
		if last >= 0.0:
			longest = maxf(longest, x - last)
			shortest = minf(shortest, x - last)
		last = x
	Clock.fraction = original
	assert_gt(shortest, 0.0, "ни одного кадра на месте")
	assert_almost_eq(longest, shortest, 0.001, "и ни одного рывка")
