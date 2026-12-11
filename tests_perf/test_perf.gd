extends GutTest
## Замеры скорости (пачка 2 по аудиту Fable 11 декабря). Не входит в обычный набор тестов:
##   godot_console --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests_perf -gexit


func _us() -> int:
	return Time.get_ticks_usec()


func _per(label: String, t0: int, n: int) -> void:
	var us: float = float(_us() - t0) / float(n)
	print("PERF %s: %.1f мкс" % [label, us])


func test_arcdata() -> void:
	TestKit.reset(1, true)
	var n: int = 2000
	var t: int = _us()
	for i: int in range(n):
		ArcData.npcs()
	_per("ArcData.npcs()", t, n)
	t = _us()
	for i: int in range(n):
		ArcData.npc_codes()
	_per("ArcData.npc_codes()", t, n)
	t = _us()
	for i: int in range(n):
		ArcData.zones()
	_per("ArcData.zones()", t, n)
	t = _us()
	for i: int in range(n):
		ArcData.items()
	_per("ArcData.items()", t, n)
	t = _us()
	for i: int in range(n):
		ArcData.stress_data()
	_per("ArcData.stress_data()", t, n)
	pass_test("ok")


func test_world_day() -> void:
	TestKit.reset(1, true)
	var n: int = Clock.STEPS_PER_DAY / 2
	var t: int = _us()
	for i: int in range(n):
		World.step()
	_per("World.step (серая арка, полдня, Ной стоит)", t, n)
	print("PERF шаг мира: %d, отпечаток %s" % [WorldState.step, WorldState.fingerprint().left(12)])
	pass_test("ok")


func test_breakdown() -> void:
	TestKit.reset(1, true)
	var t: int = _us()
	var r: Dictionary = Development.simulate_breakdown()
	print("PERF срыв: %.2f с, смерть %s на шаге %d, моментов %d" % [float(_us() - t) / 1e6, r["cause"], int(r["step"]), (r["moments"] as Array).size()])
	pass_test("ok")


func test_save() -> void:
	TestKit.reset(1, true)
	var c: Vector2i = WorldState.noah_cell()
	World.submit("move:%d,%d" % [c.x + 1, c.y])
	for i: int in range(Clock.STEPS_PER_DAY / 2):
		if i == 200:
			World.submit("move:%d,%d" % [c.x, c.y])
		World.step()
	var rec: Dictionary = Recorder.to_dict()
	var points: Array[Dictionary] = ArcData.return_points()
	for i: int in range(20):
		var pid: String = str(points[i % points.size()]["id"])
		if not Head.recordings.has(pid):
			Head.recordings[pid] = []
		(Head.recordings[pid] as Array).append(rec.duplicate(true))
		Head.deaths.append({"cause": "debug", "from": pid, "arc": Head.arc, "rec": (Head.recordings[pid] as Array).size() - 1})
		Head.prune_recordings(pid)
	LoopManager.booted = true
	var t: int = _us()
	for i: int in range(5):
		LoopManager.save()
	_per("LoopManager.save (20 жизней по полдня)", t, 5)
	var f: FileAccess = FileAccess.open(TestKit.SAVE_PATH, FileAccess.READ)
	print("PERF размер сохранения: %d КБ" % [f.get_length() / 1024])
	f.close()
	LoopManager.booted = false
	pass_test("ok")


func test_combat_rounds() -> void:
	TestKit.reset()
	Head.life = 3
	WorldState.step = Clock.time_to_step(2, 12, 0)
	WorldState.noah_x = 6
	WorldState.noah_y = 36
	WorldState.noah_dir = 4
	WorldState.noah_heading = 4
	WorldState.items["knives"] = 4
	Combat.start("goblin_ravine")
	var t: int = _us()
	var turns: int = 0
	var steps: int = 0
	while Combat.is_active() and turns < 12 and steps < 20000:
		if Combat.is_noah_turn():
			World.submit("cend")
			turns += 1
		elif Combat.waits_for_noah():
			World.submit("cgrab:miss")
		World.step()
		steps += 1
		if LoopManager.has_pending_death() or Head.life != 3:
			break
	print("PERF бой: %d ходов Ноя, %d шагов, %.1f мс на ход" % [turns, steps, float(_us() - t) / 1000.0 / maxf(1.0, float(turns))])
	WorldState.combat = {}
	pass_test("ok")
