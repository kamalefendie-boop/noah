extends GutTest
## Шаги и скорость: число шагов, а не реальное время, решает, где Ной и который час.
## Записанные команды, проигранные заново, дают тот же мир.

const CELLS: int = 6


func before_each() -> void:
	TestKit.reset()


func _walk_right(suffix: String, sneak: bool, speed: int) -> void:
	var start_step: int = WorldState.step
	var start: Vector2i = WorldState.noah_cell()
	var target: Vector2i = TestKit.free_run_right(CELLS)
	assert_ne(target, Vector2i(-1, -1), "справа от Ноя нужна свободная прямая")
	if sneak:
		World.submit("sneak:on")
	World.submit("move:%d,%d%s" % [target.x, target.y, suffix])
	# Команда применяется в первом шаге, каждая клетка — через speed шагов.
	TestKit.steps(CELLS * speed)
	assert_eq(WorldState.noah_cell(), start + Vector2i(CELLS - 1, 0), "за шаг до конца")
	TestKit.steps(1)
	assert_eq(WorldState.noah_cell(), target, "дошёл")
	assert_eq(WorldState.step, start_step + CELLS * speed + 1, "время зависит только от числа шагов")


func test_walk_four_steps_per_cell() -> void:
	_walk_right("", false, 4)


func test_run_two_steps_per_cell() -> void:
	_walk_right(",run", false, 2)


func test_sneak_eight_steps_per_cell() -> void:
	_walk_right("", true, 8)


func test_sneak_wins_over_run() -> void:
	_walk_right(",run", true, 8)


func test_blocked_target_is_ignored() -> void:
	var blocked: Vector2i = ArcData.blocked_cells()[0]
	var start: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [blocked.x, blocked.y])
	TestKit.steps(10)
	assert_true(WorldState.path.is_empty())
	assert_eq(WorldState.noah_cell(), start)


func test_no_corner_cutting() -> void:
	var size: Vector2i = ArcData.map_size()
	var checked: int = 0
	for target: Vector2i in [Vector2i(2, size.y - 2), Vector2i(size.x - 2, 8), Vector2i(10, 13), Vector2i(33, 30)]:
		var path: Array[Vector2i] = World.grid.get_id_path(WorldState.noah_cell(), target)
		for i: int in range(1, path.size()):
			var a: Vector2i = path[i - 1]
			var b: Vector2i = path[i]
			assert_true(World.is_walkable(b))
			if a.x != b.x and a.y != b.y:
				checked += 1
				assert_true(World.is_walkable(Vector2i(b.x, a.y)) and World.is_walkable(Vector2i(a.x, b.y)),
						"диагональ %s -> %s срезает угол" % [a, b])
	assert_gt(checked, 0, "в путях должны быть диагонали")


func test_replay_gives_same_world() -> void:
	var start_point: String = Head.current_point
	var s0: int = WorldState.step
	var script: Dictionary = {
		s0: ["move:30,30,run"],
		s0 + 40: ["sneak:on"],
		s0 + 90: ["move:5,35"],
		s0 + 91: ["sneak:off", "move:6,20,run"],
		s0 + 200: ["move:21,21"],
	}
	while WorldState.step < s0 + 320:
		for cmd: Variant in script.get(WorldState.step, []):
			World.submit(str(cmd))
		World.step()
	var fp: String = WorldState.fingerprint()
	var record: Dictionary = Recorder.to_dict()
	assert_eq((record["commands"] as Array).size(), 6)
	assert_eq((record["fingerprints"] as Array).size(), 40)

	TestKit.replay(record, start_point, s0 + 320)
	assert_eq(WorldState.fingerprint(), fp)
	assert_eq_deep(Recorder.to_dict(), record)
