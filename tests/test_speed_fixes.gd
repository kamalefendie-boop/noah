extends GutTest
## Скорость по аудиту Fable 11 декабря 2026, пачка 2 (П1–П7): ускорения не меняют мир.
## Мир, снимки и пути те же — это проверяют все остальные тесты; здесь — то, что добавили сами ускорения.


func before_each() -> void:
	TestKit.reset()


func after_each() -> void:
	Development.async_breakdown = false
	LoopManager.booted = false


# --- П3: данные арки без копии --------------------------------------------------

func test_hot_arc_data_is_cached_and_read_only() -> void:
	assert_true(is_same(ArcData.npcs(), ArcData.npcs()), "один и тот же словарь, без копии")
	assert_true(ArcData.npcs().is_read_only())
	assert_true((ArcData.npcs()["sivy"] as Dictionary).is_read_only(), "и вглубь")
	var codes: Array[String] = ArcData.npc_codes()
	codes.append("x")  # копия — менять можно
	assert_false(ArcData.npc_codes().has("x"))
	var copy: Dictionary = ArcData.npcs().duplicate(true)
	copy["sivy"]["name"] = "другой"
	assert_ne(str(ArcData.npcs()["sivy"]["name"]), "другой", "своя копия не трогает кэш")


func test_overlay_is_read_fresh() -> void:
	var e: Dictionary = ArcData.load_json("events.json")
	var n: int = (e["events"] as Array).size()
	(e["events"] as Array).append({"id": "test_overlay_event", "at": "d1 20:00", "then": []})
	ArcData.overlay["events.json"] = e
	assert_eq(ArcData.events().size(), n + 1, "подмена в тестах видна сразу")
	ArcData.overlay = {}
	ArcData.clear_cache()
	assert_eq(ArcData.events().size(), n)


# --- П1: срыв по кадрам ---------------------------------------------------------

func _breakdown_by_chunks(budget_ms: int) -> Dictionary:
	Development.async_breakdown = true
	Head.stress = Development.limit - 1
	watch_signals(Development)
	TestKit.die("debug")
	assert_true(Development.breakdown_running(), "смерть записана, срыв ещё считается")
	assert_false(Head.cracked)
	var calls: int = 0
	while not Development.breakdown_tick(budget_ms):
		calls += 1
		assert_true(Development.simulating, "между порциями — мир расчёта")
	assert_false(Development.breakdown_running())
	assert_false(Development.simulating)
	assert_signal_emitted(Development, "breakdown_ready")
	return {"head": Head.to_dict(), "world": WorldState.fingerprint(), "calls": calls,
			"moments": Development.pending_moments.size()}


func test_breakdown_by_chunks_equals_breakdown_at_once() -> void:
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	var at_once: Dictionary = {"head": Head.to_dict(), "world": WorldState.fingerprint(),
			"moments": Development.pending_moments.size()}
	TestKit.reset()
	var chunked: Dictionary = _breakdown_by_chunks(0)
	assert_gt(int(chunked["calls"]), 10, "считалось многими порциями")
	assert_eq(chunked["world"], at_once["world"], "мир после срыва тот же")
	assert_eq(chunked["moments"], at_once["moments"])
	assert_eq_deep(chunked["head"], at_once["head"])


func test_breakdown_left_unfinished_is_finished_after_loading() -> void:
	LoopManager.booted = true
	Development.async_breakdown = true
	Head.stress = Development.limit - 1
	TestKit.die("debug")
	assert_true(Head.breakdown_pending)
	Development.breakdown_tick(0)  # чуть посчитал — и игру закрыли
	assert_true(Development.simulating)
	LoopManager.save()  # закрытие окна во время расчёта ничего не пишет
	var data: Dictionary = SaveFile.read(TestKit.SAVE_PATH)
	Development._sim_end(Development._job)  # расчёт брошен
	Development._job = {}
	assert_true(bool((data["head"] as Dictionary)["breakdown_pending"]), "в файле — смерть с отметкой срыва")
	Development.async_breakdown = false
	assert_true(LoopManager.load_save_data(data))
	assert_false(Head.breakdown_pending, "без графики досчитан сразу")
	assert_true(Head.cracked)
	assert_eq(Head.stress, Development.after_breakdown)


# --- П2: сохранение не растёт -------------------------------------------------

func test_save_does_not_grow_with_lives() -> void:
	LoopManager.booted = true
	var sizes: Array[int] = []
	for i: int in range(6):
		var c: Vector2i = TestKit.free_run_right(1)
		World.submit("move:%d,%d" % [c.x, c.y])
		TestKit.steps(40)
		World.submit("look:2")
		TestKit.steps(40)
		TestKit.die("debug")
		LoopManager.save()
		sizes.append(FileAccess.get_file_as_string(TestKit.SAVE_PATH).length())
	var total: int = 0
	for p: Variant in Head.recordings:
		total += (Head.recordings[p] as Array).size()
	assert_lte(total, ArcData.return_points().size(), "у точки — одна запись")
	assert_lt(sizes[5], sizes[2] * 3 / 2, "шесть жизней весят не больше трёх (%s)" % [sizes])
	assert_false(FileAccess.get_file_as_string(TestKit.SAVE_PATH).contains("\n\t"), "без отступов")
