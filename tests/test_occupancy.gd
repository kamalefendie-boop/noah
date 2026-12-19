extends GutTest
## Одна клетка — один человек (#400): никто не встаёт на занятую клетку; цель занята — рядом;
## кто оказался на чужой клетке — на ближайшую свободную, Ной остаётся; после возврата и в снимках
## обеих арок двоих на клетке нет.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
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
