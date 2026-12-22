extends GutTest
## Замеры сетки мира (#463): поиск пути, карты опасности, свет, шаг мира с полным лагерем.
## Гонять на серой арке при 1 м и при 0,5 м (копия данных — tools/grid_half.py --out):
##   godot_console --headless -s addons/gut/gut_cmdln.gd -gtest=res://tests_perf/test_perf_grid.gd -gexit


func _us() -> int:
	return Time.get_ticks_usec()


func _report(label: String, times: Array[int]) -> void:
	times.sort()
	var sum: int = 0
	for t: int in times:
		sum += t
	print("GRID %s: среднее %.0f, медиана %d, 99%% %d, худшее %d мкс (n=%d)" % [label, float(sum) / times.size(),
			times[times.size() / 2], times[mini(times.size() - 1, times.size() * 99 / 100)], times[-1], times.size()])


func before_each() -> void:
	TestKit.reset(1, true)


func test_paths() -> void:
	var points: Array[Vector2i] = []
	for z: Variant in Rules.ctx()["zone_rects"]:
		var r: Rect2i = Rules.ctx()["zone_rects"][z]
		points.append(Occupancy.free_near(r.get_center()))
	var times: Array[int] = []
	var longest: int = 0
	for a: Vector2i in points:
		for b: Vector2i in points:
			if a == b:
				continue
			var t: int = _us()
			var p: Array[Vector2i] = Grid.astar.get_id_path(a, b)
			times.append(_us() - t)
			longest = maxi(longest, p.size())
	_report("путь между местами (длиннейший %d клеток)" % longest, times)
	print("GRID карта %s, клеток на метр %d" % [Grid.astar.region.size, Grid.per_metre])
	pass_test("ok")


func test_danger_maps() -> void:
	for at: String in ["d2 12:00", "d2 22:30"]:
		WorldState.step = Clock.parse_time(at)
		var times: Array[int] = []
		for i: int in 10:
			for code: String in ArcData.npc_codes():
				Perception._danger_key = []
				var t: int = _us()
				Perception.danger_map(code)
				times.append(_us() - t)
		_report("карта опасности одного человека, %s" % at, times)
	pass_test("ok")


func test_light_cache() -> void:
	WorldState.step = Clock.parse_time("d2 22:30")
	var times: Array[int] = []
	for i: int in 5:
		var t: int = _us()
		Senses._rebuild_cache(Senses._light_key())
		times.append(_us() - t)
	_report("пересчёт света всей карты", times)
	pass_test("ok")


func test_world_steps() -> void:
	for part: Array in [["день", "d2 08:00", 4], ["ночь", "d2 21:00", 4]]:
		TestKit.reset(1, true)
		while WorldState.step < Clock.parse_time(str(part[1])):
			World.step()
			if WorldState.combat.has("units") and Combat.is_noah_turn():
				World.submit("cend")
		var times: Array[int] = []
		for i: int in int(part[2]) * Clock.STEPS_PER_HOUR:
			var t: int = _us()
			World.step()
			times.append(_us() - t)
		_report("шаг мира, %s" % part[0], times)
		print("GRID   время %s, смертей %d" % [Clock.format_step(WorldState.step), Head.deaths.size()])
	pass_test("ok")
